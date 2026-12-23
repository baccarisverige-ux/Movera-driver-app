import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';
import '../large_text_walk/large_text_sweep.dart' show loadRealFonts;

// Owner 2026-12-23 (ANSWERS 19:28, 3A item 5): the driver's day driven by
// a test, the trip part: to the pickup, arrived, trip, Finish trip, Collect
// cash, Finish ride, the rating page. In sv, en and fr, 320, 390 and 430
// wide. Every step must draw without a layout error. Pictures of every step
// with `--dart-define=DAY_SHOTS=<dir>`, for a person to look at.

const _shots = String.fromEnvironment('DAY_SHOTS');
const _sizes = <Size>[Size(320, 568), Size(390, 844), Size(430, 932)];

Future<void> _shot(WidgetTester t, String name) async {
  if (_shots.isEmpty) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('day')),
  );
  await t.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_shots).createSync(recursive: true);
    File('$_shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _middle(WidgetTester t) async {
  t
      .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
      .last
      .controller!
      .animatePanelToSnapPoint();
  await t.pump();
  await t.pump(const Duration(milliseconds: 520));
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> _tapKey(WidgetTester t, String key) async {
  final target = find.byKey(ValueKey<String>(key));
  expect(target, findsOneWidget, reason: key);
  await t.ensureVisible(target);
  await t.tap(target);
  await _settle(t);
}

void main() {
  // The real fonts, so the pictures show words (the checks do not need them).
  setUpAll(() async {
    if (_shots.isNotEmpty) await loadRealFonts();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final language in const ['sv', 'en', 'fr']) {
    for (final size in _sizes) {
      final at = '${size.width.toInt()}x${size.height.toInt()}';
      testWidgets('the trip of the day, cash, $language $at', (t) async {
        DriverAppTexts.language = language;
        addTearDown(() => DriverAppTexts.language = 'en');
        final maps = GoogleMapsFlutterPlatform.instance;
        GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
        addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
        t.view.physicalSize = size * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('day'),
            child: LayoutViewport(
              child: ScreenUtilInit(
                designSize: const Size(375, 812),
                minTextAdapt: true,
                splitScreenMode: true,
                useInheritedMediaQuery: true,
                builder: (_, _) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: ThemeData(fontFamily: 'Roboto'),
                  locale: Locale(language),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  home: const AcceptRide(
                    fare: '200 kr',
                    cashToCollect: '250 kr',
                    paidByCash: true,
                    riderName: 'Karin',
                    category: 'Comfort',
                  ),
                ),
              ),
            ),
          ),
        );
        await _settle(t);
        final name = '${language}_$at';
        await _shot(t, '${name}_1_to_pickup');
        await _middle(t);
        await _shot(t, '${name}_2_to_pickup_sheet');
        await _tapKey(t, 'active-ride-arrived-button');
        await _middle(t);
        await _shot(t, '${name}_3_at_pickup');
        final start = find.byKey(
          const ValueKey<String>('active-ride-primary-action'),
        );
        await t.ensureVisible(start);
        await t.drag(start, const Offset(320, 0));
        await _settle(t);
        await _middle(t);
        await _shot(t, '${name}_4_on_trip');
        await _tapKey(t, 'active-ride-finish-trip');
        await _shot(t, '${name}_5_finish');
        await _tapKey(t, 'active-ride-collect-cash');
        await t.pump(const Duration(milliseconds: 400));
        expect(
          find.byKey(const ValueKey<String>('cash-collect-sheet')),
          findsOneWidget,
        );
        await _shot(t, '${name}_6_collect_cash');
        await _tapKey(t, 'cash-complete-ride');
        final confirm = find.byKey(
          const ValueKey<String>('finish-soon-finish'),
        );
        if (confirm.evaluate().isNotEmpty) {
          await t.tap(confirm);
        }
        for (
          var i = 0;
          i < 80 && find.byType(DriverRideCompleted).evaluate().isEmpty;
          i++
        ) {
          await t.pump(const Duration(milliseconds: 25));
        }
        expect(find.byType(DriverRideCompleted), findsOneWidget);
        await _settle(t);
        await _shot(t, '${name}_7_rating');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
      });
    }
  }
}
