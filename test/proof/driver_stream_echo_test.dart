// PROOF ONLY (no repair in this branch). After the driver's own tap the trip
// stream drops every event with the same status and no newer version as an
// echo of that tap (api_driver_realtime.dart `ingest`, isOwnEcho). The server
// sends some news on purpose WITHOUT a new version:
//   a. waiting stopped / moved: server src/trips/ride/geofence.ts writeWaiting,
//      at a stop: writeStopVisits;
//   b. waiting alerts: server src/trips/ride/timers.ts waitingAlertHandler;
//   c. the rider's Ride Check answer: server src/safety/rideCheck.ts.
//   d. A route change is sent WITH a new version (commands.ts touchTrip).
// Each test: own tap on the real screen, then the server's event. The time is
// the app's own (fake) clock, with a heartbeat every 10 s so the stream lives.
// Tests that fail here show news the screen does not get.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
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

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) {
    if (request.url.path == '/api/v1/driver/trips/$tripId/stops/0/arrive') {
      seen.add(request);
      // stops.ts arriveAtStop: touchTrip, version + 1.
      change('in_trip', extra: _stopVisit());
      body = {...body, ..._stopVisit()};
      return Future.value(
        http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(trip))),
          200,
          headers: {'content-type': 'application/json'},
        ),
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

Future<_H> _ownArrived(WidgetTester tester) async {
  final h = _H(tester);
  h.server.change('accepted', send: false);
  h.server.change('driver_to_pickup', send: false);
  await h.rides.save(savedTrip(ActiveRideStage.headingToPickup));
  await h.openHome();
  await h.frames(const Duration(seconds: 2));
  expect(find.byType(AcceptRide), findsOneWidget);
  final button = find.byKey(
    const ValueKey<String>('active-ride-arrived-button'),
  );
  if (button.evaluate().isEmpty) {
    tester
        .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .last
        .controller!
        .animatePanelToSnapPoint();
    await h.frames(const Duration(seconds: 1));
  }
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
  void report(String name, int? seconds, _H h, int readsBefore) => debugPrint(
    'PROOF $name: ${seconds == null ? 'NOT within 600 s' : 'after $seconds s'}'
    ', own readings meanwhile: ${h.server.reads - readsBefore}',
  );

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
    report(name, seconds, h, reads);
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
    debugPrint('PROOF a-away, stream down: shown after $read s by the reading');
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
    ]..removeWhere((s) => RegExp(r'^\d+:\d\d$').hasMatch(s));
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
    debugPrint(
      'PROOF c texts before/dropped/passed: '
      '${before.length}/${dropped.length}/${texts().length}',
    );
    expect(dropped, before);
    expect(texts(), before);
    await h.leave();
  });
}
