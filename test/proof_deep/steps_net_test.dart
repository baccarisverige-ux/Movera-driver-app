// Local proof only: lost answers and bad moments on the driver's steps.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/ride/active_ride_repository.dart';

import '../../integration_test/hold_ride_button.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../s6/s6_harness.dart';
import 'cash_end_test.dart' show texts, shows;

Map<String, Object?> cashTrip([int cash = 30000]) => {
  'paymentMethod': 'cash',
  'cashToCollect': money(cash),
  'fare': money(cash),
  'driverEarnings': money(cash * 4 ~/ 5),
  'driverTotal': money(cash * 4 ~/ 5),
};
Map<String, Object?> endedEarly(int cash) => {
  ...cashTrip(cash),
  'finish': {
    'endedEarly': true,
    'endedBy': 'rider',
    'total': money(cash),
    'cashToCollect': money(cash),
    'driverTotal': money(cash * 4 ~/ 5),
    'ratingAllowed': true,
  },
  'cancellation': {
    'actor': 'rider',
    'reasonCode': 'something_else',
    'fee': null,
  },
};

class Srv extends FakeServer {
  /// Commands done by the server whose answer never comes.
  final Set<String> lost = {};

  /// Commands that never reach the server.
  final Set<String> down = {};
  bool silent = false;
  int preview = 30000;
  final List<String> bodies = [];

  @override
  void change(
    String status, {
    String kind = 'trip_projection',
    Map<String, Object?> extra = const {},
    bool send = true,
    String tripKind = 'now',
  }) {
    super.change(
      status,
      kind: kind,
      extra: {...cashTrip(), ...extra},
      send: send && !silent,
      tripKind: tripKind,
    );
  }

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    final path = request.url.path;
    final verb = path.split('/').last;
    if (request is http.Request && request.method == 'POST') {
      bodies.add('$verb ${request.body}');
    }
    if (path.endsWith('/complete-preview')) {
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'previewId': 'cpv_1',
              'expiresAt': DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 2))
                  .toIso8601String(),
              'tripId': tripId,
              'total': money(preview),
              'cashDue': money(preview),
              'driverEarnings': money(preview * 4 ~/ 5),
              'driverTotal': money(preview * 4 ~/ 5),
              'earlyEnd': false,
              'fareLines': <Object>[],
            }),
          ),
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (down.contains(verb)) throw http.ClientException('no network');
    if (request.method == 'POST' &&
        path.startsWith('/api/v1/trips/$tripId/') &&
        const {'cancelled_by_rider', 'completed'}.contains(trip?['status'])) {
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'code': 'invalid_transition',
              'message': 'over',
              'projection': trip,
            }),
          ),
        ),
        409,
        headers: {'content-type': 'application/json'},
      );
    }
    final answer = await super.handle(request);
    if (lost.contains(verb)) throw http.ClientException('answer lost');
    return answer;
  }
}

class H extends Harness {
  H(super.tester);
  final Srv _s = Srv();
  @override
  Srv get server => _s;
  Future<void> openPanel() async {
    tester
        .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .last
        .controller!
        .animatePanelToSnapPoint();
    await frames(const Duration(seconds: 1));
  }

  Future<void> hold() async {
    if (heldRideButton.evaluate().isEmpty) await openPanel();
    debugPrint('HOLD SHOWN: ${texts(tester)}');
    await tester.ensureVisible(heldRideButton);
    await holdRideButton(tester, heldRideButton);
  }
}

PersistedActiveRide saved(ActiveRideStage stage) =>
    PersistedActiveRide.fromJson({
      ...savedTrip(stage).toJson(),
      'startedAt': DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 20))
          .toIso8601String(),
      'paidByCash': true,
      'paymentMethod': 'cash',
      'cashToCollect': '300 kr',
    })!;

void main() {
  testWidgets('C1 Start trip: the rider is on board on the server, the second '
      'half has no network, the rider ends the ride: cash is asked', (t) async {
    final h = H(t);
    h.server.change(
      'arrived',
      extra: {
        'waiting': {
          'arrivedAt': DateTime.now().toUtc().toIso8601String(),
          'freeUntil': DateTime.now()
              .toUtc()
              .add(const Duration(minutes: 2))
              .toIso8601String(),
          'noShowAt': DateTime.now()
              .toUtc()
              .add(const Duration(minutes: 5))
              .toIso8601String(),
          'chargedSeconds': 0,
        },
      },
    );
    h.server.activeTripId = tripId;
    await h.rides.save(saved(ActiveRideStage.waitingForRider));
    await h.openHome();
    h.server.down.add('start');
    await h.hold();
    await h.frames(const Duration(seconds: 2));
    debugPrint('C1 server ${h.server.trip!['status']} SHOWN: ${texts(t)}');
    // He drives; the stream brings news of the same status (an ETA tick).
    h.server.change('rider_onboard');
    await h.frames(const Duration(seconds: 12));
    debugPrint('C1 later SHOWN: ${texts(t)}');
    h.server.change('cancelled_by_rider', extra: endedEarly(20000));
    await h.frames(const Duration(seconds: 3));
    debugPrint('C1 end SHOWN: ${texts(t)} ISLAND ${h.islandTitles}');
    final told = shows(t, '200');
    await h.leave();
    expect(told, isTrue);
  });

  testWidgets('C1b as C1, no other news between: the rider ends the ride, '
      'the cash is asked', (t) async {
    final h = H(t);
    h.server.change(
      'arrived',
      extra: {
        'waiting': {
          'arrivedAt': DateTime.now().toUtc().toIso8601String(),
          'freeUntil': DateTime.now()
              .toUtc()
              .add(const Duration(minutes: 2))
              .toIso8601String(),
          'noShowAt': DateTime.now()
              .toUtc()
              .add(const Duration(minutes: 5))
              .toIso8601String(),
          'chargedSeconds': 0,
        },
      },
    );
    h.server.activeTripId = tripId;
    await h.rides.save(saved(ActiveRideStage.waitingForRider));
    await h.openHome();
    h.server.down.add('start');
    await h.hold();
    await h.frames(const Duration(seconds: 2));
    for (var i = 0; i < 6; i++) {
      h.server.live?.heartbeat();
      await h.frames(const Duration(seconds: 10));
    }
    debugPrint(
      'C1b driving, server ${h.server.trip!['status']} SHOWN: ${texts(t)}',
    );
    h.server.change('cancelled_by_rider', extra: endedEarly(20000));
    await h.frames(const Duration(seconds: 3));
    debugPrint('C1b end SHOWN: ${texts(t)} ISLAND ${h.islandTitles}');
    final told = shows(t, '200');
    await h.leave();
    expect(told, isTrue);
  });

  Future<H> sheet300(WidgetTester t) async {
    final h = H(t);
    h.server.change('in_trip');
    h.server.activeTripId = tripId;
    await h.rides.save(saved(ActiveRideStage.onTrip));
    await h.openHome();
    await h.frames(const Duration(seconds: 2));
    await h.openPanel();
    final finish = find.byKey(
      const ValueKey<String>('active-ride-finish-trip'),
    );
    await t.ensureVisible(finish);
    await holdRideButton(t, finish);
    await h.frames(const Duration(seconds: 2));
    final collect = find.byKey(
      const ValueKey<String>('active-ride-collect-cash'),
    );
    await t.ensureVisible(collect);
    await t.tap(collect);
    await h.frames(const Duration(seconds: 3));
    if (!shows(t, '300,00')) {
      final keys = [
        for (final e in find.byType(FilledButton).evaluate()) '${e.widget.key}',
      ];
      debugPrint('SHEET? $keys ${texts(t)}');
    }
    return h;
  }

  testWidgets('C2 the cash sheet is open with 300, the rider ends early and '
      'owes 200: the amount on top is 200', (t) async {
    final h = await sheet300(t);
    debugPrint('C2 first SHOWN: ${texts(t)}');
    final first = shows(t, '300,00');
    h.server.change('cancelled_by_rider', extra: endedEarly(20000));
    await h.frames(const Duration(seconds: 3));
    debugPrint('C2 rider ended SHOWN: ${texts(t)}');
    final told = shows(t, '200,00');
    final keys = [
      for (final e in t.allWidgets)
        if ('${e.key}'.contains('cash')) '${e.key}',
    ];
    debugPrint('C2 keys $keys');
    await t.tap(find.text('Continue').last);
    await h.frames(const Duration(seconds: 3));
    debugPrint('C2 after Continue SHOWN: ${texts(t)}');
    final old = shows(t, '300,00');
    await h.leave();
    expect(first, isTrue);
    expect(told, isTrue);
    expect(old, isFalse, reason: 'the old 300 kr is asked after the 200 kr');
  });

  testWidgets('C3 the cash sheet is open with 300, Movera completes the ride: '
      'still told what to collect', (t) async {
    final h = await sheet300(t);
    h.server.change(
      'completed',
      extra: {...endedEarly(30000)..remove('cancellation')},
    );
    await h.frames(const Duration(seconds: 3));
    debugPrint('C3 SHOWN: ${texts(t)}');
    final told = shows(t, '300,00');
    await h.leave();
    expect(told, isTrue);
  });
}
