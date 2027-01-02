// Local proof only: how a pay-in-car ride ends that this phone did not end.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';

import '../s6/s6_harness.dart';

const _cash = {'paymentMethod': 'cash'};
Map<String, Object?> _live() => {
  ..._cash,
  'cashToCollect': money(30000),
  'fare': money(30000),
  'driverEarnings': money(24000),
  'driverTotal': money(24000),
};
Map<String, Object?> _ended(int cash, {bool rider = false}) => {
  ..._live(),
  'fare': money(cash),
  'cashToCollect': money(cash),
  'driverEarnings': money(cash * 4 ~/ 5),
  'driverTotal': money(cash * 4 ~/ 5),
  'finish': {
    'endedEarly': rider,
    if (rider) 'endedBy': 'rider',
    'total': money(cash),
    'cashToCollect': money(cash),
    'driverTotal': money(cash * 4 ~/ 5),
    'owedToMovera': money(cash ~/ 5),
    'ratingAllowed': true,
  },
  if (rider)
    'cancellation': {
      'actor': 'rider',
      'reasonCode': 'something_else',
      'fee': null,
    },
};

List<String> texts(WidgetTester t) => [
  for (final w in t.widgetList<Text>(find.byType(Text)))
    w.data ?? w.textSpan?.toPlainText() ?? '',
];
bool shows(WidgetTester t, String n) => texts(t).any((s) => s.contains(n));

PersistedActiveRide _saved(ActiveRideStage stage) {
  final json = savedTrip(stage).toJson();
  return PersistedActiveRide.fromJson({
    ...json,
    'paidByCash': true,
    'paymentMethod': 'cash',
    'cashToCollect': '300 kr',
  })!;
}

void main() {
  testWidgets('A1 Movera completes a pay-in-car ride while the driver has the '
      'trip open: he is told what to collect', (t) async {
    final h = Harness(t);
    h.server.change('in_trip', extra: _live());
    h.server.activeTripId = tripId;
    await h.rides.save(_saved(ActiveRideStage.onTrip));
    await h.openHome();
    h.server.change('completed', extra: _ended(30000));
    await h.frames(const Duration(seconds: 3));
    debugPrint('A1 SHOWN: ${texts(t)}');
    final told = shows(t, '300');
    expect(told, isTrue, reason: 'the ride ended, 300 kr is booked as taken');
    await t.tap(find.text('Continue').last);
    await h.frames(const Duration(seconds: 4));
    debugPrint('A1 after OK SHOWN: ${texts(t)} ISLAND ${h.islandTitles}');
    await h.leave();
  });

  testWidgets('A2 the same, app closed at that moment, opened again', (
    t,
  ) async {
    final h = Harness(t);
    h.server.change('in_trip', extra: _live());
    h.server.change('completed', extra: _ended(30000));
    await h.rides.save(_saved(ActiveRideStage.onTrip));
    await h.openHome();
    await h.frames(const Duration(seconds: 5));
    debugPrint('A2 SHOWN: ${texts(t)}  ISLAND ${h.islandTitles}');
    final told =
        shows(t, '300') || h.islandTitles.any((s) => s.contains('300'));
    await h.leave();
    expect(told, isTrue);
  });

  testWidgets('B1 the rider ends early, trip open', (t) async {
    final h = Harness(t);
    h.server.change('in_trip', extra: _live());
    h.server.activeTripId = tripId;
    await h.rides.save(_saved(ActiveRideStage.onTrip));
    await h.openHome();
    h.server.change('cancelled_by_rider', extra: _ended(20000, rider: true));
    await h.frames(const Duration(seconds: 3));
    debugPrint('B1 SHOWN: ${texts(t)}');
    final told = shows(t, '200');
    await h.leave();
    expect(told, isTrue);
  });

  testWidgets('B2 the rider ends early while the app is closed, opened again', (
    t,
  ) async {
    final h = Harness(t);
    h.server.change('in_trip', extra: _live());
    h.server.change('cancelled_by_rider', extra: _ended(20000, rider: true));
    await h.rides.save(_saved(ActiveRideStage.onTrip));
    await h.openHome();
    await h.frames(const Duration(seconds: 5));
    debugPrint('B2 SHOWN: ${texts(t)}  ISLAND ${h.islandTitles}');
    final told = shows(t, '200');
    await h.leave();
    expect(told, isTrue);
  });

  testWidgets('B3 as B2, but the phone copy is one step behind', (t) async {
    final h = Harness(t);
    h.server.change('in_trip', extra: _live());
    h.server.change('cancelled_by_rider', extra: _ended(20000, rider: true));
    await h.rides.save(_saved(ActiveRideStage.waitingForRider));
    await h.openHome();
    await h.frames(const Duration(seconds: 5));
    debugPrint('B3 SHOWN: ${texts(t)}  ISLAND ${h.islandTitles}');
    final told = shows(t, '200');
    await h.leave();
    expect(told, isTrue);
  });
}
