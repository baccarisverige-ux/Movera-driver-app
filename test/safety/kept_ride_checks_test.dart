// Ride check reports Movera has not confirmed are kept on the phone the way
// the SOS is: saved before the first try, sent again with the same waits and
// on app start, until a receipt or the server's refusal; gone at sign-out.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/kept_ride_checks.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _store = KeptRideCheckStore();

void main() {
  late List<http.Request> posts;
  late List<Duration> waits;

  /// What the server does with a report: a status, or no network (null).
  late int? Function(Map<String, dynamic> body) answer;

  /// Whether its receipt says `detailsStored` for details.
  late bool storesDetails;

  /// Runs at each wait.
  late FutureOr<void> Function(int count) onWait;

  /// The phone's clock; every report is made at [made].
  final made = DateTime.utc(2026, 12, 26, 10);
  late DateTime clock;

  Map<String, dynamic> bodyOf(http.Request r) =>
      jsonDecode(r.body) as Map<String, dynamic>;
  String keyOf(http.Request r) => r.headers['Idempotency-Key']!;

  Future<http.Response> serve(http.Request request) async {
    posts.add(request);
    final body = bodyOf(request);
    final status = answer(body);
    if (status == null) throw http.ClientException('offline');
    return http.Response(
      jsonEncode(
        status == 200
            ? {
                'checkId': body['checkId'],
                'tripId': 'trp_1',
                'receivedAt': '2026-12-26T10:00:01Z',
                if (storesDetails && body['details'] != null)
                  'detailsStored': true,
              }
            : {
                'code': status == 409 ? 'invalid_transition' : 'x_error',
                'message': 'x',
                'requestId': 'r',
              },
      ),
      status,
    );
  }

  KeptRideChecks checks() => KeptRideChecks(
    api: ApiClient(
      client: MockClient(serve),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore(),
    ),
    now: () => clock,
    sleep: (wait) async {
      waits.add(wait);
      await onWait(waits.length);
      await Future<void>.delayed(Duration.zero);
    },
  );

  Map<String, Object?> report(
    String checkId, {
    String? answer,
    Map<String, Object?>? details,
  }) => {
    'checkId': checkId,
    'trigger': 'long_stop',
    'at': made.toIso8601String(),
    'answer': ?answer,
    'details': ?details,
  };
  const details = {'reasonCode': 'something_else', 'note': 'my own words'};

  Future<void> idle() async {
    await KeptRideChecks.writesDone;
    await KeptRideChecks.retrying;
    await KeptRideChecks.writesDone;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({localDataOwnerKey: 'drv_A'});
    posts = [];
    waits = [];
    clock = made;
    answer = (_) => 200;
    storesDetails = true;
    onWait = (_) {};
  });
  tearDown(() async {
    answer = (_) => 200;
    storesDetails = true;
    await KeptRideChecks.resetForTesting();
  });

  test('a confirmed report leaves nothing on the phone', () async {
    await checks().send(
      tripId: 'trp_1',
      body: report('rc_1', answer: 'ok'),
    );
    await idle();
    expect(posts, hasLength(1));
    expect(await _store.read(), isEmpty);
    expect(waits, isEmpty);
  });

  test('one that fails goes again with the same key and body, after the '
      'waits of the SOS', () async {
    answer = (_) => null;
    onWait = (count) {
      if (count == 10) answer = (_) => 200;
    };
    await expectLater(
      checks().send(
        tripId: 'trp_1',
        body: report('rc_1', answer: 'need_help', details: details),
      ),
      throwsA(anything),
    );
    await idle();
    expect(waits, [
      ...DriverSos.retryDelays,
      ...DriverSos.backgroundDelays,
      DriverSos.backgroundDelays.last,
      DriverSos.backgroundDelays.last,
    ]);
    expect(posts.map(keyOf).toSet(), hasLength(1));
    expect(posts.map((r) => r.body).toSet(), hasLength(1));
    expect(await _store.read(), isEmpty);
  });

  test('it is on the phone before the server answers', () async {
    final gate = Completer<void>();
    final api = ApiClient(
      client: MockClient((request) async {
        await gate.future;
        return serve(request);
      }),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore(),
    );
    final sending = KeptRideChecks(api: api).send(
      tripId: 'trp_1',
      body: report('rc_1', answer: 'need_help'),
    );
    await KeptRideChecks.writesDone;
    final kept = (await _store.read()).single;
    expect(kept.driverId, 'drv_A');
    expect(kept.tripId, 'trp_1');
    expect(kept.isAlarm, isTrue);
    gate.complete();
    await sending;
    await idle();
    expect(keyOf(posts.single), kept.key);
  });

  Future<void> keep(
    String checkId, {
    String? answer,
    Map<String, Object?>? details,
    String driver = 'drv_A',
  }) => _store.save(
    KeptRideCheck(
      key: 'ride-check-key-of-$checkId',
      tripId: 'trp_1',
      driverId: driver,
      body: report(checkId, answer: answer, details: details),
    ),
  );

  test(
    'after an app restart: "I need help" goes first, the same key',
    () async {
      await keep('rc_1', answer: 'ok');
      await keep('rc_2');
      await keep('rc_3', answer: 'need_help');
      await checks().retryPending();
      expect(posts.map((r) => bodyOf(r)['checkId']), ['rc_3', 'rc_1', 'rc_2']);
      expect(keyOf(posts.first), 'ride-check-key-of-rc_3');
      await idle();
      expect(await _store.read(), isEmpty);
    },
  );

  test('a newer report of a check takes the place of its older one', () async {
    await keep('rc_1');
    await keep('rc_1', answer: 'need_help');
    await keep('rc_2');
    expect((await _store.read()).map((r) => r.body['answer']), [
      'need_help',
      null,
    ]);
  });

  test('details without detailsStored: again with a new key each time, the '
      'same body, until the receipt says so', () async {
    storesDetails = false;
    onWait = (count) => storesDetails = count == 3;
    final receipt = await checks().send(
      tripId: 'trp_1',
      body: report('rc_1', answer: 'need_help', details: details),
    );
    expect(receipt, isNotNull, reason: 'Movera took the alarm');
    await idle();
    expect(posts, hasLength(4));
    expect(posts.map(keyOf).toSet(), hasLength(4));
    expect(posts.map((r) => r.body).toSet(), hasLength(1));
    expect(waits, DriverSos.backgroundDelays.take(3));
    expect(await _store.read(), isEmpty);
  });

  test('details without detailsStored end at the refusal', () async {
    storesDetails = false;
    onWait = (count) {
      if (count == 7) answer = (_) => 409;
    };
    await checks().send(
      tripId: 'trp_1',
      body: report('rc_1', answer: 'ok', details: details),
    );
    await idle();
    expect(posts, hasLength(8));
    expect(await _store.read(), isEmpty);
  });

  for (final status in [409, 404, 403]) {
    test(
      'a refusal ($status) ends it, at once and in the background',
      () async {
        answer = (_) => status;
        final first = checks().send(
          tripId: 'trp_1',
          body: report('rc_1', answer: 'ok'),
        );
        if (status == 403) {
          await expectLater(first, throwsA(anything));
        } else {
          expect(await first, isNull);
        }
        await idle();
        expect(posts, hasLength(1));
        expect(await _store.read(), isEmpty);
        await keep('rc_2', answer: 'need_help');
        await checks().retryPending();
        await idle();
        expect(posts, hasLength(2));
        expect(await _store.read(), isEmpty);
      },
    );
  }

  for (final status in [401, 408, 429, 500, 503]) {
    test('$status is no refusal: the report stays and goes again', () async {
      await keep('rc_1', answer: 'need_help');
      answer = (_) => status;
      onWait = (_) async {
        expect(await _store.read(), hasLength(1));
        answer = (_) => 200;
      };
      await checks().retryPending();
      await idle();
      expect(waits, [DriverSos.backgroundDelays.first]);
      expect(await _store.read(), isEmpty);
    });
  }

  test('details refused (400) in the background: the answer goes at once '
      'without them, with a new key', () async {
    await keep('rc_1', answer: 'need_help', details: details);
    answer = (body) => body['details'] != null ? 400 : 200;
    await checks().retryPending();
    await idle();
    expect(posts, hasLength(2));
    expect(waits, isEmpty);
    expect(bodyOf(posts.last), report('rc_1', answer: 'need_help'));
    expect(keyOf(posts.last), isNot(keyOf(posts.first)));
    expect(await _store.read(), isEmpty);
  });

  test('a report of another driver is dropped, never sent', () async {
    await keep('rc_1', answer: 'need_help', driver: 'drv_B');
    await checks().retryPending();
    await idle();
    expect(posts, isEmpty);
    expect(await _store.read(), isEmpty);
  });

  test('a report made while an older one of its check is on its way goes '
      'once more behind it', () async {
    await keep('rc_1', answer: 'need_help');
    final older = Completer<void>();
    var first = true;
    final kept = KeptRideChecks(
      api: ApiClient(
        client: MockClient((request) async {
          if (first) {
            first = false;
            await older.future;
          }
          return serve(request);
        }),
        baseUri: Uri.parse('https://api.example.test'),
        tokens: MemoryTokenStore(),
      ),
      now: () => clock,
      sleep: (wait) async => waits.add(wait),
    );
    final loop = kept.retryPending();
    while (first) {
      await Future<void>.delayed(Duration.zero);
    }
    await kept.send(
      tripId: 'trp_1',
      body: report('rc_1', answer: 'need_help', details: details),
    );
    older.complete();
    await loop;
    await idle();
    expect(posts.map((r) => bodyOf(r)['details']), [details, null, details]);
    expect(await _store.read(), isEmpty);
  });

  group('the age of the SOS', () {
    final onTime = made.add(DriverSos.maxAge);
    final late = onTime.add(const Duration(seconds: 1));

    /// An alarm with its row that did not get through while the phone knew
    /// the check ([known]), then [at] with the network back.
    Future<void> alarmAt(DateTime at, {required bool known}) async {
      if (known) await checks().send(tripId: 'trp_1', body: report('rc_1'));
      answer = (_) => null;
      onWait = (count) {
        if (count != 4) return;
        clock = at;
        answer = (_) => 200;
      };
      posts.clear();
      await expectLater(
        checks().send(
          tripId: 'trp_1',
          body: report('rc_1', answer: 'need_help', details: details),
        ),
        throwsA(anything),
      );
      await idle();
      // The direct tries and the first one of the background.
      posts.removeRange(0, 5);
      expect(await _store.read(), isEmpty);
    }

    test('30 minutes: still the alarm', () async {
      await alarmAt(onTime, known: true);
      expect(
        bodyOf(posts.single),
        report('rc_1', answer: 'need_help', details: details),
      );
    });

    test('30 minutes, a check Movera does not have: still the alarm', () async {
      await alarmAt(onTime, known: false);
      expect(bodyOf(posts.single)['answer'], 'need_help');
    });

    test(
      'later: only what the driver said, no alarm, with a new key',
      () async {
        await alarmAt(late, known: true);
        expect(bodyOf(posts.single), report('rc_1', details: details));
      },
    );

    test('later, a check Movera does not have: nothing is sent', () async {
      await alarmAt(late, known: false);
      expect(posts, isEmpty);
    });

    test('later, a check Movera asked itself: what the driver said', () async {
      await keep('srv_1', answer: 'need_help', details: details);
      clock = late;
      await checks().retryPending();
      await idle();
      expect(bodyOf(posts.single), report('srv_1', details: details));
      expect(keyOf(posts.single), isNot('ride-check-key-of-srv_1'));
      expect(await _store.read(), isEmpty);
    });

    test('later, an alarm without a row: nothing is sent', () async {
      await keep('srv_1', answer: 'need_help');
      clock = late;
      await checks().retryPending();
      await idle();
      expect(posts, isEmpty);
      expect(await _store.read(), isEmpty);
    });

    test('later, details refused (400): nothing more, never as a new '
        'question', () async {
      await keep('srv_1', answer: 'need_help', details: details);
      clock = late;
      answer = (_) => 400;
      await checks().retryPending();
      await idle();
      expect(posts, hasLength(1));
      expect(await _store.read(), isEmpty);
    });

    test('that Movera has the check outlives an app restart', () async {
      final kept = KeptRideCheck(
        key: 'ride-check-key-of-rc_1',
        tripId: 'trp_1',
        serverKnows: true,
        body: report('rc_1', answer: 'need_help', details: details),
      );
      await _store.save(kept);
      clock = late;
      await checks().retryPending();
      await idle();
      expect(bodyOf(posts.single), report('rc_1', details: details));
    });

    test(
      'the first report (card shown): sent at 30 minutes, not later',
      () async {
        await keep('rc_1');
        clock = onTime;
        await checks().retryPending();
        await idle();
        expect(bodyOf(posts.single), report('rc_1'));
        posts.clear();
        await keep('rc_2');
        clock = late;
        await checks().retryPending();
        await idle();
        expect(posts, isEmpty);
        expect(await _store.read(), isEmpty);
      },
    );

    test('"I\'m OK" and a row that is not red have no age', () async {
      await keep('rc_1', answer: 'ok');
      await keep('rc_2', answer: 'ok', details: details);
      clock = late.add(const Duration(hours: 5));
      await checks().retryPending();
      await idle();
      expect(posts.map((r) => bodyOf(r)['answer']), ['ok', 'ok']);
    });
  });

  group('sign-out', () {
    test('drops the kept reports; a send of before is never kept or sent '
        'again', () async {
      answer = (_) => null;
      await keep('rc_0', answer: 'ok');
      onWait = (count) async {
        if (count == 1) await KeptRideChecks.signedOut();
      };
      await expectLater(
        checks().send(
          tripId: 'trp_1',
          body: report('rc_1', answer: 'need_help'),
        ),
        throwsStateError,
      );
      await idle();
      expect(posts, hasLength(1));
      expect(await _store.read(), isEmpty);
    });

    test('while the background waits: the next driver\'s report is still '
        'sent again', () async {
      await keep('rc_1', answer: 'ok');
      answer = (_) => null;
      final wake = Completer<void>();
      final waiting = Completer<void>();
      final kept = checks();
      onWait = (count) async {
        if (count != 1) return;
        waiting.complete();
        await wake.future;
      };
      final loop = kept.retryPending();
      await waiting.future;
      await KeptRideChecks.signedOut();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(localDataOwnerKey, 'drv_B');
      await expectLater(
        kept.send(
          tripId: 'trp_2',
          body: report('rc_9', answer: 'need_help'),
        ),
        throwsA(anything),
      );
      answer = (_) => 200;
      posts.clear();
      wake.complete();
      await loop;
      await idle();
      expect(posts.map((r) => bodyOf(r)['checkId']), ['rc_9']);
      expect(await _store.read(), isEmpty);
    });

    test('the clean-up of the phone knows them', () async {
      await keep('rc_1', answer: 'need_help', details: details);
      expect(
        localDataInventory.map((row) => row.key),
        contains(KeptRideCheckStore.prefKey),
      );
      await clearLocalUserData();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.get(KeptRideCheckStore.prefKey), isNull);
    });
  });

  test('no answer text in a log', () async {
    final logged = <String>[];
    final old = debugPrint;
    debugPrint = (message, {wrapWidth}) => logged.add('$message');
    addTearDown(() => debugPrint = old);
    for (final status in [null, 503, 409, 400, 403]) {
      answer = (_) => status;
      onWait = (count) {
        if (count % 5 == 4) answer = (_) => 200;
      };
      await checks()
          .send(
            tripId: 'trp_1',
            body: report('rc_1', answer: 'ok', details: details),
          )
          .then((_) {}, onError: (Object error) => logged.add('$error'));
      await keep('rc_2', details: details, driver: 'drv_B');
      await checks().retryPending();
      await idle();
    }
    expect(logged, isNotEmpty);
    expect(
      logged.where(
        (line) =>
            line.contains('my own words') || line.contains('something_else'),
      ),
      isEmpty,
    );
  });

  test('a broken store never stops a report', () async {
    SharedPreferences.setMockInitialValues({
      KeptRideCheckStore.prefKey: '[{"key":1},"x",{"key":"k","body":{}}]',
    });
    expect(await _store.read(), isEmpty);
    await checks().send(
      tripId: 'trp_1',
      body: report('rc_1', answer: 'ok'),
    );
    await idle();
    expect(posts, hasLength(1));
  });
}
