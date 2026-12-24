// Decision 319, A.11: an on-trip offer over the ride. The offer is whole,
// under the black top, and safety and "End early" work without answering it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';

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
        final cancel = tester.getRect(
          byKey('active-ride-cancel-above-offer').hitTestable(),
        );
        // Nothing under the two buttons: no grey words behind them.
        final grey = byKey('ride-top-grey').hitTestable();
        if (grey.evaluate().isNotEmpty) {
          expect(shield.top, greaterThanOrEqualTo(tester.getRect(grey).bottom));
        }
        expect(shield.top, greaterThanOrEqualTo(black.bottom));
        expect(cancel.top, greaterThanOrEqualTo(black.bottom));
        expect(card.top - shield.bottom, greaterThanOrEqualTo(8));
        expect(card.top - cancel.bottom, greaterThanOrEqualTo(8));
        // Owner 24 Dec (wnext1): the offer sheet from edge to edge, its
        // Accept bar down through the phone's bottom edge.
        expect(card.bottom, size.height);
        expect(card.width, size.width);
        // The words of both ways are in sight, not under the count-down.
        final minutes = tester.getRect(find.textContaining('16').first);
        // Owner 24 Dec (wnext1): the count-down is the ring in the foot.
        final count = tester.getRect(byKey('exclusive-timer'));
        expect(minutes.bottom, lessThan(count.top));
        expect(minutes.bottom, lessThanOrEqualTo(size.height));

        await tester.tap(byKey('active-ride-cancel-above-offer'));
        await topFrames(tester, 8);
        expect(byKey('trip-cancellation-reasons-sheet'), findsOneWidget);
        Navigator.of(
          tester.element(byKey('trip-cancellation-reasons-sheet')),
        ).pop();
        await topFrames(tester, 8);
        if (byKey('active-ride-safety-above-offer').evaluate().isNotEmpty) {
          await tester.tap(byKey('active-ride-safety-above-offer'));
          await topFrames(tester, 8);
          expect(find.byType(SafetyToolKits), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await endTop(tester);
      });
    }
  }
}
