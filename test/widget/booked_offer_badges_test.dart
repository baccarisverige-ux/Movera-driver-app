// A real booked ride on the Exclusive and Radar sheets (owner 24 Dec): the
// approved badges of wbook3, "Booked ride · 10:35" on dark grey and the true
// time left ("In 28 min") on red. From the server's own offer.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/scheduled/reservation_when.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/zones/zone_clock.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import 'home_top_harness.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Map<String, dynamic> _wire({bool booked = true}) => {
  'offerId': 'o1',
  'tripId': 'trp_1',
  'kind': 'exclusive',
  'status': 'open',
  'version': 1,
  'fare': {'amountMinor': 12675, 'currency': 'SEK'},
  'driverEarnings': {'amountMinor': 9506, 'currency': 'SEK'},
  'source': 'system',
  'pickup': {'address': 'Gamla vägen, Stockholm', 'lat': 59.33, 'lng': 18.07},
  'dropoff': {'address': 'Solna centrum, Solna', 'lat': 59.36, 'lng': 18.0},
  'categoryId': 'comfort',
  'paymentMethod': 'cash',
  'pickupEtaSeconds': 240,
  'pickupMeters': 1200,
  'tripSeconds': 1140,
  'tripMeters': 9400,
  'riderRating': 4.9,
  if (booked) 'reservation': true,
  if (booked) 'scheduledAt': '2026-12-24T09:35:00Z',
};

RadarOfferView _view(Map<String, dynamic> wire) {
  final offer = OfferWire.parse(wire);
  return RadarOfferView(
    id: offer.id,
    category: offer.category,
    payment: offer.payment,
    rating: offer.rating,
    fare: offer.fareLabel,
    driverEarnings: offer.driverEarnings?.formatted,
    pickupMinutes: offer.pickupMinutes,
    pickupKm: offer.pickupKm,
    tripMinutes: offer.tripMinutes,
    tripKm: offer.tripKm,
    pickup: offer.pickup,
    dropoff: offer.dropoff,
    reservationTime: offer.badgeTime,
    bookedAt: offer.bookedAt,
  );
}

Widget _sheet(String kind, {bool booked = true}) {
  final offer = _view(_wire(booked: booked));
  return switch (kind) {
    'exclusive' => ExclusiveRequestSheet(
      offer: offer,
      clock: OfferClock.still(12, share: .8),
      reservation: offer.reservationTime != null,
      reservationTime: offer.reservationTime,
      onAccept: () {},
      onSkip: () {},
    ),
    _ => RadarOfferCard(
      offer: offer,
      listed: kind == 'list',
      onMatch: () {},
      onDismiss: () {},
    ),
  };
}

Future<void> _pump(
  WidgetTester tester,
  Widget sheet, {
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'en',
}) async {
  await topFonts(tester);
  final bottom = size.width > 400 ? 34.0 : 0.0;
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = size * 3
    ..padding = FakeViewPadding(bottom: bottom * 3)
    ..viewPadding = FakeViewPadding(bottom: bottom * 3);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  DriverAppTexts.language = language;
  addTearDown(() => DriverAppTexts.language = 'en');
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFCDEBCB),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: size.height - 72),
              child: sheet,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pump();
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (topShots.isEmpty) return;
  final shot = tester.renderObject<RenderRepaintBoundary>(_key('shot'));
  await tester.runAsync(() async {
    final image = await shot.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Color? _fill(WidgetTester tester, Finder badge) =>
    (tester
                .widget<Container>(
                  find.descendant(of: badge, matching: find.byType(Container)),
                )
                .decoration!
            as BoxDecoration)
        .color;

void main() {
  late DateTime now;
  late DateTime Function() realNow;
  setUp(() {
    // 10:07 in Stockholm, 28 minutes before the pickup at 10:35.
    now = DateTime.utc(2026, 12, 24, 9, 7);
    realNow = ScheduledClock.realNow;
    ScheduledClock.realNow = () => now;
    ScheduledClock.instance = ScheduledClock();
    debugZoneTimeZone = 'Europe/Stockholm';
    DriverOfferRules.current = const DriverOfferRules();
  });
  tearDown(() {
    ScheduledClock.realNow = realNow;
    ScheduledClock.instance = ScheduledClock.fastDay();
    debugZoneTimeZone = null;
  });

  test("the offer keeps the server's whole pickup time", () {
    expect(
      OfferWire.parse(_wire()).bookedAt,
      DateTime.utc(2026, 12, 24, 9, 35),
    );
    expect(OfferWire.parse(_wire(booked: false)).bookedAt, isNull);
  });

  test('when it is: the true time on the zone clock; nothing once past', () {
    String? at(DateTime pickup) => ReservationWhen.ofOffer(pickup);
    expect(at(DateTime.utc(2026, 12, 24, 9, 35)), 'In 28 min');
    expect(at(DateTime.utc(2026, 12, 24, 11, 7)), 'In 2 h');
    expect(at(DateTime.utc(2026, 12, 24, 14)), 'Today 15:00');
    // 23:30 UTC is after midnight in Stockholm: tomorrow there.
    expect(at(DateTime.utc(2026, 12, 24, 23, 30)), 'Tomorrow 00:30');
    expect(at(DateTime.utc(2026, 12, 24, 9, 7)), isNull);
    expect(ReservationWhen.ofOffer(null), isNull);
  });

  for (final kind in ['exclusive', 'radar', 'list']) {
    final prefix = kind == 'exclusive' ? 'exclusive' : 'radar';
    final booked = _key('$prefix-offer-reservation-o1');
    final when = _key('$prefix-offer-when-o1');

    testWidgets('$kind: both badges in the approved colours, and the time '
        'left follows the clock', (tester) async {
      await _pump(tester, _sheet(kind));
      await _shot(tester, 'badges-$kind');
      expect(
        find.descendant(of: booked, matching: find.text('Booked ride · 10:35')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: when, matching: find.text('In 28 min')),
        findsOneWidget,
      );
      expect(_fill(tester, booked), const Color(0xFF55585F));
      expect(_fill(tester, when), const Color(0xFFE5342B));
      expect(tester.getRect(when).top, tester.getRect(booked).top);

      now = now.add(const Duration(minutes: 3));
      await tester.pump(const Duration(seconds: 15));
      expect(find.text('In 25 min'), findsOneWidget);
      // Its time has come: the ride is still booked, nothing false is said.
      now = DateTime.utc(2026, 12, 24, 9, 36);
      await tester.pump(const Duration(seconds: 15));
      expect(when, findsNothing);
      expect(booked, findsOneWidget);
    });

    testWidgets('$kind: a ride that is not booked has neither', (tester) async {
      await _pump(tester, _sheet(kind, booked: false));
      expect(booked, findsNothing);
      expect(when, findsNothing);
    });

    for (final language in ['en', 'sv', 'fr']) {
      for (final (size, text) in const [
        (Size(320, 568), 1.0),
        (Size(320, 568), 2.0),
        (Size(402, 874), 3.12),
      ]) {
        testWidgets('$kind: whole and reachable, $language '
            '${size.width.toInt()} at $text', (tester) async {
          Widget sheet = _sheet(kind);
          if (kind == 'list') sheet = SingleChildScrollView(child: sheet);
          await _pump(
            tester,
            sheet,
            size: size,
            text: text,
            language: language,
          );
          await tester.ensureVisible(when);
          await tester.pump();
          await _shot(
            tester,
            'badges-$kind-$language-${size.width.toInt()}-${(text * 100).round()}',
          );
          for (final badge in [booked, when]) {
            final rect = tester.getRect(badge);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(size.width));
            for (final words in tester.renderObjectList<RenderParagraph>(
              find.descendant(of: badge, matching: find.byType(RichText)),
            )) {
              expect(words.didExceedMaxLines, isFalse);
            }
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
