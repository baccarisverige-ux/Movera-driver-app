// RED ON PURPOSE (proof, no repair yet). The server refuses a step and sends
// the trip back in the refusal. The app stores that trip without showing it.
// The stream event with the same content, coming only after the refusal, then
// equals the stored trip and is dropped as an echo of the own Arrived.
//
// Real refusals with the trip, at the same version, while the driver waits:
//   - no-show, driver_away_from_pickup: server src/trips/ride/cancel.ts;
//   - "I'm back at the pickup" when the server already let the clock go on:
//     arrive on an arrived trip, src/trips/commands.ts applyCommand.
// The event comes later when the stream was half open (nothing for 45 s, then
// a reconnect replays it) or is simply slower than the refusal.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../s6/s6_harness.dart';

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
      ...extra,
    },
    send: send,
    tripKind: tripKind,
  );

  /// geofence.ts writeWaiting: new waiting, the version unchanged.
  void write(Map<String, Object?> more) {
    waiting = _waiting(more);
    trip = {...trip!, 'waiting': waiting};
    final now = _ago(Duration.zero);
    log.add({
      'eventId': 'evt_${log.length + 1}',
      'tripId': tripId,
      'sequence': log.length + 1,
      'version': trip!['version'],
      'kind': 'trip_projection',
      'occurredAt': now,
      'serverTime': now,
      'projection': trip,
    });
    if (!silent) sendLast();
  }

  void sendLast() =>
      live?.line('id: ${log.length}\ndata: ${jsonEncode(log.last)}\n\n');

  http.StreamedResponse _refuse(String? reason) {
    refused.add(reason ?? 'invalid_transition');
    return http.StreamedResponse(
      Stream.value(
        utf8.encode(
          jsonEncode({
            'code': 'invalid_transition',
            'message': 'refused',
            'requestId': 'r1',
            'retryable': false,
            'reason': ?reason,
            'projection': trip,
          }),
        ),
      ),
      409,
      headers: {'content-type': 'application/json'},
    );
  }

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    final path = request.url.path;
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

  Future<void> noShow() async {
    await tap('island-waiting-timer');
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
    debugPrint(
      'REFUSED no-show: pause at refusal $atRefusal, 120 s later $after',
    );
    await h.leave();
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
    debugPrint('REFUSED no-show, half open: 170 s later $after');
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
    debugPrint('REFUSED back: still paused 120 s later $after');
    if (after) {
      await h.tap('active-ride-back-at-pickup');
      debugPrint('REFUSED back: paused after a second tap ${paused()}');
    }
    await h.leave();
    expect(after, isFalse, reason: 'the screen stays paused');
  });
}
