// A step the server REFUSES can bring the trip back in the refusal. The app
// stores that trip, so the screen must show it at once: the stream event with
// the same content, coming only later, equals the stored trip and is dropped
// as an echo of the phone's own step.
//
// Shown only when that trip is at the step the screen shows. An ended trip,
// one back in the queue or one at another step changes nothing here: those
// keep their own paths.
//
// Real refusals with the trip (server src/trips): no-show while away
// (ride/cancel.ts), "I'm back" when the clock already goes on (commands.ts),
// arrived and stop taps too far away (tapPosition.ts, stops.ts), board without
// the PIN (ride/steps.ts). A wrong or locked PIN brings no trip.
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
import '../../integration_test/hold_ride_button.dart';

String _ago(Duration d) => DateTime.now().toUtc().subtract(d).toIso8601String();

class _Server extends FakeServer {
  static const _terms = {
    'currency': 'SEK',
    'freeWaitMin': 0,
    'waitPerMin': {'amountMinor': 500, 'currency': 'SEK'},
    'noShowAfterMin': 0,
    'noShowFee': {'amountMinor': 5000, 'currency': 'SEK'},
    'autoArriveMeters': 100,
    'leaveMeters': 200,
  };

  /// The no-show time is there at once, so the button can be pressed.
  final String _arrivedAt = _ago(const Duration(minutes: 2));
  late Map<String, Object?> waiting = _waiting();
  Map<String, Object?> away() => {
    'waiting': _waiting({
      'away': {'since': _ago(Duration.zero)},
    }),
  };
  Map<String, Object?> _waiting([Map<String, Object?> more = const {}]) => {
    'arrivedAt': _arrivedAt,
    'freeUntil': _arrivedAt,
    'noShowAt': _arrivedAt,
    'chargedSeconds': 0,
    ...more,
  };

  /// While true the stream carries nothing: no event, no heartbeat.
  bool silent = false;
  final List<String> refused = [];

  /// The next POST ending with [verb] is refused, once.
  ({String verb, int status, Map<String, Object?> body})? refusal;

  /// [verb] is refused with [reason] and brings the trip with [news]: the
  /// same version, and written on the server too. [only] = in the refusal
  /// alone.
  void refuse(
    String verb,
    String reason,
    Map<String, Object?> news, {
    Map<String, Object?> only = const {},
  }) {
    trip = {...trip!, ...news};
    if (news['waiting'] case final Map<String, Object?> now) waiting = now;
    refusal = (
      verb: verb,
      status: 409,
      body: {
        'code': 'invalid_transition',
        'reason': reason,
        'projection': {...trip!, ...only},
      },
    );
  }

  /// What every projection carries besides (the stops of the trip).
  Map<String, Object?> extras = {};

  /// The late event: the trip as the server has it, the version unchanged.
  void event([Map<String, Object?> more = const {}]) {
    trip = {...trip!, ...more};
    log.add(_envelope());
    sendLast();
  }

  Map<String, Object?> _envelope() => {
    'eventId': 'evt_${log.length + 1}',
    'tripId': tripId,
    'sequence': log.length + 1,
    'version': trip!['version'],
    'kind': 'trip_projection',
    'occurredAt': _ago(Duration.zero),
    'serverTime': _ago(Duration.zero),
    'projection': trip,
  };

  @override
  void change(
    String status, {
    String kind = 'trip_projection',
    Map<String, Object?> extra = const {},
    bool send = true,
    String tripKind = 'now',
  }) => super.change(
    status,
    kind: kind,
    extra: {
      'terms': _terms,
      if (status == 'arrived') 'waiting': waiting,
      ...extras,
      ...extra,
    },
    send: send,
    tripKind: tripKind,
  );

  /// geofence.ts writeWaiting: new waiting, the version unchanged.
  void write(Map<String, Object?> more) {
    waiting = _waiting(more);
    trip = {...trip!, 'waiting': waiting};
    log.add(_envelope());
    if (!silent) sendLast();
  }

  void sendLast() =>
      live?.line('id: ${log.length}\ndata: ${jsonEncode(log.last)}\n\n');

  http.StreamedResponse _json(int status, Object? body) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        status,
        headers: {'content-type': 'application/json'},
      );

  http.StreamedResponse _refuse(String? reason) {
    refused.add(reason ?? 'invalid_transition');
    return _json(409, {
      'code': 'invalid_transition',
      'reason': ?reason,
      'projection': trip,
    });
  }

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    final path = request.url.path;
    if (refusal case final no?
        when request.method == 'POST' && path.endsWith(no.verb)) {
      seen.add(request);
      refusal = null;
      refused.add('${no.body['reason'] ?? no.body['code']}');
      return _json(no.status, no.body);
    }
    // A server before the preview: the finish without a sheet first.
    if (path.endsWith('/complete-preview')) {
      return _json(404, {'code': 'not_found'});
    }
    if (path.endsWith('/pin/verify')) {
      seen.add(request);
      return _json(200, {'verifiedPinToken': 't', 'version': trip!['version']});
    }
    if (path == '/api/v1/driver/trips/$tripId/stops/0/arrive') {
      seen.add(request);
      extras = stopVisit();
      change('in_trip');
      return _json(200, trip);
    }
    if (request.method == 'POST' && trip?['status'] == 'arrived') {
      if (path.endsWith('/no-show') && waiting['away'] != null) {
        return _refuse('driver_away_from_pickup');
      }
      if (path.endsWith('/arrive') && waiting['away'] == null) {
        return _refuse(null);
      }
    }
    return super.handle(request);
  }
}

const _stop = {'lat': 59.3326, 'lng': 18.0649, 'address': 'Odenplan'};
Map<String, Object?> stopVisit({bool away = false}) {
  final visit = {
    'arrivedAt': _ago(const Duration(minutes: 2)),
    if (away) 'away': {'since': _ago(Duration.zero)},
  };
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

  Future<void> run(Duration total) async {
    for (var s = 0; s < total.inSeconds; s++) {
      if (s % 10 == 0 && !server.silent) server.live?.heartbeat();
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Finder key(String name) => find.byKey(ValueKey<String>(name));

  Future<void> tap(String name) async {
    await tester.ensureVisible(key(name));
    await tester.tap(key(name));
    await frames(const Duration(seconds: 1));
  }

  Future<void> openPanel() async {
    tester
        .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .last
        .controller!
        .animatePanelToSnapPoint();
    await frames(const Duration(seconds: 1));
  }

  Future<void> ownArrived() async {
    server.change('accepted', send: false);
    server.change('driver_to_pickup', send: false);
    await rides.save(savedTrip(ActiveRideStage.headingToPickup));
    await openHome();
    await frames(const Duration(seconds: 2));
    if (key('active-ride-arrived-button').evaluate().isEmpty) {
      await openPanel();
    }
    await tap('active-ride-arrived-button');
    await frames(const Duration(seconds: 2));
    expect(server.trip!['status'], 'arrived');
    expect(find.byType(AcceptRide), findsOneWidget);
    await openPanel();
  }

  /// On the trip, with a stop still to come when [stop].
  Future<void> onTrip({bool stop = false}) async {
    if (stop) {
      server.extras = {
        'stops': [_stop],
      };
    }
    for (final s in ['accepted', 'driver_to_pickup', 'arrived']) {
      server.change(s, send: false);
    }
    server.change('in_trip', send: false);
    final saved = savedTrip(ActiveRideStage.onTrip);
    await rides.save(
      !stop
          ? saved
          : PersistedActiveRide(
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
            ),
    );
    await openHome();
    await frames(const Duration(seconds: 2));
    await openPanel();
  }

  Future<void> slideNow() async {
    final action = key('active-ride-primary-action');
    await tester.ensureVisible(action);
    await holdRideButton(tester, action);
  }

  Future<void> slide() async {
    await slideNow();
    await frames(const Duration(seconds: 2));
  }

  /// How often [seen] turned true during [total].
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

  Future<void> noShow() async {
    await tap('active-ride-wait-phase');
    await tap('waiting-no-show-cancel');
    await tap('confirm-trip-cancellation');
    await frames(const Duration(seconds: 2));
  }
}

void main() {
  bool paused() => find.textContaining('Waiting paused').evaluate().isNotEmpty;

  testWidgets('CONTROL: the late event without a refused step shows the '
      'pause', (tester) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.silent = true;
    h.server.write({
      'away': {'since': _ago(Duration.zero)},
    });
    await h.run(const Duration(seconds: 3));
    expect(paused(), isFalse);
    h.server.silent = false;
    h.server.sendLast();
    await h.run(const Duration(seconds: 2));
    expect(paused(), isTrue);
    await h.leave();
  });

  testWidgets('no-show refused (away), then the event: the pause shows', (
    tester,
  ) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.silent = true;
    h.server.write({
      'away': {'since': _ago(Duration.zero)},
    });
    await h.noShow();
    expect(h.server.refused, ['driver_away_from_pickup']);
    final atRefusal = paused();
    h.server.silent = false;
    h.server.sendLast();
    await h.run(const Duration(seconds: 120));
    final after = paused();
    await h.leave();
    expect(atRefusal, isTrue, reason: 'shown with the refusal itself');
    expect(after, isTrue, reason: 'the pause never reached the screen');
  });

  testWidgets('no-show refused on a half-open stream, the reconnect replays '
      'the event: the pause shows', (tester) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.silent = true;
    h.server.write({
      'away': {'since': _ago(Duration.zero)},
    });
    await h.noShow();
    expect(h.server.refused, ['driver_away_from_pickup']);
    final before = h.server.connections.length;
    await h.run(const Duration(seconds: 50));
    h.server.silent = false;
    await h.run(const Duration(seconds: 120));
    expect(h.server.connections.length, greaterThan(before));
    expect(h.server.connections.last.after, h.server.log.length - 1);
    final after = paused();
    await h.leave();
    expect(after, isTrue, reason: 'the pause never reached the screen');
  });

  testWidgets('"I\'m back" refused (the server went on already), then the '
      'event: the pause goes', (tester) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.write({
      'away': {'since': _ago(Duration.zero)},
    });
    await h.run(const Duration(seconds: 2));
    expect(paused(), isTrue);
    if (h.key('active-ride-back-at-pickup').evaluate().isEmpty) {
      await h.openPanel();
    }
    h.server.silent = true;
    h.server.write({'pausedSeconds': 2});
    await h.tap('active-ride-back-at-pickup');
    expect(h.server.refused, ['invalid_transition']);
    h.server.silent = false;
    h.server.sendLast();
    await h.run(const Duration(seconds: 120));
    final after = paused();
    if (after) {
      await h.tap('active-ride-back-at-pickup');
    }
    await h.leave();
    expect(after, isFalse, reason: 'the screen stays paused');
  });

  bool shows(String text) => find.textContaining(text).evaluate().isNotEmpty;
  bool price() => shows('New price');
  final fare = {'fare': money(9900), 'driverEarnings': money(8100)};
  int posts(_H h, String verb) => h.server.seen
      .where((r) => r.method == 'POST' && r.url.path.endsWith(verb))
      .length;
  int reads(_H h) => h.server.seen
      .where((r) => r.method == 'GET' && r.url.path == '/api/v1/trips/$tripId')
      .length;

  /// The refusal showed [seen]; the late event shows nothing a second time.
  Future<void> once(_H h, bool Function() seen, String what) async {
    final read = reads(h);
    h.server.event();
    expect(await h.times(seen, const Duration(seconds: 20)), 0, reason: what);
    expect(reads(h), read, reason: 'no own reading');
  }

  testWidgets('no-show refused with a waiting alert: once, its words stay', (
    tester,
  ) async {
    final h = _H(tester);
    await h.ownArrived();
    bool alert() => shows('You can now mark a no-show');
    h.server.refuse('/no-show', 'no_show_too_early', {
      'waiting': {
        ...h.server.waiting,
        'alerts': [
          {'kind': 'no_show_possible', 'at': _ago(Duration.zero)},
        ],
      },
    });
    expect(alert(), isFalse);
    await h.tap('active-ride-wait-phase');
    await h.tap('waiting-no-show-cancel');
    await tester.tap(h.key('confirm-trip-cancellation'));
    final shown = await h.times(alert, const Duration(seconds: 20));
    expect(shown, 1);
    await once(h, alert, 'the alert again');
    await h.leave();
  });

  // On the way to the pickup there is no waiting: the content is the price.
  testWidgets('Arrived refused (not at the pickup): what it brought shows '
      'once', (tester) async {
    final h = _H(tester);
    h.server.change('accepted', send: false);
    h.server.change('driver_to_pickup', send: false);
    await h.rides.save(savedTrip(ActiveRideStage.headingToPickup));
    await h.openHome();
    await h.frames(const Duration(seconds: 2));
    await h.openPanel();
    h.server.event({'fare': money(5400)});
    await h.run(const Duration(seconds: 8));
    expect(price(), isFalse);
    h.server.refuse('/arrive', 'not_at_pickup', fare);
    await tester.ensureVisible(h.key('active-ride-arrived-button'));
    await tester.tap(h.key('active-ride-arrived-button'));
    expect(await h.times(price, const Duration(seconds: 20)), 1);
    expect(h.server.refused, ['not_at_pickup']);
    expect(posts(h, '/arrive'), 1);
    expect(h.key('active-ride-panel-waitingForRider'), findsNothing);
    await once(h, price, 'the price again');
    await h.leave();
  });

  testWidgets('a price already shown is not shown again by a refusal', (
    tester,
  ) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.change('arrived', extra: fare);
    expect(await h.times(price, const Duration(seconds: 10)), 1);
    expect(price(), isFalse);
    h.server.refuse('/board', 'invalid_transition', fare);
    await h.slideNow();
    expect(await h.times(price, const Duration(seconds: 10)), 0);
    expect(h.server.refused, ['invalid_transition']);
    await h.leave();
  });

  testWidgets('Start refused: the pause shows, still waiting', (tester) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.refuse('/board', 'invalid_transition', h.server.away());
    await h.slide();
    expect(h.server.refused, ['invalid_transition']);
    expect(paused(), isTrue);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(posts(h, '/start'), 0);
    await once(h, paused, 'the pause again');
    expect(paused(), isTrue);
    await h.leave();
  });

  testWidgets('Start refused with pin_required: the pause shows, the PIN '
      'entry opens', (tester) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.refuse('/board', 'pin_required', h.server.away());
    await h.slide();
    expect(h.server.refused, ['pin_required']);
    expect(h.key('pickup-pin-screen'), findsOneWidget);
    expect(paused(), isTrue);
    await once(h, paused, 'the pause again');
    await h.leave();
  });

  Future<_H> pinEntry(WidgetTester tester) async {
    final h = _H(tester);
    h.server.extras = {'pinRequired': true, 'pinVerified': false};
    await h.ownArrived();
    await h.slide();
    expect(h.key('pickup-pin-screen'), findsOneWidget);
    return h;
  }

  testWidgets('Start with the right PIN, board refused: the pause shows', (
    tester,
  ) async {
    final h = await pinEntry(tester);
    h.server.refuse('/board', 'invalid_transition', h.server.away());
    await tester.enterText(h.key('pickup-pin-field'), '0420');
    await h.frames(const Duration(seconds: 2));
    expect(h.server.refused, ['invalid_transition']);
    expect(paused(), isTrue);
    await once(h, paused, 'the pause again');
    await h.leave();
  });

  for (final (reason, status, more) in [
    (
      'pin_wrong',
      400,
      {
        'details': ['attemptsLeft=2'],
      },
    ),
    ('pin_locked', 429, {'retryAfterSeconds': 240}),
  ]) {
    testWidgets('$reason brings no trip: nothing changes, the later event '
        'shows the pause', (tester) async {
      final h = await pinEntry(tester);
      h.server.refusal = (
        verb: '/pin/verify',
        status: status,
        body: {'code': 'invalid_request', 'reason': reason, ...more},
      );
      await tester.enterText(h.key('pickup-pin-field'), '1111');
      await h.frames(const Duration(seconds: 2));
      expect(h.server.refused, [reason]);
      expect(paused(), isFalse);
      expect(h.key('pickup-pin-screen'), findsOneWidget);
      h.server.event(h.server.away());
      await h.frames(const Duration(seconds: 1));
      expect(paused(), isTrue);
      await h.leave();
    });
  }

  testWidgets('stop arrive refused: the stop pause it brought shows', (
    tester,
  ) async {
    final h = _H(tester);
    await h.onTrip(stop: true);
    h.server.refuse('/stops/0/arrive', 'not_at_stop', stopVisit(away: true));
    await h.tap('active-ride-arrived-button');
    await h.frames(const Duration(seconds: 1));
    expect(h.server.refused, ['not_at_stop']);
    expect(paused(), isTrue);
    await once(h, paused, 'the stop pause again');
    await h.leave();
  });

  testWidgets('stop leave refused: the stop pause it brought shows', (
    tester,
  ) async {
    final h = _H(tester);
    await h.onTrip(stop: true);
    await h.tap('active-ride-arrived-button');
    await h.frames(const Duration(seconds: 2));
    expect(paused(), isFalse);
    h.server.refuse('/stops/0/leave', 'not_on_trip', stopVisit(away: true));
    await h.slide();
    expect(h.server.refused, ['not_on_trip']);
    expect(paused(), isTrue);
    await once(h, paused, 'the stop pause again');
    await h.leave();
  });

  // Finish leaves no waiting to pause: the content is the price.
  testWidgets('Finish refused: what it brought shows once, not finished', (
    tester,
  ) async {
    final h = _H(tester);
    await h.onTrip();
    h.server.event({'fare': money(5400)});
    await h.run(const Duration(seconds: 8));
    expect(price(), isFalse);
    h.server.refuse('/complete', 'invalid_transition', fare);
    await h.slide();
    await tester.tap(h.key('cash-complete-ride'));
    expect(await h.times(price, const Duration(seconds: 20)), 1);
    expect(h.server.refused, ['invalid_transition']);
    expect(h.server.trip!['status'], 'in_trip');
    await once(h, price, 'the price again');
    await h.leave();
  });

  for (final status in [
    'driver_to_pickup',
    'in_trip',
    'searching',
    'cancelled_by_rider',
    'cancelled_by_admin',
  ]) {
    testWidgets('a refusal with the trip $status: the waiting is not changed '
        'by it', (tester) async {
      final h = _H(tester);
      await h.ownArrived();
      h.server.event({'fare': money(5400)});
      await h.run(const Duration(seconds: 8));
      h.server.refuse(
        '/no-show',
        'invalid_transition',
        const {},
        only: {...h.server.away(), ...fare, 'status': status},
      );
      await h.tap('active-ride-wait-phase');
      await h.tap('waiting-no-show-cancel');
      await tester.tap(h.key('confirm-trip-cancellation'));
      expect(await h.times(price, const Duration(seconds: 4)), 0);
      expect(h.server.refused, ['invalid_transition']);
      expect(paused(), isFalse);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(h.key('active-ride-panel-waitingForRider'), findsOneWidget);
      if (status == 'searching' || status.startsWith('cancelled')) {
        // The end itself comes on the stream, as before.
        h.server.change(status);
        await h.frames(const Duration(seconds: 6));
        // Its own end: the end sheet, or the waiting step is gone.
        if (status == 'cancelled_by_admin') {
          expect(h.key('trip-outcome-sheet'), findsOneWidget);
        } else {
          expect(h.key('active-ride-panel-waitingForRider'), findsNothing);
        }
      }
      await h.leave();
    });
  }

  testWidgets('a refusal without a trip: only its message, as before', (
    tester,
  ) async {
    final h = _H(tester);
    await h.ownArrived();
    h.server.refusal = (
      verb: '/board',
      status: 503,
      body: {'code': 'unavailable'},
    );
    await h.slide();
    expect(h.server.refused, ['unavailable']);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(paused(), isFalse);
    h.server.event(h.server.away());
    await h.frames(const Duration(seconds: 1));
    expect(paused(), isTrue);
    await h.leave();
  });
}
