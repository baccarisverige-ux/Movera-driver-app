// Owner 24 Dec (wnext1, A's order): the × stays at the top right of the
// next offer. A tap on it in the first half second after the sheet comes
// up refuses nothing (a finger on its way to the shield), a later tap
// denies as before. The red End early is not shown while the offer is up
// and is back the moment the offer goes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show endTop;

Future<void> _untilOffer(WidgetTester tester) async {
  final deny = byKey('on-trip-radar-deny');
  for (var i = 0; i < 400 && deny.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(deny, findsOneWidget);
}

void main() {
  testWidgets('a tap on the × in the first half second denies nothing', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      (_) => sheetRide(stage: ActiveRideStage.onTrip),
      size: const Size(402, 874),
      top: 62,
      bottom: 34,
      offers: true,
    );
    await _untilOffer(tester);
    final deny = byKey('on-trip-radar-deny');
    final card = byKey('on-trip-radar-offer-button');
    // The × at the top right of the sheet.
    final sheet = tester.getRect(card);
    final x = tester.getRect(deny);
    expect(x.center.dx, greaterThan(sheet.center.dx));
    expect(x.top - sheet.top, lessThan(80));
    // End early is not shown while the offer is up.
    expect(byKey('active-ride-cancel-above-offer'), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(deny, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(card, findsOneWidget, reason: 'refused in the first moment');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(deny, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(card, findsOneWidget, reason: 'still inside the half second');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(deny);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(card, findsNothing, reason: 'a later tap denies');
    expect(tester.takeException(), isNull);
    await endTop(tester);
  });
}
