// RED PROOF (audit 2027-01-01, fault 2). The driver cancels before the pickup
// and gets no answer. (A) The server did cancel; (B) the cancel never arrived
// and Movera takes the ride back later. SAFE: the trip screen closes, because
// he is no longer on that trip. The cancel is tapped on the real screen.
//
// All waiting is the test's fake time; no date is written down or compared.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../s6/s6_harness.dart';

const _emergency = 'driver_emergency_before_start';

enum _Line {
  good,

  /// The server does the cancel, the answer is lost.
  answerLost,

  /// The cancel never reaches the server.
  neverArrives,
}

class _LossyServer extends FakeServer {
  _Line line = _Line.good;

  /// Cancels the phone sent, by reason.
  final cancels = <String>[];

  /// As src/http/idempotency.ts: the same key again gets the first answer.
  final _answered = <String, Map<String, Object?>>{};

  /// The trip is not his any more (`readOwnTrip`, `lockOwnTrip`: 404).
  void takeBack() {
    trip = null;
    eventsMode = 'gone';
    for (final c in connections) {
      if (!c.closed) unawaited(c.close());
    }
  }

  http.StreamedResponse _answer(int status, Object body) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        status,
        headers: {'content-type': 'application/json'},
      );

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    if (request.method != 'POST' || !request.url.path.endsWith('/cancel')) {
      return super.handle(request);
    }
    seen.add(request);
    final body = jsonDecode((request as http.Request).body) as Map;
    cancels.add(body['reasonCode'] as String);
    if (line == _Line.neverArrives) {
      throw http.ClientException('no connection');
    }
    final key = request.headers.entries
        .firstWhere((h) => h.key.toLowerCase() == 'idempotency-key')
        .value;
    if (_answered[key] case final first?) return _answer(200, first);
    final mine = trip;
    if (mine == null) {
      return _answer(404, {'code': 'not_found', 'reason': 'trip_not_found'});
    }
    _answered[key] = {
      ...mine,
      'status': 'searching',
      'version': (mine['version']! as int) + 1,
    };
    takeBack();
    if (line == _Line.answerLost) throw http.ClientException('answer lost');
    return _answer(200, _answered[key]!);
  }
}

class _H extends Harness {
  _H(super.tester, {_LossyServer? server, MemoryActiveRideRepository? rides})
    : server = server ?? _LossyServer(),
      rides = rides ?? MemoryActiveRideRepository();
  @override
  // ignore: overridden_fields
  final _LossyServer server;
  @override
  // ignore: overridden_fields
  final MemoryActiveRideRepository rides;

  int get tripScreens =>
      find.byType(AcceptRide, skipOffstage: false).evaluate().length;

  /// He is on his way to the pickup, the trip is on screen.
  Future<void> onTheWay() async {
    server.change('accepted', send: false);
    server.change('driver_to_pickup', send: false);
    await rides.save(savedTrip(ActiveRideStage.headingToPickup));
    await openHome();
    await frames(const Duration(seconds: 2));
    expect(tripScreens, 1);
  }

  Future<void> _tap(String key) async {
    final button = find.byKey(ValueKey<String>(key));
    await tester.ensureVisible(button);
    await frames(const Duration(milliseconds: 300));
    await tester.tap(button);
    await frames(const Duration(seconds: 1));
  }

  /// Cancel ride, the reason, "Yes, cancel", as the driver taps them.
  Future<void> tapCancel(String reason) async {
    final sent = server.cancels.length;
    final panel = find.byType(SlidingUpPanel).last;
    unawaited(tester.widget<SlidingUpPanel>(panel).controller!.open());
    await frames(const Duration(seconds: 2));
    await _tap('current-trip-more');
    await _tap('active-ride-cancel-option');
    await _tap('trip-cancel-reason-$reason');
    await _tap('confirm-trip-cancellation');
    await frames(const Duration(seconds: 2));
    expect(server.cancels.skip(sent), [reason], reason: 'the tap was sent');
  }

  Future<void> backgroundAndBack() async {
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ].forEach(lifecycle);
    await frames(const Duration(seconds: 1));
    [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(lifecycle);
    await frames(const Duration(seconds: 30));
  }

  /// The trip screens at every step.
  Future<Map<String, int>> watch() async {
    await frames(const Duration(seconds: 60));
    final after60 = tripScreens;
    await backgroundAndBack();
    return {'after 60 s': after60, 'after background and back': tripScreens};
  }

  /// The app closed and opened again with what the phone had stored.
  Future<_H> restart() async {
    await leave();
    final next = _H(tester, server: server, rides: rides);
    await next.openHome();
    await next.frames(const Duration(seconds: 30));
    return next;
  }
}

const _gone = {'after 60 s': 0, 'after background and back': 0};

void main() {
  testWidgets('CONTROL taken back without a cancel tap: the trip screen '
      'closes', (tester) async {
    final h = _H(tester);
    await h.onTheWay();
    h.server.takeBack();
    expect(await h.watch(), _gone);
    await h.leave();
  });

  testWidgets('CONTROL cancel tapped, answer received: the trip screen '
      'closes', (tester) async {
    final h = _H(tester);
    await h.onTheWay();
    await h.tapCancel(_emergency);
    expect(await h.watch(), _gone);
    await h.leave();
  });

  testWidgets('A: the server cancelled, ANSWER LOST: the trip screen closes', (
    tester,
  ) async {
    final h = _H(tester);
    await h.onTheWay();
    h.server.line = _Line.answerLost;
    await h.tapCancel(_emergency);
    expect(h.server.trip, isNull, reason: 'the server took it from him');
    final seen = await h.watch();
    await h.leave();
    expect(seen, _gone);
  });

  testWidgets('B: the cancel NEVER ARRIVED, the ride is taken back later: '
      'the trip screen closes', (tester) async {
    final h = _H(tester);
    await h.onTheWay();
    h.server.line = _Line.neverArrives;
    await h.tapCancel(_emergency);
    await h.frames(const Duration(seconds: 20));
    expect(h.server.trip, isNotNull, reason: 'still his on the server');
    expect(h.tripScreens, 1, reason: 'still his: the trip stays on screen');
    h.server.takeBack();
    final seen = await h.watch();
    await h.leave();
    expect(seen, _gone);
  });

  testWidgets('SOFTENER A: Cancel again with the SAME reason, the line is '
      'back: the trip screen closes', (tester) async {
    final h = _H(tester);
    await h.onTheWay();
    h.server.line = _Line.answerLost;
    await h.tapCancel(_emergency);
    await h.frames(const Duration(seconds: 10));
    h.server.line = _Line.good;
    // A repaired app may have closed it already.
    if (h.tripScreens > 0) await h.tapCancel(_emergency);
    await h.frames(const Duration(seconds: 15));
    final seen = h.tripScreens;
    await h.leave();
    expect(seen, 0);
  });

  testWidgets('SOFTENER CONTROL the app is closed and opened while the trip '
      'is still his: the trip screen opens again', (tester) async {
    final h = _H(tester);
    await h.onTheWay();
    final again = await h.restart();
    expect(again.tripScreens, 1);
    await again.leave();
  });

  for (final line in [_Line.answerLost, _Line.neverArrives]) {
    final name = line == _Line.answerLost ? 'A' : 'B';
    testWidgets('SOFTENER $name: the app is closed and opened: the trip '
        'screen is gone', (tester) async {
      final h = _H(tester);
      await h.onTheWay();
      h.server.line = line;
      await h.tapCancel(_emergency);
      await h.frames(const Duration(seconds: 10));
      if (line == _Line.neverArrives) h.server.takeBack();
      await h.frames(const Duration(seconds: 10));
      final again = await h.restart();
      final seen = again.tripScreens;
      await again.leave();
      expect(seen, 0);
    });
  }
}
