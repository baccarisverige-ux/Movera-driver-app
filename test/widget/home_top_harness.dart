// A live build's screens around Home, for the tests of the screen's top.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../ride_sheet/ride_letters.dart';

/// A folder to write the pictures to, over a real map picture (local use).
const topShots = String.fromEnvironment('TOP_SHOTS');
const topMapFile = String.fromEnvironment('TOP_MAP');

/// With pictures: `<folder>/Inter-` instead of Roboto, near the iPhone's font.
const topFontFiles = String.fromEnvironment('TOP_FONT');

class PaintedMap extends HeadlessMapPlatform {
  PaintedMap(this.picture);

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

Future<void> topFrames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> topFonts(WidgetTester tester) => tester.runAsync(() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts';
  final roboto = FontLoader('Roboto');
  final own = topFontFiles.isEmpty;
  for (final weight in ['Regular', 'Medium', if (!own) 'SemiBold', 'Bold']) {
    final bytes = File(
      '${own ? '$dir/Roboto-' : topFontFiles}$weight.ttf',
    ).readAsBytesSync();
    roboto.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await roboto.load();
  await loadRideLetters();
  final icons = File('$dir/MaterialIcons-Regular.otf').readAsBytesSync();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(ByteData.sublistView(icons)))).load();
});

/// A live build's screens: the strip's frame around Home.
Future<(GlobalKey<NavigatorState>, DriverSessionController)> pumpTop(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double top = 62,
  double bottom = 0,
  double text = 1,
  String language = 'en',
  Widget? home,
  int settle = 25,
  PaintedMap Function(ui.Image? picture)? map,
  // What the phone kept from the run before.
  Map<String, Object> stored = const {},
}) async {
  await topFonts(tester);
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = size * 3
    ..padding = FakeViewPadding(top: top * 3, bottom: bottom * 3)
    ..viewPadding = FakeViewPadding(top: top * 3, bottom: bottom * 3);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  IslandMessages.reset();
  DriverAppTexts.language = language;
  addTearDown(() => DriverAppTexts.language = 'en');
  SharedPreferences.setMockInitialValues({
    ...stored,
    DriverStartPosition.key: '{"lat":59.3326,"lng":18.0649}',
  });
  DriverStartPosition.clearMemory();
  final maps = GoogleMapsFlutterPlatform.instance;
  ui.Image? picture;
  if (topMapFile.isNotEmpty) {
    await tester.runAsync(() async {
      picture = await decodeImageFromList(File(topMapFile).readAsBytesSync());
    });
  }
  GoogleMapsFlutterPlatform.instance = (map ?? PaintedMap.new)(picture);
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
          home: home ?? DriverHome(sessionController: session),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final context = tester.element(find.byType(DriverTopFrame));
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      await precacheImage(image.image, context);
    }
    for (final name in ['good', 'info', 'bolt', 'look', 'problem']) {
      await precacheImage(AssetImage('assets/icons/island_$name.png'), context);
    }
  });
  await topFrames(tester, settle);
  return (nav, session);
}

Future<void> endTop(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

Brightness? statusIcons() => SystemChrome.latestStyle?.statusBarIconBrightness;
