import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/main.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dark_mode/contrast_harness.dart';
import '../dark_mode/painted_map_platform.dart';
import '../design/design_pages_harness.dart';
import 'sound_voice_mockups.dart';

/// SOUND-VOICE step 0, mockup 5: the orange low battery banner above the
/// REAL Home (MoveraApp, the map painted by the dark mode G3 stand-in: no
/// Google tiles in a test), the page starting below it. Light and dark:
/// the banner is the batteryBanner token, the same orange in both modes;
/// black words read 4.5:1, white words do not; owner 30 Dec chose white
/// (batteryBannerInk), his exception to 4.5:1. With SOUND_SHOTS set
/// to a folder it writes light | dark in one picture (never in CI).
void main() {
  final shots = Platform.environment['SOUND_SHOTS'];
  const phone = Size(393, 852);
  const edges = EdgeInsets.only(top: 59, bottom: 34);

  setUpAll(() async {
    await loadDesignFonts();
    final roboto = FontLoader('Roboto');
    for (final w in ['400', '500', '600']) {
      roboto.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await roboto.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    DriverAppearance.resetForTest();
    DriverAppTexts.language = 'en';
  });

  /// Real Home in [mode] with the strip on top; returns the boundary key.
  Future<GlobalKey> pumpHomeWithStrip(
    WidgetTester t,
    ThemeMode mode,
    int percent, {
    bool whiteWords = false,
    bool critical = false,
  }) async {
    IslandMessages.reset();
    ScheduledRideStore.reset();
    DriverStartPosition.clearMemory();
    await (await SharedPreferences.getInstance()).setString(
      DriverStartPosition.key,
      '{"lat":59.3326,"lng":18.0649}',
    );
    final before = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = PaintedMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = before);
    DriverAppearance.enabledForTest = true;
    DriverAppearance.themeMode.value = mode;
    t.view.physicalSize = phone;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final theme = mode == ThemeMode.dark
        ? moveraDarkTheme()
        : moveraLightTheme();
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MediaQuery(
          data: const MediaQueryData(
            size: phone,
            padding: edges,
            viewPadding: edges,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            // The pages start below the banner (owner's picture).
            child: Column(
              children: [
                Theme(
                  data: theme,
                  child: LowBatteryStrip(
                    percent: percent,
                    whiteWords: whiteWords,
                    critical: critical,
                  ),
                ),
                Expanded(
                  child: Builder(
                    builder: (context) => MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: const MoveraApp(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    return key;
  }

  Future<ui.Image> grab(WidgetTester t, GlobalKey key) async {
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    return (await t.runAsync(() => render.toImage(pixelRatio: 2)))!;
  }

  /// light | dark in one picture, as the other mockups.
  Future<void> sideBySide(
    WidgetTester t,
    String name,
    ui.Image left,
    ui.Image right,
  ) async {
    const gap = 48.0;
    final w = left.width + right.width + gap * 3;
    final h = left.height + gap * 2;
    await t.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawRect(
          Rect.fromLTWH(0, 0, w, h),
          Paint()..color = Colors.grey.shade500,
        )
        ..drawImage(left, const Offset(gap, gap), Paint())
        ..drawImage(right, Offset(gap * 2 + left.width, gap), Paint());
      final image = await recorder.endRecording().toImage(w.toInt(), h.toInt());
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  for (final lang in const ['fr', 'sv', 'en']) {
    for (final white in const [false, true]) {
      final words = white ? 'white' : 'black';
      testWidgets('5 the orange battery banner over Home, $words words, '
          'light and dark ($lang)', (t) async {
        DriverAppTexts.language = lang;
        final pictures = <ui.Image>[];
        for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
          final key = await pumpHomeWithStrip(t, mode, 25, whiteWords: white);
          final strip = find.byKey(const ValueKey('battery-strip'));
          expect(strip, findsOneWidget);
          // Full width, from the top edge; the page starts below it.
          final box = t.getRect(strip);
          expect(box.left, 0);
          expect(box.top, 0);
          expect(box.width, phone.width);
          expect(
            t.getTopLeft(find.byType(MoveraApp)).dy,
            closeTo(box.bottom, .01),
          );
          final k =
              (mode == ThemeMode.dark ? moveraDarkTheme() : moveraLightTheme())
                  .extension<MoveraTokens>()!;
          expect(t.widget<Material>(strip).color, k.batteryBanner);
          // Owner 30 Dec: the same orange #FE6E00 at night.
          expect(k.batteryBanner, const Color(0xFFFE6E00));
          final text = tr.soundBatteryBanner(25);
          expect(find.text(text), findsOneWidget);
          final issues = await contrastIssuesOnScreen(t, key, mode: mode);
          final onStrip = [
            for (final i in issues)
              if (i.text == text) i,
          ];
          if (white) {
            // White on the orange: under 4.5:1; owner 30 Dec chose white.
            expect(k.batteryBannerInk, const Color(0xFFFFFFFF));
            expect(onStrip, hasLength(1));
            expect(onStrip.single.ratio, lessThan(4.5));
          } else {
            expect(onStrip, isEmpty, reason: onStrip.join('\n'));
          }
          if (shots != null) pictures.add(await grab(t, key));
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 1));
        }
        if (shots != null) {
          await sideBySide(
            t,
            '5-battery-$words-$lang',
            pictures[0],
            pictures[1],
          );
        }
      });
    }
  }

  // Owner addition 30 Dec (Rules decisions line 32): a THIRD warning at
  // 5 % and below, RED (batteryBannerCritical, his picture's red), the
  // same in both modes, same layout, white words (5.2:1 there).
  for (final lang in const ['fr', 'sv', 'en']) {
    testWidgets('5 the red battery banner at 5 % over Home, light and dark '
        '($lang)', (t) async {
      DriverAppTexts.language = lang;
      final pictures = <ui.Image>[];
      for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
        final key = await pumpHomeWithStrip(t, mode, 5, critical: true);
        final strip = find.byKey(const ValueKey('battery-strip'));
        final box = t.getRect(strip);
        expect(box.left, 0);
        expect(box.top, 0);
        expect(box.width, phone.width);
        expect(
          t.getTopLeft(find.byType(MoveraApp)).dy,
          closeTo(box.bottom, .01),
        );
        final k =
            (mode == ThemeMode.dark ? moveraDarkTheme() : moveraLightTheme())
                .extension<MoveraTokens>()!;
        expect(t.widget<Material>(strip).color, k.batteryBannerCritical);
        expect(k.batteryBannerCritical, const Color(0xFFD22A0A));
        final text = tr.soundBatteryBanner(5);
        expect(find.text(text), findsOneWidget);
        expect(t.widget<Text>(find.text(text)).style!.color, Colors.white);
        // White on this red reads at least 4.5:1: no contrast issue.
        final issues = await contrastIssuesOnScreen(t, key, mode: mode);
        expect([
          for (final i in issues)
            if (i.text == text) i,
        ], isEmpty);
        if (shots != null) pictures.add(await grab(t, key));
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      }
      if (shots != null) {
        await sideBySide(t, '5-battery-red-$lang', pictures[0], pictures[1]);
      }
    });
  }

  test('the 15 % words', () {
    for (final lang in const ['fr', 'sv', 'en']) {
      DriverAppTexts.language = lang;
      expect(tr.soundBatteryBanner(15), contains('15'));
    }
  });
}
