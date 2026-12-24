// The Exclusive sheet beside its approved picture (owner 24 Dec): places
// and colours at 402 x 874, every badge at once, small phones, large text
// and the three languages. With TOP_SHOTS a folder gets the pictures.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/dispatch/exclusive_reasons.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import 'home_top_harness.dart';

RadarOfferView _offer({bool full = false}) => RadarOfferView(
  id: 'x1',
  category: 'Comfort',
  payment: 'Cash',
  rating: '4.9',
  fare: '171,35 kr',
  driverEarnings: '128,51 kr',
  pickupMinutes: 4,
  pickupKm: 1.2,
  tripMinutes: 16,
  tripKm: 7.8,
  pickup: full
      ? 'Långa Storgatans Norra Parkväg 118, 111 20 Stockholm'
      : 'Storgatan 16, 111 20 Stockholm',
  dropoff: 'Parkvägen 3, 169 70 Solna',
  priority: full,
  fareBoost: full ? '+40 kr' : null,
  stops: full ? 2 : 0,
);

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double text = 1,
  double bottom = 34,
  String language = 'en',
  bool full = false,
  bool claiming = false,
  String? lead,
  OfferCardDetails details = const OfferCardDetails(dropoffAreaOnly: true),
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
              child: ExclusiveRequestSheet(
                offer: _offer(full: full),
                clock: ExclusiveClock.still(12, share: .8),
                details: details,
                claiming: claiming,
                lead: lead,
                reservation: full,
                reservationTime: full ? '07:40' : null,
                onYourWay: full,
                onAccept: claiming ? null : () {},
                onSkip: claiming ? null : () {},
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

double _contrast(Color a, Color b) {
  final l = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (l[1] + .05) / (l[0] + .05);
}

void main() {
  testWidgets('places as in the approved picture', (tester) async {
    await _pump(tester);
    await _shot(tester, 'exclusive');
    // The picture has 3 pixels a point; its sheet starts at 1628.
    void at(String what, double drawn, double value) =>
        expect(value, closeTo(drawn / 3, 1.5), reason: what);
    final sheet = tester.getRect(_key('exclusive-offer-card-x1'));
    expect(sheet.width, 402);
    at('sheet', 1628, sheet.top);
    at('price', 1744, tester.getRect(_key('exclusive-fare')).top);
    at('price left', 49, tester.getRect(_key('exclusive-fare')).left);
    at('pickup', 1862 + 30, tester.getRect(_key('exclusive-pickup')).center.dy);
    at(
      'drop-off',
      1930 + 30,
      tester.getRect(_key('exclusive-dropoff')).center.dy,
    );
    at(
      'minutes right',
      1206 - 62,
      tester.getRect(_key('exclusive-pickup-trailing')).right,
    );
    at(
      'rating',
      2020 + 29,
      tester.getRect(_key('exclusive-offer-rating-x1')).center.dy,
    );
    at(
      'cash',
      2110 + 30,
      tester.getRect(_key('exclusive-offer-cash-x1')).center.dy,
    );
    at('label', 2220, tester.getRect(_key('exclusive-lead')).top);
    at('timer', 1206 - 62, tester.getRect(_key('exclusive-timer')).right);
    at('Accept', 2358, tester.getRect(_key('exclusive-accept-bar')).top);
    at('word', 2358 + 108, tester.getRect(find.text('Accept')).center.dy);
    at(
      'x',
      1206 - 50 - 32,
      tester.getRect(_key('direct-offer-dismiss')).center.dx,
    );
    at('x', 1676 + 32, tester.getRect(_key('direct-offer-dismiss')).center.dy);
    expect(find.text('4 min · 1.2 km'), findsOneWidget);
    expect(find.text('16 min · 7.8 km'), findsOneWidget);
  });

  testWidgets('Accepting…: locked, still, and the x is off', (tester) async {
    await _pump(tester, claiming: true);
    await _shot(tester, 'exclusive-accepting');
    expect(find.text(tr.offerAccepting), findsOneWidget);
    expect(find.text('Accept'), findsNothing);
    for (final key in [
      'exclusive-radar-touch-target',
      'direct-offer-dismiss',
    ]) {
      expect(tester.widget<GestureDetector>(_key(key)).onTap, isNull);
    }
    final bar = tester.widget<ColoredBox>(_key('exclusive-accept-bar'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.widget<ColoredBox>(_key('exclusive-accept-bar')).color,
      bar.color,
    );
  });

  testWidgets('the zone hides what it hides', (tester) async {
    await _pump(
      tester,
      details: const OfferCardDetails(
        pickupAddress: false,
        pickupDistance: false,
        tripMinutesKm: false,
        riderRating: false,
        badges: false,
      ),
    );
    expect(find.text('Storgatan 16'), findsNothing);
    expect(find.text('Pickup nearby'), findsOneWidget);
    expect(find.text('4 min'), findsOneWidget);
    expect(_key('exclusive-dropoff-trailing'), findsNothing);
    expect(_key('exclusive-offer-rating-x1'), findsNothing);
    expect(_key('exclusive-offer-cash-x1'), findsNothing);
  });

  test('contrast: words on white and pale, the big word on the blue', () {
    for (final color in [
      ExclusiveLook.ink,
      ExclusiveLook.text,
      ExclusiveLook.quiet,
      ExclusiveLook.dark,
    ]) {
      expect(_contrast(color, Colors.white), greaterThanOrEqualTo(4.5));
    }
    expect(
      _contrast(ExclusiveLook.dark, ExclusiveLook.pale),
      greaterThanOrEqualTo(4.5),
    );
    // Approved as drawn: under 4.5:1, so the word is big and bold.
    final accept = _contrast(Colors.white, ExclusiveLook.accept);
    debugPrint(
      'white on Accept: ${accept.toStringAsFixed(2)}:1, at its lightest '
      '${_contrast(Colors.white, ExclusiveLook.acceptLight).toStringAsFixed(2)}',
    );
    expect(accept, greaterThanOrEqualTo(2.95));
  });

  for (final language in ['en', 'fr', 'sv']) {
    for (final size in const [Size(320, 568), Size(402, 874)]) {
      for (final text in [1.0, 2.0]) {
        final name = '$language ${size.width.toInt()} at $text';
        testWidgets('every badge at once, $name', (tester) async {
          final semantics = tester.ensureSemantics();
          DriverAppTexts.language = language;
          await _pump(
            tester,
            size: size,
            text: text,
            bottom: size.width > 400 ? 34 : 0,
            language: language,
            full: true,
            details: const OfferCardDetails(),
            lead: ExclusiveReasons.text(ExclusiveReasons.assigned),
          );
          await _shot(
            tester,
            'full-$language-${size.width.toInt()}-${text.toInt()}',
          );
          expect(tester.takeException(), isNull);
          // Accept, the label and the seconds: in sight without a scroll.
          for (final key in [
            'exclusive-lead',
            'exclusive-timer',
            'exclusive-accept-bar',
            'direct-offer-dismiss',
          ]) {
            final rect = tester.getRect(_key(key));
            expect(rect.top, greaterThanOrEqualTo(0), reason: key);
            expect(rect.bottom, lessThanOrEqualTo(size.height), reason: key);
            expect(rect.right, lessThanOrEqualTo(size.width), reason: key);
          }
          // Never cut: the minutes, the seconds and Movera's label.
          for (final key in [
            'exclusive-pickup-trailing',
            'exclusive-dropoff-trailing',
            'exclusive-timer-text',
          ]) {
            expect(
              tester
                  .renderObject<RenderParagraph>(
                    find.descendant(
                      of: _key(key),
                      matching: find.byType(RichText),
                    ),
                  )
                  .didExceedMaxLines,
              isFalse,
              reason: key,
            );
          }
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: _key('exclusive-lead'),
              matching: find.byType(RichText),
            ),
          )) {
            expect(p.didExceedMaxLines, isFalse);
          }
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          // The last detail can be scrolled to, clear of the foot.
          final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
          scroll.position.jumpTo(scroll.position.maxScrollExtent);
          await tester.pump();
          expect(
            tester.getRect(_key('exclusive-offer-cash-x1')).bottom,
            lessThanOrEqualTo(
              math.min(
                tester.getRect(_key('exclusive-lead')).top,
                tester.getRect(_key('exclusive-timer')).top,
              ),
            ),
          );
          semantics.dispose();
        });
      }
    }
  }

  testWidgets('on Home: the island, the map and the sheet', (tester) async {
    await pumpTop(tester, bottom: 34);
    await tester.tap(_key('trip-radar-touch-target'));
    await topFrames(tester, 15);
    for (
      var i = 0;
      i < 80 && _key('home-exclusive-sheet').evaluate().isEmpty;
      i++
    ) {
      await topFrames(tester, 1);
    }
    expect(_key('home-exclusive-sheet'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    for (
      var i = 0;
      i < 60 && _key('island-exclusive').evaluate().isEmpty;
      i++
    ) {
      await topFrames(tester, 1);
    }
    await topFrames(tester, 9);
    await _shot(tester, 'home');
    final sheet = tester.getRect(_key('home-exclusive-sheet'));
    expect(sheet.bottom, 874);
    expect(sheet.top, greaterThan(500));
    await endTop(tester);
  });
}
