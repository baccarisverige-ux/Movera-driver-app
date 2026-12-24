// The booked ride offer on Home beside its approved picture (owner 24 Dec,
// wbook3): places and colours at 402 x 874, every badge at once, small
// phones, large text and the three languages. With TOP_SHOTS a folder gets
// the pictures.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/demo_dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/reservation_request_sheet.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/booked_ride_badges.dart';
import 'package:movera/widgets/offer_sheet.dart';

import 'home_top_harness.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

ReservationRequestPreview _ride({
  bool full = false,
  String day = 'Today',
  String time = '10:35',
  String to = 'Solna centrum, Solna',
}) => ReservationRequestPreview(
  category: 'Comfort',
  fare: '126.75 kr',
  earnings: '95,06 kr',
  fareBoost: full ? '+40 kr' : null,
  paidByCash: full,
  pickupLabel: '',
  pickupAddress: full
      ? 'Långa Storgatans Norra Parkväg 118, 111 20 Stockholm'
      : 'Gamla vägen, Stockholm',
  dropoffAddress: to,
  pickupTime: time,
  pickupDay: day,
  tripMinutes: 19,
  tripKm: 9.4,
  pickup: const GeoPoint(59.3362, 18.0714),
  dropoff: const GeoPoint(59.3603, 18.0009),
  stops: [
    for (var i = 0; i < (full ? 2 : 1); i++)
      const ReservationStop(
        address: 'Odenplan, Stockholm',
        point: GeoPoint(59.3430, 18.0496),
      ),
  ],
);

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double text = 1,
  double bottom = 34,
  String language = 'en',
  ReservationRequestPreview? ride,
  bool claiming = false,
}) async {
  await topFonts(tester);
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
              child: ReservationRequestSheet(
                request: ride ?? _ride(),
                clock: () => DateTime(2026, 12, 24, 8, 35),
                claiming: claiming,
                onAccept: claiming ? null : () {},
                onDecline: claiming ? null : () {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 120)),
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

bool _cut(WidgetTester tester, String key) => tester
    .renderObjectList<RenderParagraph>(
      find.descendant(of: _key(key), matching: find.byType(RichText)),
    )
    .any((words) => words.didExceedMaxLines);

void main() {
  testWidgets('places as in the approved picture', (tester) async {
    await _pump(tester);
    await _shot(tester, 'booked');
    // The picture has 3 pixels a point; its sheet starts at 1778.
    void at(String what, double drawn, double value) =>
        expect(value, closeTo(drawn / 3, 2.5), reason: what);
    final sheet = tester.getRect(_key('reservation-popup'));
    expect(sheet.width, 402);
    at('sheet', 1778, sheet.top);
    at('price left', 49, tester.getRect(_key('reservation-fare')).left);
    at('price', 1894 + 61, tester.getRect(_key('reservation-fare')).center.dy);
    at(
      'pickup',
      2012 + 30,
      tester.getRect(_key('reservation-pickup')).center.dy,
    );
    at('stop', 2080 + 30, tester.getRect(_key('reservation-stops')).center.dy);
    at(
      'drop-off',
      2148 + 30,
      tester.getRect(_key('reservation-dropoff')).center.dy,
    );
    at(
      'time right',
      1206 - 62,
      tester.getRect(_key('reservation-pickup-trailing')).right,
    );
    final booked = tester.getRect(_key('reservation-booked'));
    final when = tester.getRect(_key('reservation-when'));
    at('booked', 2244, booked.top);
    at('booked left', 49, booked.left);
    at('booked foot', 2316, booked.bottom);
    at('when', 2244, when.top);
    expect(when.left - booked.right, closeTo(8, .1));
    at('Match', 2358, tester.getRect(_key('offer-action-bar')).top);
    at('word', 2358 + 108, tester.getRect(find.text('Match')).center.dy);
    at('x', 1206 - 82, tester.getRect(_key('reservation-hide')).center.dx);
    at('x', 1826 + 32, tester.getRect(_key('reservation-hide')).center.dy);
    expect(find.text('Booked ride · 10:35'), findsOneWidget);
    expect(find.text('In 2 h'), findsOneWidget);
    expect(find.text('19 min · 9.4 km'), findsOneWidget);
    // The picture (wbook7): 146 px from the right, 62 under the sheet's
    // top, clear of the x; and no count.
    final picture = tester.getRect(_key('reservation-picture'));
    at('picture right', 1206 - 146, picture.right);
    at('picture top', 1778 + 62, picture.top);
    at('picture foot', 1778 + 62 + 172, picture.bottom);
    expect(
      picture.right,
      // The drawn x is 64 px; its touch area may reach over the edge.
      lessThan(tester.getRect(_key('reservation-hide')).center.dx - 32 / 3),
    );
    expect(_key('reservation-picture-booked'), findsOneWidget);
    expect(find.textContaining(' of '), findsNothing);
  });

  testWidgets('an airport ride has the plane and the traveller; large text '
      'and a small phone keep the words, not the picture', (tester) async {
    final airport = _ride(to: 'Arlanda, Terminal 5');
    await _pump(tester, ride: airport);
    await _shot(tester, 'booked-airport');
    expect(_key('reservation-picture-airport'), findsOneWidget);
    expect(
      tester.getRect(_key('reservation-picture')).left,
      greaterThan(tester.getRect(_key('reservation-category')).right),
    );
    expect(tester.takeException(), isNull);
    for (final (size, text) in const [
      (Size(402, 874), 2.0),
      (Size(320, 568), 1.0),
    ]) {
      await _pump(tester, ride: airport, size: size, text: text);
      expect(_key('reservation-picture'), findsNothing);
      expect(_key('reservation-category'), findsOneWidget);
    }
  });

  testWidgets('spoken: when it is picked up, the trip, Match and the x', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(find.bySemanticsLabel('Pickup In 2 h'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('19 min trip · 9.4 km')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Match'), findsOneWidget);
    expect(find.bySemanticsLabel(tr.hideReservationRequest), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Matching…: locked, still, and the x is off', (tester) async {
    await _pump(tester, claiming: true);
    await _shot(tester, 'booked-matching');
    expect(find.text('Matching…'), findsOneWidget);
    expect(find.text('Match'), findsNothing);
    for (final key in ['reservation-radar-touch-target', 'reservation-hide']) {
      expect(tester.widget<GestureDetector>(_key(key)).onTap, isNull);
    }
    final bar = tester.widget<ColoredBox>(_key('offer-action-bar')).color;
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<ColoredBox>(_key('offer-action-bar')).color, bar);
  });

  testWidgets('later today, tomorrow, this week and a date', (tester) async {
    for (final (day, words) in [
      ('Today', 'Today 14:35'),
      ('Tomorrow', 'Tomorrow 14:35'),
      ('Sat 26 Dec', 'Saturday 14:35'),
      ('Thu 7 Jan', '07-01 14:35'),
    ]) {
      await _pump(
        tester,
        ride: _ride(day: day, time: '14:35'),
      );
      expect(
        find.descendant(
          of: _key('reservation-when'),
          matching: find.text(words),
        ),
        findsOneWidget,
      );
      expect(find.text('Booked ride · 14:35'), findsOneWidget);
    }
    await _pump(
      tester,
      ride: _ride(day: 'Tomorrow', time: '14:35'),
    );
    await _shot(tester, 'booked-tomorrow');
  });

  for (final language in ['en', 'fr', 'sv']) {
    for (final size in const [Size(320, 568), Size(402, 874)]) {
      for (final text in [1.0, 2.0, 3.12]) {
        final name = '$language ${size.width.toInt()} at $text';
        testWidgets('every badge at once, $name', (tester) async {
          final semantics = tester.ensureSemantics();
          await _pump(
            tester,
            size: size,
            text: text,
            bottom: size.width > 400 ? 34 : 0,
            language: language,
            ride: _ride(full: true, day: 'Tomorrow', time: '14:35'),
          );
          await _shot(
            tester,
            'booked-full-$language-${size.width.toInt()}-${(text * 100).round()}',
          );
          expect(tester.takeException(), isNull);
          // When it is, Match and the x: in sight without a scroll.
          for (final key in [
            'reservation-booked',
            'reservation-when',
            'offer-action-bar',
            'reservation-hide',
          ]) {
            final rect = tester.getRect(_key(key));
            expect(rect.top, greaterThanOrEqualTo(0), reason: key);
            expect(rect.left, greaterThanOrEqualTo(0), reason: key);
            expect(rect.bottom, lessThanOrEqualTo(size.height), reason: key);
            expect(rect.right, lessThanOrEqualTo(size.width), reason: key);
          }
          for (final key in [
            'reservation-booked',
            'reservation-when',
            'reservation-pickup-trailing',
            'reservation-dropoff-trailing',
          ]) {
            expect(_cut(tester, key), isFalse, reason: key);
          }
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          // The last detail can be scrolled to, clear of the foot.
          final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await tester.pump();
          expect(
            tester.getRect(_key('reservation-cash')).bottom,
            lessThanOrEqualTo(
              math.min(
                tester.getRect(_key('reservation-booked')).top,
                tester.getRect(_key('reservation-when')).top,
              ),
            ),
          );
          semantics.dispose();
        });
      }
    }
  }

  for (final (language, size) in const [
    ('en', Size(402, 874)),
    ('sv', Size(402, 874)),
    ('fr', Size(320, 568)),
  ]) {
    testWidgets('on Home, $language ${size.width.toInt()}: the island, the '
        'route and the sheet; Match asks, the x waits', (tester) async {
      final previous = DriverRuntimeConfig.current;
      DriverRuntimeConfig.current = DriverRuntimeConfig(
        simulatedArrival: previous.simulatedArrival,
        externalRouting: previous.externalRouting,
        skipAccountActivation: previous.skipAccountActivation,
        liveMapTicker: previous.liveMapTicker,
        islandHint: previous.islandHint,
        radarSound: previous.radarSound,
      );
      addTearDown(() => DriverRuntimeConfig.current = previous);
      ScheduledRideStore.reset();
      final dispatch = DemoDispatchRepository(
        claimDelay: const Duration(milliseconds: 600),
        newOfferDelay: const Duration(days: 1),
        externalClaimDelay: const Duration(days: 1),
        reservationRadarDelay: const Duration(days: 1),
        assignedRides: const [],
      );
      final session = DriverSessionController(initialOnline: true);
      await pumpTop(
        tester,
        size: size,
        top: size.width > 400 ? 62 : 20,
        bottom: size.width > 400 ? 34 : 0,
        language: language,
        home: DriverHome(
          sessionController: session,
          initialOnline: true,
          dispatchRepository: dispatch,
        ),
      );
      for (
        var i = 0;
        i < 80 && _key('home-reservation-sheet').evaluate().isEmpty;
        i++
      ) {
        await topFrames(tester, 1);
      }
      expect(_key('home-reservation-sheet'), findsOneWidget);
      await topFrames(tester, 14);
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await topFrames(tester, 1);
      }
      await _shot(tester, 'booked-home-$language-${size.width.toInt()}');
      final sheet = tester.getRect(_key('home-reservation-sheet'));
      expect(sheet.bottom, size.height);
      expect(sheet.width, size.width);
      expect(find.text(tr.offerMatch), findsOneWidget);
      // Nothing of Home looks out behind the lower sheet.
      expect(_key('home-reason-layer'), findsNothing);
      await tester.tap(_key('home-radar-reserve'));
      await topFrames(tester, 3);
      expect(find.text(tr.offerMatching), findsWidgets);
      expect(
        tester.widget<GestureDetector>(_key('reservation-hide')).onTap,
        isNull,
      );
      await _shot(tester, 'booked-home-matching-$language');
      await topFrames(tester, 15);
      expect(_key('home-reservation-sheet'), findsNothing);
      expect(tester.takeException(), isNull);
      await endTop(tester);
      session.dispose();
      dispatch.dispose();
      ScheduledRideStore.reset();
    });
  }

  test('contrast: white on the two badges', () {
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + .05) / (l[0] + .05);
    }

    expect(contrast(Colors.white, OfferLook.text), greaterThanOrEqualTo(4.5));
    // Approved as drawn (#E5342B): a little under 4.5:1, so its words are
    // bold.
    expect(
      contrast(Colors.white, BookedRideBadges.red),
      greaterThanOrEqualTo(4.2),
    );
  });
}
