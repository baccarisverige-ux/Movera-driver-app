// A Radar trip's sheet on Home with every fact at once (owner 24 Dec), on
// small and usual phones, text 100 % and 200 %, in the three languages:
// Match and the × stay in sight, the minutes are never cut, and the last
// fact can be scrolled to.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import 'home_top_harness.dart';

const _offer = RadarOfferView(
  id: 'r1',
  category: 'Comfort',
  payment: 'Cash',
  rating: '4.9',
  fare: '1 171,35 kr',
  driverEarnings: '1 128,51 kr',
  pickupMinutes: 14,
  pickupKm: 11.2,
  tripMinutes: 116,
  tripKm: 107.8,
  pickup: 'Långa Storgatans Norra Parkväg 118, 111 20 Stockholm',
  dropoff: 'Parkvägen 3, 169 70 Solna',
  priority: true,
  fareBoost: '+40 kr',
  stops: 2,
  bags: 3,
  riderTrips: 128,
  reservationTime: '07:40',
  onYourWay: true,
);

Finder _key(String key) => find.byKey(ValueKey<String>(key));

void main() {
  for (final language in ['en', 'fr', 'sv']) {
    for (final size in const [Size(320, 568), Size(402, 874)]) {
      for (final text in [1.0, 2.0]) {
        testWidgets('$language ${size.width.toInt()} at $text', (tester) async {
          final semantics = tester.ensureSemantics();
          await topFonts(tester);
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = text;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          DriverAppTexts.language = language;
          addTearDown(() => DriverAppTexts.language = 'en');
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: size.height - 116),
                    child: RadarOfferCard(
                      offer: _offer,
                      details: const OfferCardDetails(netFare: true),
                      onMatch: () {},
                      onDismiss: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          for (final key in ['radar-match-r1', 'radar-offer-dismiss-r1']) {
            final rect = tester.getRect(_key(key));
            expect(rect.top, greaterThanOrEqualTo(0), reason: key);
            expect(rect.bottom, lessThanOrEqualTo(size.height), reason: key);
            expect(rect.right, lessThanOrEqualTo(size.width), reason: key);
          }
          for (final stop in ['pickup', 'dropoff']) {
            expect(
              tester
                  .renderObject<RenderParagraph>(
                    find.descendant(
                      of: _key('radar-offer-$stop-r1-trailing'),
                      matching: find.byType(RichText),
                    ),
                  )
                  .didExceedMaxLines,
              isFalse,
              reason: stop,
            );
          }
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          // Every fact of today's card is there.
          for (final part in [
            'priority',
            'reservation',
            'boost',
            'bags',
            'rating',
            'trips',
            'cash',
            'on-your-way',
          ]) {
            expect(_key('radar-offer-$part-r1'), findsOneWidget, reason: part);
          }
          expect(_key('radar-offer-net-fare'), findsOneWidget);
          final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await tester.pump();
          expect(
            tester.getRect(_key('radar-offer-on-your-way-r1')).bottom,
            lessThanOrEqualTo(tester.getRect(_key('radar-match-r1')).top),
          );
          semantics.dispose();
        });
      }
    }
  }
}
