// Decision 319, A.11: an on-trip offer over the ride. The offer is whole,
// under the black top, and safety works without answering it. Owner 24 Dec
// (wnext1): the red End early is not shown while the offer is up; it is
// back the moment the offer goes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';

import '../../integration_test/trip_options_way.dart';
import '../widget/home_top_harness.dart' show topFrames, endTop;
import 'ride_sheet_harness.dart';

void main() {
  for (final (size, text) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(402, 874), 1.0),
    (Size(390, 844), 2.0),
  ]) {
    for (final language in ['en', 'sv', 'fr']) {
      testWidgets('${size.width.toInt()} text $text $language', (tester) async {
        final small = size.width < 330;
        await pumpSheet(
          tester,
          (_) => sheetRide(stage: ActiveRideStage.onTrip),
          size: size,
          text: text,
          top: small ? 20 : 62,
          bottom: small ? 0 : 34,
          language: language,
          offers: true,
        );
        await topFrames(tester, 28);
        await shoot(tester, 'offer/${size.width.toInt()}-$text-$language');
        final card = tester.getRect(byKey('on-trip-radar-offer-button'));
        final black = tester.getRect(byKey('ride-top-black'));
        final shield = tester.getRect(
          byKey('active-ride-safety-above-offer').hitTestable(),
        );
        expect(byKey('active-ride-cancel-above-offer'), findsNothing);
        expect(byKey('active-ride-cancel-option').hitTestable(), findsNothing);
        // Nothing under the two buttons: no grey words behind them.
        final grey = byKey('ride-top-grey').hitTestable();
        if (grey.evaluate().isNotEmpty) {
          expect(shield.top, greaterThanOrEqualTo(tester.getRect(grey).bottom));
        }
        expect(shield.top, greaterThanOrEqualTo(black.bottom));
        expect(card.top - shield.bottom, greaterThanOrEqualTo(8));
        // Owner 24 Dec (wnext1): the offer sheet from edge to edge, its
        // Accept bar down through the phone's bottom edge.
        expect(card.bottom, size.height);
        expect(card.width, size.width);
        // The words of both ways are in sight, above the ring's count-down.
        final minutes = tester.getRect(find.textContaining('16').first);
        final count = tester.getRect(byKey('exclusive-timer'));
        expect(minutes.bottom, lessThan(count.top));

        // Safety without answering the offer.
        await tester.tap(byKey('active-ride-safety-above-offer'));
        await topFrames(tester, 8);
        expect(find.byType(SafetyToolKits), findsOneWidget);
        Navigator.of(tester.element(find.byType(SafetyToolKits))).pop();
        await topFrames(tester, 8);
        // The offer goes (Deny): End early is back on the ride sheet.
        await tester.tap(byKey('on-trip-radar-deny'));
        await topFrames(tester, 8);
        expect(byKey('on-trip-radar-offer-button'), findsNothing);
        await openTripOptions(tester);
        await topFrames(tester, 8);
        await tester.ensureVisible(byKey('active-ride-cancel-option'));
        await topFrames(tester, 4);
        expect(
          byKey('active-ride-cancel-option').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await endTop(tester);
      });
    }
  }
}
