// Plan job 18, driver web page (owner 2026-12-23, "way D"): Google's own logo
// and legal text stand over our sheet and move with it. Google's page
// (Maps JavaScript policies): clear, legible, unmodified, inside the map,
// never covered; free around the logo 10 left, right and above, 5 below.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/navigation/sheet_map_rule.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/driver_map_web_bridge_stub.dart' as page;
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../plan/_logo_map.dart';

String? _missing(List<String> run, String why) {
  try {
    final done = Process.runSync(run.first, run.skip(1).toList());
    return done.exitCode == 0 ? null : why;
  } on ProcessException {
    return why;
  }
}

Rect _box(Object? json) {
  final map = json as Map<String, dynamic>;
  double at(String side) => (map[side] as num).toDouble();
  return Rect.fromLTRB(at('left'), at('top'), at('right'), at('bottom'));
}

class _Gps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3254, 18.0597),
    headingDegrees: 0,
    speedMetersPerSecond: 0,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

/// Google's text on a phone: 217 wide on 320, 260 on 390 (read from the
/// real map, 2026-12-23), 14 high; its logo is 66 x 26.
double _textWide(double screen) => screen < 360 ? 217 : 283;

void main() {
  group('the page', () {
    test('places them inside the free map, and leaves them alone when '
        'switched off, with no sheet, or on a page that fails', () async {
      final run = await Process.run('node', [
        'test/web/driver_map_legal_harness.js',
        'web/driver_map_camera.js',
      ]);
      expect(run.exitCode, 0, reason: '${run.stderr}');
      final out = jsonDecode(run.stdout as String) as Map<String, dynamic>;
      // [across, up] from where Google puts them.
      Map<String, List<int>> at(int x, int up, int left, int textUp) => {
        'logo': [x, up],
        'text': [left, textUp],
      };
      expect(out['plain'], at(5, 300, 0, 300));
      expect(out['buttonsLow'], at(69, 131, 0, 198));
      expect(out['buttonsHigh'], at(69, 300, 0, 336));
      expect(out['aside'], at(5, 300, 80, 336));
      expect(out['longText'], at(5, 300, 30, 336), reason: '10 from the left');
      // 800 high, 40 covered above: the text's top is 10 under that.
      expect(out['top'], at(5, 700, 0, 736));
      expect(out['noText'], isNotNull, reason: 'the logo still goes');
      for (final key in ['noSheet', 'off', 'brokenPage']) {
        expect(out[key], isNull, reason: key);
      }
    }, skip: _missing(['node', '--version'], 'node is not installed') ?? false);

    test(
      'in a real browser: only the place changes, always inside the map with '
      'the free space, and an unknown page is left alone',
      () async {
        final run = await Process.run('node', [
          'test/web/driver_map_legal_browser.js',
          'web/driver_map_camera.js',
          'web/index.html',
        ]);
        expect(run.exitCode, 0, reason: '${run.stderr}');
        final all = jsonDecode(run.stdout as String) as Map<String, dynamic>;
        expect(all, isNotEmpty, reason: 'a browser ran');
        for (final MapEntry(key: name, value: value) in all.entries) {
          final seen = value as Map<String, dynamic>;
          expect(seen['errors'], isNull);
          const map = Rect.fromLTRB(0, 40, 390, 800);
          for (final kind in ['sheet', 'buttons']) {
            for (final step in seen[kind] as List<dynamic>) {
              final at = step as Map<String, dynamic>;
              final logo = _box(at['logo']), text = _box(at['text']);
              final why = '$name, $kind, ${at['up']}: $logo $text';
              final free = Rect.fromLTRB(
                logo.left - 10,
                logo.top - 10,
                logo.right + 10,
                logo.bottom + 5,
              );
              expect(map.expandToInclude(free), map, reason: why);
              expect(map.expandToInclude(text), map, reason: why);
              expect(free.overlaps(text), isFalse, reason: why);
              final edge = 800 - (at['up'] as num).toDouble();
              if (edge > 40 + 60) expect(logo.bottom, edge, reason: why);
              expect(_box(at['tiles']).height, 800, reason: 'the map stays');
            }
          }
          expect(
            seen['untouched'],
            isTrue,
            reason: '$name: size, colour, link',
          );
          expect(seen['termsHit'], 'terms', reason: '$name: it can be tapped');
          final lower = seen['lower'] as Map<String, dynamic>;
          expect(_box(lower['logo']).top, greaterThanOrEqualTo(50));
          expect(seen['noSheet'], seen['before'], reason: name);
          expect(seen['off'], seen['before'], reason: '$name: switched off');
          expect(seen['changed'], seen['changedBefore'], reason: name);
        }
      },
      skip:
          _missing([
            'node',
            '-e',
            "require('playwright')",
          ], 'Playwright is not installed') ??
          false,
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });

  for (final size in const [Size(320, 640), Size(390, 844)]) {
    for (final ride in const [false, true]) {
      testWidgets('${ride ? 'the ride' : 'Home'}, ${size.width.round()} wide: '
          'they go with the sheet, free of it and of our buttons', (t) async {
        SharedPreferences.setMockInitialValues({});
        SheetMapRule.onWebPage = true;
        addTearDown(() => SheetMapRule.onWebPage = false);
        useLogoMap();
        ({WebMapLegal legal, double up, double top})? told;
        page.onLegal = (_, legal, up, top) =>
            told = (legal: legal, up: up, top: top);
        addTearDown(() => page.onLegal = null);
        phone(t, size);
        await t.pumpWidget(
          LayoutViewport(
            child: ScreenUtilInit(
              designSize: const Size(375, 812),
              useInheritedMediaQuery: true,
              builder: (_, _) => MaterialApp(
                home: ride
                    ? AcceptRide(
                        locationRepository: _Gps(),
                        activeRideRepository: MemoryActiveRideRepository(),
                      )
                    : DriverHome(
                        sessionController: DriverSessionController(),
                        locationRepository: _Gps(),
                        activeRideRepository: MemoryActiveRideRepository(),
                      ),
              ),
            ),
          ),
        );
        for (var i = 0; i < 30; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        double sheetTop() {
          final panel = t.widget<SlidingUpPanel>(
            find.byType(SlidingUpPanel).first,
          );
          return size.height -
              panel.minHeight -
              panel.controller!.panelPosition *
                  (panel.maxHeight - panel.minHeight);
        }

        final gaps = <double>{};
        var steps = 0;
        void read() {
          final (:legal, :up, :top) = told!;
          final map = t.getRect(find.byType(CustomGoogleMap).last);
          final foot = map.bottom;
          final tall = math.max(26.0, legal.textAbove + 14);
          final free = map.height - top - 10 - tall;
          // The last piece of map is lower than the two of them: they stay
          // under the status bar and the sheet goes over them.
          if (gaps.isNotEmpty && sheetTop() < 47 + 10 + tall + gaps.first + 1) {
            return;
          }
          expect(up, lessThanOrEqualTo(free), reason: 'inside the map');
          final logo = Rect.fromLTWH(legal.logoLeft, foot - up - 26, 66, 26);
          final right = size.width - legal.textRight;
          final textFoot =
              foot - math.max(up + legal.textAbove, legal.textFloor);
          final text = Rect.fromLTRB(
            math.max(10, right - _textWide(size.width)),
            textFoot - 14,
            right,
            textFoot,
          );
          final why = 'sheet ${sheetTop()} logo $logo text $text';
          expect(logo.bottom + 5, lessThanOrEqualTo(sheetTop()), reason: why);
          expect(text.bottom, lessThanOrEqualTo(sheetTop()), reason: why);
          expect(logo.inflate(9.9).overlaps(text), isFalse, reason: why);
          gaps.add((sheetTop() - logo.bottom).roundToDouble());
          for (final key in const [
            'home-safety-button',
            'trip-radar-touch-target',
            'active-ride-recenter-button',
            'active-ride-navigation-button',
            'active-ride-safety-button',
            'active-ride-safety-above-sheet',
          ]) {
            final button = find.byKey(ValueKey<String>(key));
            if (button.evaluate().isEmpty) continue;
            final box = t.getRect(button);
            if (key.startsWith('trip')) {
              // Round, and over the sheet: measured to its rim.
              double off(Rect r) =>
                  (box.center -
                          Offset(
                            box.center.dx.clamp(r.left, r.right),
                            box.center.dy.clamp(r.top, r.bottom),
                          ))
                      .distance -
                  box.width / 2;
              expect(off(logo), greaterThanOrEqualTo(9.5), reason: why);
              expect(off(text), greaterThanOrEqualTo(0), reason: why);
              continue;
            }
            if (box.top >= sheetTop()) continue; // under the sheet
            expect(box.overlaps(logo), isFalse, reason: '$key $box $why');
            expect(box.overlaps(text), isFalse, reason: '$key $box $why');
          }
          steps++;
        }

        read();
        for (final by in const [-500.0, 520.0]) {
          final finger = await t.startGesture(
            Offset(size.width / 2, sheetTop() + 24),
          );
          for (var i = 1; i <= 25; i++) {
            await finger.moveBy(
              Offset(0, by / 25),
              timeStamp: const Duration(milliseconds: 16) * i,
            );
            await t.pump(const Duration(milliseconds: 16));
            read();
          }
          await finger.up(timeStamp: const Duration(milliseconds: 420));
          for (var i = 0; i < 60; i++) {
            await t.pump(const Duration(milliseconds: 16));
            read();
          }
        }
        expect(steps, greaterThan(40));
        expect(
          gaps.reduce(math.max) - gaps.reduce(math.min),
          lessThanOrEqualTo(1),
          reason: 'one part with the sheet: $gaps',
        );
        await t.pumpWidget(const SizedBox());
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      });
    }
  }

  // Small find 2026-12-23 (live picture of #822): with the next-trip offer
  // open during a ride, the card must not cover Google's logo or its text.
  for (final size in const [Size(320, 640), Size(390, 844)]) {
    testWidgets('the ride, ${size.width.round()} wide, an offer card open: '
        'the logo and its text stand above the card', (t) async {
      SharedPreferences.setMockInitialValues({});
      SheetMapRule.onWebPage = true;
      addTearDown(() => SheetMapRule.onWebPage = false);
      useLogoMap();
      ({WebMapLegal legal, double up, double top})? told;
      page.onLegal = (_, legal, up, top) =>
          told = (legal: legal, up: up, top: top);
      addTearDown(() => page.onLegal = null);
      phone(t, size);
      await t.pumpWidget(
        LayoutViewport(
          child: ScreenUtilInit(
            designSize: const Size(375, 812),
            useInheritedMediaQuery: true,
            builder: (_, _) => MaterialApp(
              home: AcceptRide(
                tripId: 't1',
                riderName: 'Alva',
                initialStage: ActiveRideStage.onTrip,
                locationRepository: _Gps(),
                activeRideRepository: MemoryActiveRideRepository(),
              ),
            ),
          ),
        ),
      );
      final layer = find.byKey(const ValueKey<String>('on-trip-radar-layer'));
      for (var i = 0; i < 80 && layer.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(layer, findsOneWidget, reason: 'the demo offer came');
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final (:legal, :up, top: _) = told!;
      final foot = t.getRect(find.byType(CustomGoogleMap).last).bottom;
      final logo = Rect.fromLTWH(legal.logoLeft, foot - up - 26, 66, 26);
      final right = size.width - legal.textRight;
      final textFoot = foot - math.max(up + legal.textAbove, legal.textFloor);
      final text = Rect.fromLTRB(
        math.max(10, right - _textWide(size.width)),
        textFoot - 14,
        right,
        textFoot,
      );
      // The card: from under the shield above it to the layer's foot.
      final shield = t.getRect(
        find.byKey(const ValueKey<String>('active-ride-safety-above-offer')),
      );
      final box = t.getRect(layer);
      final card = Rect.fromLTRB(
        box.left,
        shield.bottom + 12,
        box.right,
        box.bottom,
      );
      expect(logo.overlaps(card), isFalse, reason: 'logo $logo card $card');
      expect(text.overlaps(card), isFalse, reason: 'text $text card $card');
      await t.pumpWidget(const SizedBox());
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    });
  }
}
