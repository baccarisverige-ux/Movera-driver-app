// Owner 24 Dec (wnext1): the next offer during a trip on N5's offer sheet.
// Today's facts only, the × is Deny, the blue bar is Accept, the ring
// counts the seconds; the shield stays above the sheet. On the iPhone's
// wrapper (flutter_test_config.dart), in en, sv and fr, 320 wide and with
// large text. Pictures with --dart-define=RIDE_SHOTS=<dir>.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../harness/iphone_interceptor.dart';
import '../widget/home_top_harness.dart' show topFrames, endTop;
import 'ride_sheet_harness.dart';

void main() {
  setUp(() {
    expect(
      PointerInterceptorPlatform.instance,
      isA<IPhonePointerInterceptor>(),
    );
  });

  for (final (size, text) in const [
    (Size(402, 874), 1.0),
    (Size(320, 568), 1.0),
    (Size(390, 844), 2.0),
  ]) {
    for (final language in ['en', 'sv', 'fr']) {
      final name = '${size.width.toInt()}-$text-$language';
      testWidgets('the next offer on the sheet, $name', (tester) async {
        await pumpSheet(
          tester,
          (_) => sheetRide(stage: ActiveRideStage.onTrip),
          size: size,
          text: text,
          top: size.width < 330 ? 20 : 62,
          bottom: size.width < 330 ? 0 : 34,
          language: language,
          offers: true,
        );
        await topFrames(tester, 28);
        final card = tester.getRect(byKey('on-trip-radar-offer-button'));
        // From edge to edge, down through the phone's bottom edge.
        expect(card.left, 0);
        expect(card.width, size.width);
        expect(card.bottom, size.height);
        // The approved parts: the price with the category, both stops, the
        // Exclusive mark, the ring with its seconds, the × and the bar.
        for (final key in [
          'on-trip-offer-price',
          'on-trip-offer-pickup',
          'on-trip-offer-dropoff',
          'on-trip-exclusive-mark',
          'on-trip-offer-after-drop-off',
          'exclusive-timer-ring',
          'exclusive-timer-text',
          'on-trip-radar-deny',
          'on-trip-radar-match-next',
        ]) {
          expect(byKey(key), findsOneWidget, reason: key);
        }
        expect(find.textContaining(RegExp(r'\d+ s$')), findsOneWidget);
        // Nothing the offer has not: no km on this offer.
        expect(
          find.descendant(
            of: byKey('on-trip-radar-offer-button'),
            matching: find.textContaining('km'),
          ),
          findsNothing,
        );
        // The shield stands above the sheet, free to tap.
        final shield = tester.getRect(
          byKey('active-ride-safety-above-offer').hitTestable(),
        );
        expect(card.top - shield.bottom, greaterThanOrEqualTo(8));
        await shoot(tester, 'next-offer/$name');
        expect(IPhoneSizes.smaller, isEmpty);
        expect(tester.takeException(), isNull);
        await endTop(tester);
      });
    }
  }

  // L (Q126 + Q128 kept): the left × and the red "End early" never overlap
  // and both can be tapped, at 320 wide and with large text.
  for (final (size, text) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(320, 640), 2.0),
  ]) {
    for (final language in ['en', 'sv', 'fr']) {
      testWidgets('the × and End early apart, ${size.width.toInt()}x'
          '${size.height.toInt()} text $text $language', (tester) async {
        await pumpSheet(
          tester,
          (_) => sheetRide(stage: ActiveRideStage.onTrip),
          size: size,
          text: text,
          top: 20,
          bottom: 0,
          language: language,
          offers: true,
        );
        await topFrames(tester, 28);
        final deny = byKey('on-trip-radar-deny').hitTestable();
        final cancel = byKey('active-ride-cancel-above-offer').hitTestable();
        expect(deny, findsOneWidget);
        expect(cancel, findsOneWidget);
        expect(
          tester.getRect(deny).overlaps(tester.getRect(cancel)),
          isFalse,
          reason: '${tester.getRect(deny)} ${tester.getRect(cancel)}',
        );
        // End early: its reasons open, the offer stays.
        await tester.tap(cancel);
        await topFrames(tester, 8);
        expect(byKey('trip-cancellation-reasons-sheet'), findsOneWidget);
        Navigator.of(
          tester.element(byKey('trip-cancellation-reasons-sheet')),
        ).pop();
        await topFrames(tester, 8);
        expect(byKey('on-trip-radar-offer-button'), findsOneWidget);
        // The ×: the offer goes.
        await tester.tap(byKey('on-trip-radar-deny').hitTestable());
        await topFrames(tester, 20);
        expect(byKey('on-trip-radar-offer-button'), findsNothing);
        expect(tester.takeException(), isNull);
        await endTop(tester);
      });
    }
  }
}
