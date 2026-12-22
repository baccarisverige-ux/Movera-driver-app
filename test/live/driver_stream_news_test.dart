// News the server sends without a new version, after the driver's own tap
// (LiveTripNews). The trip screen, the stream reader and the trip commands are
// the real ones; the server is fake. Server side:
//   a. waiting stopped / moved: src/trips/ride/geofence.ts writeWaiting, at a
//      stop writeStopVisits;
//   b. waiting alerts: src/trips/ride/timers.ts waitingAlertHandler;
//   c. the rider's Ride Check answer: src/safety/rideCheck.ts;
//   d. a route change comes WITH a new version (commands.ts touchTrip).
// The time is the app's own (fake) clock, a heartbeat every 10 s.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../s6/s6_harness.dart';

const _terms = {
  'currency': 'SEK',
  'freeWaitMin': 5,
  'waitPerMin': {'amountMinor': 500, 'currency': 'SEK'},
  'noShowAfterMin': 5,
  'noShowFee': {'amountMinor': 5000, 'currency': 'SEK'},
  'stopFreeWaitMin': 0,
  'stopWaitPerMin': {'amountMinor': 500, 'currency': 'SEK'},
  'autoArriveMeters': 100,
  'leaveMeters': 200,
};

String _ago(Duration d) => DateTime.now().toUtc().subtract(d).toIso8601String();

class _Server extends FakeServer {
  /// What every projection of this trip carries besides the status.
  Map<String, Object?> body = {'terms': _terms};

  /// The waiting the server writes at the driver's own Arrived.
  Map<String, Object?> waiting = {
    'arrivedAt': _ago(const Duration(minutes: 2)),
    'freeUntil': _ago(const Duration(minutes: -3)),
    'noShowAt': _ago(const Duration(minutes: -3)),
    'chargedSeconds': 0,
  };

  @override
  void change(
    String status, {
    String kind = 'trip_projection',
    Map<String, Object?> extra = const {},
    bool send = true,
    String tripKind = 'now',
  }) {
    if (status == 'arrived') body = {...body, 'waiting': waiting};
    super.change(
      status,
      kind: kind,
      extra: {...body, ...extra},
      send: send,
      tripKind: tripKind,
    );
  }

  /// The server's news with the version UNCHANGED (writeWaiting and co.).
  void sameVersion(Map<String, Object?> news) {
    body = {...body, ...news};
    final now = _ago(Duration.zero);
    trip = {...trip!, ...news};
    final sequence = log.length + 1;
    final envelope = <String, Object?>{
      'eventId': 'evt_$sequence',
      'tripId': tripId,
      'sequence': sequence,
      'version': trip!['version'],
      'kind': 'trip_projection',
      'occurredAt': now,
      'serverTime': now,
      'projection': trip,
    };
    log.add(envelope);
    live?.line('id: $sequence\ndata: ${jsonEncode(envelope)}\n\n');
  }

  /// While set, the answer to Arrived waits; its echo is already sent.
  Completer<void>? holdArrive;

  int get arrives => seen
      .where((r) => r.method == 'POST' && r.url.path.endsWith('/arrive'))
      .length;

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    if (holdArrive case final hold? when request.url.path.endsWith('/arrive')) {
      final answer = await super.handle(request);
      await hold.future;
      return answer;
    }
    if (request.url.path == '/api/v1/driver/trips/$tripId/stops/0/arrive') {
      seen.add(request);
      // stops.ts arriveAtStop: touchTrip, version + 1.
      change('in_trip', extra: _stopVisit());
      body = {...body, ..._stopVisit()};
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(trip))),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return super.handle(request);
  }

  int get reads => seen
      .where((r) => r.method == 'GET' && r.url.path == '/api/v1/trips/$tripId')
      .length;
}

const _stop = {'lat': 59.3326, 'lng': 18.0649, 'address': 'Odenplan'};
Map<String, Object?> _stopVisit({Map<String, Object?> more = const {}}) {
  final visit = {'arrivedAt': _ago(const Duration(minutes: 2)), ...more};
  return {
    'stops': [
      {..._stop, ...visit},
    ],
    'stopVisits': [
      {'stopIndex': 0, ...visit},
    ],
  };
}

class _H extends Harness {
  _H(super.tester);

  Future<void> openPanel() async {
    tester
        .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .last
        .controller!
        .animatePanelToSnapPoint();
    await frames(const Duration(seconds: 1));
  }

  /// How many times [seen] turned from false to true during [total].
  Future<int> times(bool Function() seen, Duration total) async {
    var count = 0, before = seen();
    for (var ms = 0; ms < total.inMilliseconds; ms += 100) {
      if (ms % 10000 == 0) server.live?.heartbeat();
      await tester.pump(const Duration(milliseconds: 100));
      final now = seen();
      if (now && !before) count++;
      before = now;
    }
    return count;
  }

  final _Server _server = _Server();
  @override
  _Server get server => _server;

  /// Seconds of the app's clock until [seen] is true; null = not within
  /// [limit]. The stream stays open (a heartbeat every 10 s).
  Future<int?> secondsUntil(
    bool Function() seen, {
    Duration limit = const Duration(minutes: 10),
  }) async {
    await frames(const Duration(seconds: 1));
    for (var s = 1; s <= limit.inSeconds; s++) {
      if (seen()) return s;
      if (s % 10 == 0) server.live?.heartbeat();
      await tester.pump(const Duration(seconds: 1));
    }
    return seen() ? limit.inSeconds : null;
  }
}

Future<_H> _ownArrived(WidgetTester tester, {Completer<void>? hold}) async {
  final h = _H(tester);
  h.server.holdArrive = hold;
  h.server.change('accepted', send: false);
  h.server.change('driver_to_pickup', send: false);
  await h.rides.save(savedTrip(ActiveRideStage.headingToPickup));
  await h.openHome();
  await h.frames(const Duration(seconds: 2));
  expect(find.byType(AcceptRide), findsOneWidget);
  final button = find.byKey(
    const ValueKey<String>('active-ride-arrived-button'),
  );
  if (button.evaluate().isEmpty) await h.openPanel();
  await tester.tap(button);
  await h.frames(const Duration(seconds: 3));
  expect(h.server.trip!['status'], 'arrived', reason: 'own Arrived was sent');
  expect(h.server.live, isNotNull, reason: 'the trip stream is open');
  return h;
}

Future<_H> _ownStart(WidgetTester tester, {bool withStop = false}) async {
  final h = _H(tester);
  if (withStop) {
    h.server.body = {
      ...h.server.body,
      'stops': [_stop],
    };
  }
  for (final s in ['accepted', 'driver_to_pickup', 'arrived']) {
    h.server.change(s, send: false);
  }
  h.server.change('rider_onboard', send: false);
  await h.rides.save(
    withStop
        ? PersistedActiveRide(
            tripId: tripId,
            stage: ActiveRideStage.onTrip,
            savedAt: DateTime.now(),
            riderName: 'Alva',
            fare: '54 kr',
            pickupLat: 59.332,
            pickupLng: 18.066,
            dropoffLat: 59.34,
            dropoffLng: 18.08,
            pickupAddress: 'Vasagatan 1, Stockholm',
            dropoffAddress: 'Kungsgatan 40, Stockholm',
            stopAddresses: const ['Odenplan'],
            stopPoints: const [GeoPoint(59.3326, 18.0649)],
          )
        : savedTrip(ActiveRideStage.onTrip),
  );
  await h.openHome();
  await h.frames(const Duration(seconds: 2));
  expect(find.byType(AcceptRide), findsOneWidget);
  unawaited(h.live.trips.start(tripId));
  await h.frames(const Duration(seconds: 2));
  expect(h.server.trip!['status'], 'in_trip');
  return h;
}

bool _shows(String text) => find.textContaining(text).evaluate().isNotEmpty;
bool _paused() => _shows('Waiting paused');
Map<String, Object?> _away(_H h) => {
  'waiting': {
    ...h.server.waiting,
    'away': {'since': _ago(Duration.zero)},
  },
};
Map<String, Object?> _alert(_H h, String kind) => {
  'waiting': {
    ...h.server.waiting,
    'alerts': [
      {'kind': kind, 'at': _ago(Duration.zero)},
    ],
  },
};

void main() {
  Future<void> check(
    WidgetTester tester,
    _H h,
    String name,
    void Function() news,
    bool Function() seen,
  ) async {
    expect(seen(), isFalse, reason: 'not on the screen before the news');
    final reads = h.server.reads;
    news();
    final seconds = await h.secondsUntil(seen);
    expect(h.server.reads, reads, reason: 'no own reading for it');
    await h.leave();
    expect(seconds, isNotNull, reason: '$name never reached the screen');
    expect(seconds, lessThanOrEqualTo(2), reason: '$name came late');
  }

  Map<String, Object?> change(String status) => {
    'dropoff': {'lat': 59.35, 'lng': 18.09, 'address': 'Nyagatan 9, Stockholm'},
    'fare': money(9900),
    'driverEarnings': money(8100),
    'routeChange': {
      'changeId': 'rc_1',
      'status': status,
      'dropoff': {
        'lat': 59.35,
        'lng': 18.09,
        'address': 'Nyagatan 9, Stockholm',
      },
      'stops': <Object>[],
      'answeredBy': 'system',
      'driverEarnings': money(8100),
      'total': money(9900),
    },
  };

  testWidgets('d. own Arrived, then a route change (version + 1)', (t) async {
    final h = await _ownArrived(t);
    await check(t, h, 'd-arrived route change', () {
      h.server.change('arrived', extra: change('accepted'));
    }, () => _shows('New price'));
  });

  testWidgets('d. own Start, then a route change (version + 1)', (t) async {
    final h = await _ownStart(t);
    await check(t, h, 'd-start route change', () {
      h.server.change('in_trip', extra: change('accepted'));
    }, () => _shows('New price'));
  });

  testWidgets('a. CONTROL away with version + 1 is shown', (t) async {
    final h = await _ownArrived(t);
    await check(t, h, 'a-control', () {
      h.server.waiting = _away(h)['waiting']! as Map<String, Object?>;
      h.server.change('arrived');
    }, _paused);
  });

  testWidgets('a. own Arrived, then he drives away: waiting paused', (t) async {
    final h = await _ownArrived(t);
    await check(t, h, 'a-away', () => h.server.sameVersion(_away(h)), _paused);
  });

  testWidgets('a. paused was read while the stream was down, then he comes '
      'back: waiting goes on', (t) async {
    final h = await _ownArrived(t);
    h.server.eventsMode = 'down';
    await h.server.live!.close();
    h.server.sameVersion(_away(h));
    final read = await h.secondsUntil(
      _paused,
      limit: const Duration(seconds: 60),
    );
    expect(read, isNotNull);
    h.server.eventsMode = 'sse';
    for (var i = 0; i < 90 && h.server.live == null; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(h.server.live, isNotNull, reason: 'the stream is back');
    await h.frames(const Duration(seconds: 2));
    expect(_paused(), isTrue);
    await check(t, h, 'a-back', () {
      h.server.sameVersion({
        'waiting': {...h.server.waiting, 'pausedSeconds': 60},
      });
    }, () => !_paused());
  });

  testWidgets('a. own Start and own Arrived at a stop, then he drives away: '
      'stop waiting paused', (t) async {
    final h = await _ownStart(t, withStop: true);
    unawaited(h.live.trips.arriveAtStop(tripId, 0));
    await h.frames(const Duration(seconds: 3));
    expect((h.server.trip!['stopVisits']! as List), hasLength(1));
    await check(t, h, 'a-stop away', () {
      h.server.sameVersion(
        _stopVisit(
          more: {
            'away': {'since': _ago(Duration.zero)},
          },
        ),
      );
    }, _paused);
  });

  for (final (kind, text) in [
    ('paid_waiting_started', 'Paid waiting has started'),
    ('no_show_possible', 'You can now mark a no-show'),
  ]) {
    testWidgets('b. CONTROL alert $kind with version + 1 is shown', (t) async {
      final h = await _ownArrived(t);
      await check(t, h, 'b-control $kind', () {
        h.server.waiting = _alert(h, kind)['waiting']! as Map<String, Object?>;
        h.server.change('arrived');
      }, () => _shows(text));
    });
    testWidgets('b. own Arrived, then the alert $kind', (t) async {
      final h = await _ownArrived(t);
      await check(
        t,
        h,
        'b-$kind',
        () => h.server.sameVersion(_alert(h, kind)),
        () => _shows(text),
      );
    });
  }

  // The driver app reads the rider's answer but no screen uses it: the same
  // texts are on the screen whether the event is dropped (same version) or
  // let through (version + 1).
  testWidgets('c. the rider answers the Ride Check: the driver screen has '
      'nothing to show for it', (t) async {
    List<String> texts() => [
      for (final e in find.byType(Text).evaluate())
        (e.widget as Text).data ?? '',
    ]..removeWhere((s) => RegExp(r'^[\d:]$').hasMatch(s));
    final h = await _ownStart(t);
    Map<String, Object?> ask(Map<String, Object?> answers) => {
      'rideCheck': {
        'checkId': 'rc_1',
        'trigger': 'long_stop',
        'askedAt': _ago(Duration.zero),
        'answerBy': _ago(const Duration(minutes: -2)),
        'answers': answers,
      },
    };
    final card = find.byKey(const ValueKey<String>('ride-check-layer'));
    h.server.sameVersion(ask({}));
    await h.frames(const Duration(seconds: 3));
    expect(card, findsOneWidget);
    final before = texts();
    final answered = ask({
      'rider': {'answer': 'ok', 'at': _ago(Duration.zero)},
    });
    h.server.sameVersion(answered);
    await h.frames(const Duration(seconds: 3));
    expect(card, findsOneWidget);
    final dropped = texts();
    h.server.change('in_trip', extra: answered);
    await h.frames(const Duration(seconds: 3));
    expect(card, findsOneWidget);
    expect(dropped, before);
    expect(texts(), before);
    await h.leave();
  });

  bool waitingStage() => find
      .byKey(const ValueKey<String>('active-ride-panel-waitingForRider'))
      .evaluate()
      .isNotEmpty;

  testWidgets('1. the echo comes before the answer to Arrived: one Arrived, '
      'no step back', (t) async {
    final hold = Completer<void>();
    final h = await _ownArrived(t, hold: hold);
    // The echo is in, the answer is not.
    expect(h.live.trips.projectionOf(tripId)!['status'], 'arrived');
    final began = waitingStage() ? 1 : 0;
    hold.complete();
    final turned = await h.times(waitingStage, const Duration(seconds: 20));
    expect(waitingStage(), isTrue);
    expect(began + turned, 1, reason: 'the waiting step began once');
    expect(h.server.arrives, 1);
    expect(h.server.trip!['version'], 3);
    // The first real news after it still comes.
    h.server.sameVersion(_away(h));
    await h.frames(const Duration(seconds: 1));
    expect(_paused(), isTrue);
    await h.leave();
  });

  testWidgets('2. a replay after a reconnect ends as the server has it, no '
      'alert a second time', (t) async {
    const paid = 'Paid waiting has started',
        free = 'You can now mark a no-show';
    final h = await _ownArrived(t);
    Map<String, Object?> waiting(Map<String, Object?> more) => {
      'waiting': {...h.server.waiting, ...more},
    };
    final alerts = [
      {'kind': 'paid_waiting_started', 'at': _ago(Duration.zero)},
    ];
    h.server.sameVersion(waiting({'alerts': alerts}));
    expect(await h.times(() => _shows(paid), const Duration(seconds: 20)), 1);
    h.server.eventsMode = 'down';
    await h.server.live!.close();
    h.server.sameVersion(
      waiting({
        'alerts': alerts,
        'away': {'since': _ago(Duration.zero)},
      }),
    );
    h.server.sameVersion(waiting({'alerts': alerts, 'pausedSeconds': 60}));
    h.server.sameVersion(
      waiting({
        'alerts': [
          ...alerts,
          {'kind': 'no_show_possible', 'at': _ago(Duration.zero)},
        ],
        'pausedSeconds': 60,
      }),
    );
    var paidAgain = 0, before = _shows(paid);
    void look() {
      if (_shows(paid) && !before) paidAgain++;
      before = _shows(paid);
    }

    // The reading while the stream is down already shows the last state.
    final read = await h.times(() {
      look();
      return _shows(free);
    }, const Duration(seconds: 15));
    h.server.eventsMode = 'sse';
    final replayed = await h.times(() {
      look();
      return _shows(free);
    }, const Duration(seconds: 90));
    expect(h.server.live, isNotNull, reason: 'the stream is back');
    expect(
      h.server.live!.after,
      lessThan(h.server.log.length - 2),
      reason: 'the three missed events were replayed',
    );
    expect(read + replayed, 1, reason: 'the no-show alert, once');
    expect(paidAgain, 0, reason: 'the paid alert, not again');
    expect(_paused(), isFalse);
    expect(
      h.live.trips.projectionOf(tripId)!['waiting'],
      jsonDecode(jsonEncode(h.server.trip!['waiting'])),
    );
    await h.leave();
  });

  testWidgets('3. each of the four notices comes once, without a sound or a '
      'vibration, also when the same content comes again', (t) async {
    final h = await _ownArrived(t);
    final signals = <String>[];
    t.binding.defaultBinaryMessenger.allMessagesHandler =
        (channel, handler, message) {
          var method = '';
          if (channel == SystemChannels.platform.name && message != null) {
            method = const JSONMethodCodec().decodeMethodCall(message).method;
          }
          if (RegExp(
            'haptic|vibra|sound|audio|tone|player',
            caseSensitive: false,
          ).hasMatch('$channel $method')) {
            signals.add('$channel $method');
          }
          return handler?.call(message);
        };
    addTearDown(
      () => t.binding.defaultBinaryMessenger.allMessagesHandler = null,
    );
    // The recorder hears a vibration when there is one.
    unawaited(HapticFeedback.selectionClick());
    await t.pump();
    expect(signals, hasLength(1));
    signals.clear();

    Future<void> once(
      String name,
      Map<String, Object?> waiting,
      bool Function() seen,
    ) async {
      h.server.waiting = waiting;
      h.server.sameVersion({'waiting': waiting});
      expect(
        await h.times(seen, const Duration(seconds: 20)),
        1,
        reason: '$name shows once',
      );
      h.server.sameVersion({'waiting': waiting});
      h.server.sameVersion({'waiting': waiting});
      expect(
        await h.times(seen, const Duration(seconds: 20)),
        0,
        reason: '$name does not come again',
      );
    }

    final start = h.server.waiting;
    await once('paused', {
      ...start,
      'away': {'since': _ago(Duration.zero)},
    }, _paused);
    await once('going on', {...start, 'pausedSeconds': 60}, () => !_paused());
    final paid = {'kind': 'paid_waiting_started', 'at': _ago(Duration.zero)};
    await once('paid waiting', {
      ...start,
      'pausedSeconds': 60,
      'alerts': [paid],
    }, () => _shows('Paid waiting has started'));
    await once('no-show', {
      ...start,
      'pausedSeconds': 60,
      'alerts': [
        paid,
        {'kind': 'no_show_possible', 'at': _ago(Duration.zero)},
      ],
    }, () => _shows('You can now mark a no-show'));
    expect(signals, isEmpty);
    await h.leave();
  });

  testWidgets('4. paused: "I\'m back at the pickup" is there and the clock '
      'stands; back: both go', (t) async {
    final h = await _ownArrived(t);
    if (find.byType(SlidingUpPanel).evaluate().isNotEmpty) await h.openPanel();
    final back = find.byKey(
      const ValueKey<String>('active-ride-back-at-pickup'),
    );
    final chip = find.byKey(const ValueKey<String>('active-ride-wait-paused'));
    // The clock is drawn digit by digit.
    String clock() => [
      for (final e
          in find
              .descendant(
                of: find.byType(AcceptRide),
                matching: find.byType(RichText),
              )
              .evaluate())
        if (RegExp(
          r'^[\d:]$',
        ).hasMatch((e.widget as RichText).text.toPlainText()))
          (e.widget as RichText).text.toPlainText(),
    ].join();
    // The wait clock follows the phone's own time, not the test's.
    Future<bool> runs() async {
      await h.frames(const Duration(seconds: 2));
      final before = clock();
      expect(before, matches(RegExp(r'^\d+:\d\d$')));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2100)),
      );
      await h.frames(const Duration(seconds: 2));

      return clock() != before;
    }

    expect(back, findsNothing);
    expect(await runs(), isTrue, reason: 'the clock runs before');
    h.server.sameVersion(_away(h));
    await h.frames(const Duration(seconds: 1));
    expect(chip, findsOneWidget);
    expect(back, findsOneWidget);
    expect(await runs(), isFalse, reason: 'the clock stands');
    h.server.sameVersion({
      'waiting': {...h.server.waiting, 'pausedSeconds': 4},
    });
    await h.frames(const Duration(seconds: 1));
    expect(chip, findsNothing);
    expect(back, findsNothing);
    expect(await runs(), isTrue, reason: 'the clock goes on');
    await h.leave();
  });
}
