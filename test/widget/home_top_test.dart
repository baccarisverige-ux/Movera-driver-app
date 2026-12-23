// The top of Home (owner 2026-12-23): two round buttons, a nearly white
// island between them, and the map up to the top edge of the screen.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/content/driver_online_strip.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// A folder to write the pictures to, over a real map picture (local use).
const _shots = String.fromEnvironment('TOP_SHOTS');
const _mapFile = String.fromEnvironment('TOP_MAP');

class _PaintedMap extends HeadlessMapPlatform {
  _PaintedMap(this.picture);

  final ui.Image? picture;

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) {
    super.buildViewWithConfiguration(
      creationId,
      onPlatformViewCreated,
      widgetConfiguration: widgetConfiguration,
      mapConfiguration: mapConfiguration,
      mapObjects: mapObjects,
    );
    return ColoredBox(
      key: const ValueKey<String>('painted-map'),
      color: const Color(0xFFCDEBCB),
      child: picture == null
          ? const SizedBox.expand()
          : RawImage(image: picture, fit: BoxFit.cover),
    );
  }
}

const _island = ValueKey<String>('home-island');
const _middle = ValueKey<String>('last-trip-launcher');
const _search = ValueKey<String>('destination-mode-open');

final _menuTap = find.ancestor(
  of: find.byType(HomeMenuIcon),
  matching: find.byType(InkWell),
);

/// What is painted of a button.
Rect _painted(WidgetTester tester, Finder tap) => tester.getRect(
  find.descendant(of: tap, matching: find.byType(HomeTopSurface)),
);

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _fonts(WidgetTester tester) => tester.runAsync(() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts';
  final roboto = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final bytes = File('$dir/Roboto-$weight.ttf').readAsBytesSync();
    roboto.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await roboto.load();
  final icons = File('$dir/MaterialIcons-Regular.otf').readAsBytesSync();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(ByteData.sublistView(icons)))).load();
});

/// A live build's screens: the strip's frame around Home.
Future<(GlobalKey<NavigatorState>, DriverSessionController)> _pump(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double top = 62,
  double text = 1,
  String language = 'en',
}) async {
  await _fonts(tester);
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = size * 3
    ..padding = FakeViewPadding(top: top * 3)
    ..viewPadding = FakeViewPadding(top: top * 3);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  IslandMessages.reset();
  DriverAppTexts.language = language;
  addTearDown(() => DriverAppTexts.language = 'en');
  SharedPreferences.setMockInitialValues({
    DriverStartPosition.key: '{"lat":59.3326,"lng":18.0649}',
  });
  DriverStartPosition.clearMemory();
  final maps = GoogleMapsFlutterPlatform.instance;
  ui.Image? picture;
  if (_mapFile.isNotEmpty) {
    await tester.runAsync(() async {
      picture = await decodeImageFromList(File(_mapFile).readAsBytesSync());
    });
  }
  GoogleMapsFlutterPlatform.instance = _PaintedMap(picture);
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  final nav = GlobalKey<NavigatorState>();
  final session = DriverSessionController();
  addTearDown(session.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('shot'),
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        useInheritedMediaQuery: true,
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: nav,
          navigatorObservers: [driverRouteObserver],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData.light(useMaterial3: true),
          builder: (_, child) => LayoutViewport(
            child: DriverTopFrame(
              session: session,
              navigatorKey: nav,
              child: child!,
            ),
          ),
          home: DriverHome(sessionController: session),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final context = tester.element(find.byType(DriverHome));
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      await precacheImage(image.image, context);
    }
    for (final name in ['good', 'info', 'bolt', 'look', 'problem']) {
      await precacheImage(AssetImage('assets/icons/island_$name.png'), context);
    }
  });
  await _frames(tester, 25);
  return (nav, session);
}

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

Future<void> _show(WidgetTester tester, IslandMessage message) async {
  IslandMessages.show(message);
  await _frames(tester, 10);
}

Brightness? _statusIcons() => SystemChrome.latestStyle?.statusBarIconBrightness;

bool _hits(WidgetTester tester, Finder target, Offset at) {
  final box = tester.renderObject(target);
  return tester.hitTestOnBinding(at).path.any((e) => e.target == box);
}

/// The longest of the messages that vary most in length.
IslandMessage _longest() {
  final all = [
    HomeIslandNotices.holdSuspended(() {}),
    HomeIslandNotices.holdNotActive(() {}),
    HomeIslandNotices.lateReassigned(16),
    HomeIslandNotices.documentExpired('Taxiförarlegitimation'),
    HomeIslandNotices.offlineAfterMissed(12),
    HomeIslandNotices.leaveNow('14:30', riderName: 'Alexandra'),
    HomeIslandNotices.unreadableTripNotClosed,
    HomeIslandNotices.riderCancelledWithFee(
      const Money(minorUnits: 3500, currency: 'SEK'),
    ),
  ]..sort((a, b) => b.title.length.compareTo(a.title.length));
  return all.first;
}

void main() {
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);

  testWidgets('sizes: 32 high buttons 16 from the sides, island 155 x 32', (
    tester,
  ) async {
    await _pump(tester);
    final island = tester.getRect(find.byKey(_island));
    expect(island.size, const Size(155, 32));
    expect(island.center.dx, 201);
    expect(island.top, 76);
    expect(_painted(tester, _menuTap), const Rect.fromLTWH(16, 76, 32, 32));
    expect(
      _painted(tester, find.byKey(_search)),
      const Rect.fromLTWH(354, 76, 32, 32),
    );
    await _end(tester);
  });

  for (final language in ['en', 'sv', 'fr']) {
    for (final width in [320.0, 375.0, 390.0, 402.0, 430.0]) {
      testWidgets('the longest message leaves both buttons free: $language '
          '$width', (tester) async {
        for (final text in [1.0, 1.6, 3.0]) {
          await _pump(
            tester,
            size: Size(width, 780),
            text: text,
            language: language,
          );
          final message = _longest();
          await _show(tester, message);
          final island = tester.getRect(find.byKey(_island));
          final menu = _painted(tester, _menuTap);
          final search = _painted(tester, find.byKey(_search));
          expect(menu, Rect.fromLTWH(16, 76, 32, 32));
          expect(search, Rect.fromLTWH(width - 48, 76, 32, 32));
          expect(island.left - menu.right, greaterThanOrEqualTo(8));
          expect(search.left - island.right, greaterThanOrEqualTo(8));
          expect(island.height, 32);
          // Whole, inside the island.
          final words = find.descendant(
            of: find.byType(HomeMessageFace),
            matching: find.text(message.title),
          );
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: words, matching: find.byType(RichText)),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: message.title);
          expect(paragraph.text.style!.fontSize, greaterThanOrEqualTo(9));
          final box = tester.getRect(words);
          expect(island.contains(box.topLeft), isTrue);
          expect(island.contains(box.bottomRight), isTrue);
          // Each touch goes to the right one, 48 x 48 for the buttons.
          for (final (target, at) in [
            (_menuTap, menu),
            (find.byKey(_search), search),
          ]) {
            final touch = at.inflate(8);
            expect(tester.getRect(target), touch);
            for (final corner in [
              touch.topLeft + const Offset(.5, .5),
              touch.bottomRight - const Offset(.5, .5),
            ]) {
              expect(_hits(tester, target, corner), isTrue);
              expect(_hits(tester, find.byKey(_middle), corner), isFalse);
            }
          }
          for (final at in [
            island.centerLeft + const Offset(.5, 0),
            island.center,
            island.centerRight - const Offset(.5, 0),
          ]) {
            expect(_hits(tester, find.byKey(_middle), at), isTrue);
          }
          expect(tester.takeException(), isNull);
          await _end(tester);
        }
      });
    }
  }

  testWidgets('menu, search and island each answer their own tap', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tapAt(const Offset(201, 92));
    await _frames(tester, 8);
    expect(find.text('LAST TRIP'), findsOneWidget);
    await tester.tapAt(const Offset(9, 69));
    await _frames(tester, 6);
    expect(find.byKey(const ValueKey('driver-side-menu')), findsOneWidget);
    await _end(tester);
  });

  for (final (size, top) in const [
    (Size(393, 852), 59.0),
    (Size(402, 874), 62.0),
    (Size(375, 667), 20.0),
    (Size(412, 915), 24.0),
  ]) {
    testWidgets('no black behind the time, status text dark: inset $top', (
      tester,
    ) async {
      final (nav, session) = await _pump(tester, size: size, top: top);
      final map = find.byKey(const ValueKey('painted-map'));
      void home() {
        expect(find.byType(DriverOnlineStrip), findsNothing);
        expect(tester.getRect(map).top, 0);
        expect(tester.getRect(map).bottom, size.height);
        expect(tester.getRect(find.byKey(_island)).top, top + 14);
        expect(_statusIcons(), Brightness.dark);
      }

      home();
      late ui.Image image;
      late ByteData bytes;
      await tester.runAsync(() async {
        image = await tester
            .renderObject<RenderRepaintBoundary>(
              find.byKey(const ValueKey('shot')),
            )
            .toImage();
        bytes = (await image.toByteData())!;
      });
      for (var y = 0; y < top; y++) {
        for (var x = 0; x < image.width; x += 5) {
          final at = (y * image.width + x) * 4;
          expect(bytes.getUint8(at), greaterThan(190), reason: '$x, $y');
        }
      }
      image.dispose();

      // Online: the same.
      session.setOnline(true);
      await _frames(tester, 3);
      home();
      session.setOnline(false);
      await _frames(tester, 3);

      // A dialog over Home leaves it so.
      final before = tester.getRect(map);
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const AlertDialog(title: Text('Question')),
      ).ignore();
      await _frames(tester, 5);
      home();
      nav.currentState!.pop();
      await _frames(tester, 5);

      // Another screen has the black strip and white text; Home's map is
      // not resized under it, and comes back as it was.
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Trip')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getRect(map).size, before.size);
      expect(tester.getRect(map).top, before.top);
      await _frames(tester, 8);
      expect(find.byType(DriverOnlineStrip), findsOneWidget);
      expect(tester.getTopLeft(find.text('Trip')).dy, top);
      expect(_statusIcons(), Brightness.light);
      nav.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getTopLeft(find.text('Trip')).dy, top);
      await _frames(tester, 8);
      home();
      await _end(tester);
    });
  }

  testWidgets('a full-height sheet over Home ends under the time', (
    tester,
  ) async {
    final (nav, _) = await _pump(tester);
    showModalBottomSheet<void>(
      context: nav.currentContext!,
      isScrollControlled: true,
      builder: (_) => const SizedBox(height: 2000, key: ValueKey('tall')),
    ).ignore();
    await _frames(tester, 6);
    expect(tester.getTopLeft(find.byKey(const ValueKey('tall'))).dy, 62);
    await _end(tester);
  });

  testWidgets('"Your position is old" takes the status bar in its colour', (
    tester,
  ) async {
    await _pump(tester);
    StalePositionWarning.instance.stale.value = true;
    addTearDown(() => StalePositionWarning.instance.stale.value = false);
    await _frames(tester, 3);
    final banner = tester.getRect(
      find.byKey(const ValueKey('stale-position-banner')),
    );
    expect(banner.top, 0);
    expect(banner.height, greaterThanOrEqualTo(62 + 44));
    expect(tester.getRect(find.byKey(_island)).top, banner.bottom + 14);
    expect(_statusIcons(), Brightness.dark);
    StalePositionWarning.instance.stale.value = false;
    await _end(tester);
  });

  test('every text and mark on white has a contrast of 4.5 or more', () {
    const white = Color(0xFFFBFAF8);
    for (final color in [
      HomeIslandLook.ink,
      HomeIslandLook.icons,
      HomeIslandLook.grey,
      HomeIslandLook.green,
      HomeIslandLook.blue,
    ]) {
      expect(
        (white.computeLuminance() + .05) / (color.computeLuminance() + .05),
        greaterThanOrEqualTo(4.5),
        reason: '$color',
      );
    }
  });

  testWidgets('pictures: at rest, good, problem and the longest message', (
    tester,
  ) async {
    // The soft shadows, as on a phone.
    debugDisableShadows = false;
    await _pump(tester);
    Future<void> shot(String name) async {
      final screen = find.byKey(const ValueKey('shot'));
      if (_shots.isEmpty) {
        await expectLater(
          screen,
          matchesGoldenFile('home_top_shots/$name.png'),
        );
        return;
      }
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(screen)
            .toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_shots/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await shot('rest');
    for (final (name, message) in [
      (
        'good',
        const IslandMessage(title: 'Resa matchad', tone: IslandTone.success),
      ),
      ('problem', HomeIslandNotices.riderCancelled),
      ('longest', _longest()),
    ]) {
      IslandMessages.reset();
      await _frames(tester, 50);
      await _show(tester, message);
      await shot(name);
    }
    debugDisableShadows = true;
    await _end(tester);
  });
}
