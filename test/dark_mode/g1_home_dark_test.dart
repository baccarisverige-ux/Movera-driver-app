import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/main.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/home/components/home_reason_card.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';
import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';

/// Dark mode G1: Home, the online strip, the top edge and the side menu
/// read their colours from MoveraTokens, their status bar follows the
/// mode, and every text reads in both modes. Pictures for the owner when
/// DARK_SHOTS is set to a folder (never in CI).
void main() {
  final shots = Platform.environment['DARK_SHOTS'];
  final light = moveraLightTheme();
  final dark = moveraDarkTheme();

  setUpAll(() async {
    await loadDesignFonts();
    // Pictures only: the app's own text (Roboto on Android) in Inter, so
    // the owner sees words, not the test font's boxes.
    if (shots != null) {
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
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(DriverAppearance.resetForTest);

  Future<void> shot(WidgetTester t, GlobalKey key, String name) async {
    if (shots == null) return;
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  /// Dark reads (4.5:1, icons 3:1) but for the named [_darkExceptions].
  /// Light is today exactly: a text below 4.5:1 today is allowed only when
  /// it is written in [_lightToday] with its ratio.
  /// [hidden]: texts covered by something else in this state (both modes).
  void expectDarkReadsLightIsToday(
    List<ContrastIssue> issues, {
    Set<String> hidden = const {},
  }) {
    final unexpected = [
      for (final i in issues)
        if (!hidden.contains(i.text) && !_allowed(i)) i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  testWidgets('the side menu reads in both modes', (t) async {
    expectDarkReadsLightIsToday(
      await contrastIssuesInBothModes(
        t,
        (_) => const Scaffold(body: DriverSideMenu(isOnline: true)),
        light: light,
        dark: dark,
      ),
    );
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      await contrastIssuesIn(
        t,
        (_) => const Scaffold(body: DriverSideMenu(isOnline: true)),
        mode: mode,
        light: light,
        dark: dark,
      );
      await shot(t, _menuKey(t), 'g1-menu-${mode.name}');
    }
  });

  testWidgets('the reason card reads in both modes, all three tones', (
    t,
  ) async {
    final issues = await contrastIssuesInBothModes(
      t,
      (_) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (final tone in HomeReasonTone.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: HomeReasonCard(
                    text: 'You are offline: ${tone.name}',
                    actionLabel: 'Fix',
                    onAction: () {},
                    onClose: () {},
                    tone: tone,
                  ),
                ),
            ],
          ),
        ),
      ),
      light: light,
      dark: dark,
    );
    expectDarkReadsLightIsToday(issues);
  });

  testWidgets('a kit page reads in both modes; Call 112 stays red with '
      'white words in dark', (t) async {
    Widget page(BuildContext _) => MoveraPage(
      title: 'Help',
      children: [
        const MoveraSection('SAFETY'),
        MoveraBand(
          children: [
            MoveraRow(
              title: 'Share my trip',
              subtitle: 'With one contact',
              value: 'On',
              onTap: () {},
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: MoveraButton(
            label: 'Call 112',
            kind: MoveraButtonKind.red,
            onTap: () {},
          ),
        ),
      ],
    );
    expectDarkReadsLightIsToday(
      await contrastIssuesInBothModes(t, page, light: light, dark: dark),
    );

    // The last pump was dark.
    final words = t.widget<Text>(find.text('Call 112'));
    final ink = DefaultTextStyle.of(
      t.element(find.text('Call 112')),
    ).style.merge(words.style).color;
    expect(ink, MoveraSafetyColors.onCall112);
    final red = find.ancestor(
      of: find.text('Call 112'),
      matching: find.byWidgetPredicate(
        (w) =>
            (w is Material && w.color == MoveraSafetyColors.call112) ||
            (w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).color ==
                    MoveraSafetyColors.call112) ||
            (w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).color ==
                    MoveraSafetyColors.call112),
      ),
    );
    expect(red, findsWidgets);
    expect(MoveraSafetyColors.call112, const Color(0xFFD93A30));
  });

  testWidgets('every status bar follows the mode', (t) async {
    late BuildContext lightContext, darkContext;
    await t.pumpWidget(
      MaterialApp(
        theme: light,
        home: Builder(
          builder: (c) {
            lightContext = c;
            return const SizedBox();
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(moveraStatusBar(lightContext), SystemUiOverlayStyle.dark);
    expect(
      HomeEdgeFrame.statusBarFor(lightContext),
      HomeEdgeFrame.darkStatusBar,
    );
    await t.pumpWidget(
      MaterialApp(
        theme: dark,
        home: Builder(
          builder: (c) {
            darkContext = c;
            return const SizedBox();
          },
        ),
      ),
    );
    // A theme change fades in (AnimatedTheme): read it once it is there.
    await t.pumpAndSettle();
    expect(moveraStatusBar(darkContext), SystemUiOverlayStyle.light);
    expect(
      HomeEdgeFrame.statusBarFor(darkContext),
      HomeEdgeFrame.lightStatusBar,
    );
    expect(
      HomeEdgeFrame.lightStatusBar.statusBarIconBrightness,
      Brightness.light,
    );
  });

  Future<GlobalKey> pumpApp(WidgetTester t, ThemeMode mode) async {
    IslandMessages.reset();
    ScheduledRideStore.reset();
    DriverStartPosition.clearMemory();
    await (await SharedPreferences.getInstance()).setString(
      DriverStartPosition.key,
      '{"lat":59.3326,"lng":18.0649}',
    );
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    DriverAppearance.enabledForTest = true;
    DriverAppearance.themeMode.value = mode;
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: const MoveraApp()));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    return key;
  }

  for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Home in ${mode.name}: the bar, the sheet and the top edge '
        'follow the mode; the texts read', (t) async {
      final key = await pumpApp(t, mode);
      final k = mode == ThemeMode.dark ? MoveraTokens.dark : MoveraTokens.light;
      final bar = t.widget<ColoredBox>(
        find.byKey(const ValueKey<String>('home-flat-bar')),
      );
      expect(bar.color, k.surfaceRaised);
      await shot(t, key, 'g1-home-${mode.name}');
      expectDarkReadsLightIsToday(
        await contrastIssuesOnScreen(t, key, mode: mode),
        // The sheet's heading lies under the Go button while the sheet is
        // down (not visible); it is checked with the sheet open below.
        hidden: {'Today'},
      );
      // Dark: the heading too, once the sheet is open.
      final panel = t.widget<SlidingUpPanel>(find.byType(SlidingUpPanel));
      panel.controller!.open();
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await shot(t, key, 'g1-home-sheet-${mode.name}');
      expectDarkReadsLightIsToday(
        await contrastIssuesOnScreen(t, key, mode: mode),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}

/// The RepaintBoundary contrastIssuesIn pumps (the whole phone).
GlobalKey _menuKey(WidgetTester t) =>
    t.widget<RepaintBoundary>(find.byType(RepaintBoundary).first).key!
        as GlobalKey;

/// LIGHT, below 4.5:1 today (icons: 3:1). Kept: light as it is today;
/// owner decides. Text -> (ratio today, colours).
const _lightToday = <String, (double, String)>{
  'dev': (2.23, 'menu build tag #A9AEB8 on white'),
  'Fix': (2.69, 'reason card warning action #E08A00 on white'),
  'icon U+F815': (2.69, 'reason card warning icon #E08A00 on white'),
  'With one contact': (4.19, 'kit textSecond #777C86 on white'),
  'On': (4.19, 'kit textSecond #777C86 on white'),
  'Paused': (3.93, 'Home sheet value #7A818C on white'),
  'None yet': (3.93, 'Home sheet value #7A818C on white'),
  'LAST TRIP': (3.15, 'top island label #8F9197 on white'),
};

/// DARK, named exceptions only. Text -> why.
const _darkExceptions = <String, String>{
  // Open question to the owner (G1 report): the top island keeps its white
  // face over the map in both modes, so its label is today's light one.
  'LAST TRIP': 'top island stays white in dark, owner decides (3.15:1)',
};

bool _allowed(ContrastIssue i) {
  if (i.mode == ThemeMode.dark) return _darkExceptions.containsKey(i.text);
  final today = _lightToday[i.text];
  // Light as it is today: the same ratio, not a worse one.
  return today != null && i.ratio >= today.$1 - .01;
}
