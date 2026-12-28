// The kept SOS after a sign-in and after a lost network: the next driver's
// SOS has its own retries, and while the network is the trouble the short
// waits hold. The app's own waits, on a clock the test moves.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Time that passes only in [elapse]; [sleep] is what the SOS waits with.
class _Clock {
  static final start = DateTime.utc(2026, 12, 26, 12);
  Duration at = Duration.zero;
  final _sleeping = <({Duration until, Completer<void> wake})>[];

  DateTime now() => start.add(at);

  Future<void> sleep(Duration wait) {
    final wake = Completer<void>();
    _sleeping.add((until: at + wait, wake: wake));
    return wake.future;
  }

  static Future<void> _settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> elapse(Duration time) async {
    final end = at + time;
    await _settle();
    while (true) {
      final due = _sleeping.where((s) => s.until <= end).toList()
        ..sort((a, b) => a.until.compareTo(b.until));
      if (due.isEmpty) break;
      final next = due.first;
      _sleeping.remove(next);
      at = next.until;
      next.wake.complete();
      await _settle();
    }
    at = end;
  }
}

const _s = Duration(seconds: 1);
const _min = Duration(minutes: 1);

void main() {
  late _Clock clock;

  /// Every call fails without an answer.
  late bool offline;

  /// What `GET /driver/profile` answers with the network there.
  late int profileStatus;
  late String? activeTrip;
  late int told;

  /// When Movera took an SOS (seconds) and for which trip, and when the trip
  /// was looked up.
  late List<(String, int)> took;
  late List<int> lookups;

  DriverSos sos() => DriverSos(
    now: clock.now,
    sleep: clock.sleep,
    api: ApiClient(
      client: MockClient((request) async {
        final get = request.method == 'GET';
        if (get) lookups.add(clock.at.inSeconds);
        if (offline) throw http.ClientException('offline');
        if (get) {
          return http.Response(
            jsonEncode(
              profileStatus == 200
                  ? {'activeTripId': activeTrip}
                  : {'code': 'x_error', 'message': 'x', 'requestId': 'r'},
            ),
            profileStatus,
          );
        }
        took.add((request.url.pathSegments[4], clock.at.inSeconds));
        return http.Response(jsonEncode({'incidentId': 'inc_1'}), 200);
      }),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore(),
    ),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({localDataOwnerKey: 'drv_A'});
    clock = _Clock();
    offline = true;
    profileStatus = 200;
    activeTrip = 'trp_2';
    told = 0;
    took = [];
    lookups = [];
    DriverSos.onExpired = () => told++;
  });

  tearDown(() async {
    offline = false;
    await clock.elapse(_min * 45);
    await DriverSos.resetForTesting();
    DriverSos.onExpired = null;
  });

  Future<PendingSos?> kept() => const PendingSosStore().read();

  /// An SOS that does not get through the quick tries (7 seconds).
  Future<void> failedPress({String? tripId}) async {
    DriverSosOutcome? outcome;
    unawaited(sos().send(tripId: tripId).then((o) => outcome = o));
    await clock.elapse(_s * 8);
    expect(outcome, DriverSosOutcome.failed);
  }

  Future<void> signOutAndIn(String driver) async {
    await DriverSos.signedOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(localDataOwnerKey, driver);
  }

  group('after a sign-out a new SOS has its own retries', () {
    for (final (name, next) in [
      ('another driver', 'drv_B'),
      ('the same driver', 'drv_A'),
    ]) {
      test(name, () async {
        await failedPress();
        await signOutAndIn(next);
        expect(told, 1, reason: 'the SOS of before: dropped and told');
        expect(await kept(), isNull);
        await clock.elapse(_min * 2);
        await failedPress();
        await clock.elapse(_s * 10);
        offline = false;
        await clock.elapse(_min);
        expect(took.map((t) => t.$1), ['trp_2']);
        expect(await kept(), isNull);
        expect(told, 1);
      });
    }

    test('with the trip known', () async {
      await failedPress(tripId: 'trp_1');
      await clock.elapse(_s * 80);
      await signOutAndIn('drv_B');
      await clock.elapse(_s * 20);
      await failedPress(tripId: 'trp_2');
      await clock.elapse(_s * 10);
      offline = false;
      await clock.elapse(_min);
      expect(took.map((t) => t.$1), ['trp_2'], reason: 'never the old one');
      expect(told, 1);
    });
  });

  group('without a known trip', () {
    test('while the network is gone the short waits hold', () async {
      await failedPress();
      await clock.elapse(_s * 18);
      offline = false;
      await clock.elapse(_min);
      // Back at 26 s; the tries after the quick ones: 7, 12, 22, 42 s.
      expect(took, [('trp_2', 42)]);
      expect(await kept(), isNull);
      expect(told, 0);
    });

    for (final status in [500, 503, 429, 408, 401]) {
      test('$status is trouble too, no answer about the trip', () async {
        await failedPress();
        offline = false;
        profileStatus = status;
        await clock.elapse(_s * 18);
        profileStatus = 200;
        await clock.elapse(_min);
        expect(took, [('trp_2', 42)]);
      });
    }

    test('the SOS goes out at once when the network is there', () async {
      offline = false;
      unawaited(sos().send());
      await clock.elapse(Duration.zero);
      expect(took, [('trp_2', 0)]);
    });

    Future<void> keepOne() => const PendingSosStore().save(
      PendingSos(
        key: 'sos-kept',
        driverId: 'drv_A',
        body: {'at': _Clock.start.toIso8601String()},
      ),
    );

    test(
      'Movera says there is no trip: looked up again after 5 minutes',
      () async {
        await keepOne();
        offline = false;
        activeTrip = null;
        unawaited(sos().retryPending());
        await clock.elapse(_s * 299);
        expect(lookups, [0]);
        activeTrip = 'trp_2';
        await clock.elapse(_s * 2);
        expect(lookups, [0, 300]);
        expect(took, [('trp_2', 300)]);
      },
    );

    test('Movera refuses the lookup (403): again after 5 minutes', () async {
      await keepOne();
      offline = false;
      profileStatus = 403;
      unawaited(sos().retryPending());
      await clock.elapse(_s * 299);
      expect(lookups, [0]);
      profileStatus = 200;
      await clock.elapse(_s * 2);
      expect(took, [('trp_2', 300)]);
    });

    test('older than 30 minutes: dropped and told, never sent', () async {
      await keepOne();
      unawaited(sos().retryPending());
      await clock.elapse(DriverSos.maxAge);
      expect(told, 0);
      expect(await kept(), isNotNull);
      await clock.elapse(_min * 5);
      expect(told, 1);
      expect(await kept(), isNull);
      offline = false;
      await clock.elapse(_min * 5);
      expect(took, isEmpty);
      expect(told, 1);
    });
  });
}
