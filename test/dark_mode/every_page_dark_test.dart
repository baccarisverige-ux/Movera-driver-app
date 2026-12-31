// Dark mode S9: every page of the walk lists (the demo build's pages and
// the live-only pages, test/large_text_walk) pumped once in dark. A page
// left light in dark shows up here even when no group test covers it.
// DARK_SHOTS=(a folder) writes the pictures; every page prints its share.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../large_text_walk/large_text_live_pages.dart';
import '../large_text_walk/large_text_pages.dart';
import '../large_text_walk/large_text_sweep.dart';
import 'contrast_harness.dart';
import 'g7_pages.dart';

/// How much of a dark page may stay light (default 2 %), with why.
const Map<String, double> _lightAllowed = {
  // The kit switches keep their white knob in both modes (as on every kit
  // page since G1): six switches.
  'Preferences': .025,
  // G1: the menu's support card stays light (#F8F8FB, its robot picture
  // sits on a light disc).
  'SideMenu': .09,
  // G6 (builder 2): the sign-in picture is a light drawing.
  'SignIn': .15,
  // G4 (builder 2): the selected period chip is light with dark words.
  'EarningStats': .035,
  // Support (builder 2): the chat card stays light, as the menu's support
  // card (its robot picture sits on a light disc).
  'LiveSupport': .095,
  // The main button turns light with dark words in dark (owner 30 Dec,
  // point 2): "Draft local ticket", "Check details".
  'SupportInbox': .04,
  'AddNewAccount': .055,
  // SOUND-VOICE (mockup 1 approved 30 Dec): every row built: six kit
  // switches with their white knob, the slider knob and the white titles,
  // 2.8 % (the Preferences page has the same six knobs).
  'SoundAndVoice': .03,
};

void main() {
  final shots = Platform.environment['DARK_SHOTS'];
  setUpAll(() async {
    await loadRealFonts();
    await poppinsFromInter();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    DriverAppTexts.language = 'en';
    ScheduledRideStore.reset();
  });

  final pages = {...demoPages, ...livePages};
  test('the walk lists every page it pumps', () {
    expect(pages.length, greaterThanOrEqualTo(30));
  });
  for (final entry in pages.entries) {
    testWidgets('${entry.key} in dark keeps no light ground', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: moveraLightTheme(),
            darkTheme: moveraDarkTheme(),
            themeMode: ThemeMode.dark,
            locale: const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: ScreenUtilInit(
              designSize: const Size(390, 844),
              builder: (_, _) => entry.value(),
            ),
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      if (shots != null) {
        final render =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final image = await render.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$shots/walk-${entry.key}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      // TestFlight 123: nothing inside the page forces light (a local
      // Theme, a second app or navigator without the app's theme).
      expect(find.byType(MaterialApp), findsOneWidget);
      for (final local in t.widgetList<Theme>(find.byType(Theme))) {
        expect(
          local.data.brightness,
          Brightness.dark,
          reason: '${entry.key}: a Theme inside the page is light',
        );
      }
      for (final element in find.byType(Material).evaluate()) {
        expect(
          Theme.of(element).brightness,
          Brightness.dark,
          reason: '${entry.key}: a Material reads a light theme',
        );
      }
      final share = await lightShareOnScreen(t, key);
      // ignore: avoid_print
      print('WALK ${entry.key} ${(share * 100).toStringAsFixed(1)} %');
      expect(
        share,
        lessThanOrEqualTo(_lightAllowed[entry.key] ?? .02),
        reason:
            '${entry.key}: ${(share * 100).toStringAsFixed(1)} % of the '
            'dark page is light',
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
