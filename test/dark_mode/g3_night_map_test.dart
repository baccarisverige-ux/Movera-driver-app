import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/main.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/styles/movera_map_palette.dart';
import 'package:movera/styles/movera_map_style.dart';
import 'package:movera/styles/movera_night_map.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';
import 'painted_map_platform.dart';

/// Dark mode G3: the night map. By night the same map gets the night style
/// (no new map, no new map call), the route's dark end turns light, the
/// markers keep their own pictures; by day everything is as today. The top
/// island and Home's round buttons follow HomeIslandLook.darkWithApp
/// (default false: white as today). Pictures for the owner when DARK_SHOTS
/// is set (never in CI).
void main() {
  final shots = Platform.environment['DARK_SHOTS'];

  setUpAll(() async {
    await loadDesignFonts();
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
  tearDown(() {
    DriverAppearance.resetForTest();
    HomeIslandLook.darkWithApp = true; // the default (TestFlight 123)
  });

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

  PaintedMapPlatform paintedMaps() {
    final before = GoogleMapsFlutterPlatform.instance;
    final maps = PaintedMapPlatform();
    GoogleMapsFlutterPlatform.instance = maps;
    addTearDown(() => GoogleMapsFlutterPlatform.instance = before);
    return maps;
  }

  /// A running ride (to the pickup, route drawn) under [mode], which the
  /// test can change while the ride runs.
  Future<(GlobalKey, ValueNotifier<ThemeMode>)> pumpRide(
    WidgetTester t,
    PaintedMapPlatform maps,
    ThemeMode mode,
  ) async {
    final config = DriverRuntimeConfig.current;
    addTearDown(() => DriverRuntimeConfig.current = config);
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      externalRouting: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      simulatedArrival: true,
      skipAccountActivation: false,
    );
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final theme = ValueNotifier(mode);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => ValueListenableBuilder<ThemeMode>(
            valueListenable: theme,
            builder: (_, mode, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: moveraLightTheme(),
              darkTheme: moveraDarkTheme(),
              themeMode: mode,
              home: AcceptRide(
                tripId: 'night-trip',
                locationRepository: _OneFix(),
                routeRepository: _Routes(),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(t, maps);
    t
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await settle(t, maps);
    return (key, theme);
  }

  Set<Color> lineColours(PaintedMapPlatform maps) => {
    for (final l in maps.polylines[maps.created.single]!.values) l.color,
  };

  testWidgets('a running ride by day: the day style and the day route, as '
      'today', (t) async {
    final maps = paintedMaps();
    final (key, _) = await pumpRide(t, maps, ThemeMode.light);
    final id = maps.created.single;
    expect(maps.style[id], anyOf(_dayStyles));
    expect(lineColours(maps), isNotEmpty);
    expect(
      lineColours(maps).intersection(DriverRouteStyle.gradientColors.toSet()),
      isNotEmpty,
    );
    await shot(t, key, 'g3-ride-light');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a running ride by night: the night style, the route reads '
      'on it, the markers keep their pictures', (t) async {
    final maps = paintedMaps();
    final (key, _) = await pumpRide(t, maps, ThemeMode.dark);
    final id = maps.created.single;
    expect(maps.style[id], anyOf(_nightStyles));
    final colours = lineColours(maps);
    expect(colours, isNotEmpty);
    // The Movera dark end is gone by night; every route colour is a night
    // one and stands out from the night land and roads.
    expect(colours, isNot(contains(DriverRouteStyle.destinationColor)));
    for (final c in colours) {
      expect(c, isNot(anyOf(DriverRouteStyle.gradientColors)));
      expect(
        contrastRatio(c.withValues(alpha: 1), const Color(0xFF1C242C)),
        greaterThanOrEqualTo(3),
        reason: 'route colour $c on the night land',
      );
    }
    expect(maps.markers[id], isNotEmpty);
    await shot(t, key, 'g3-ride-dark');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Auto at sunset while a ride runs: the style changes on the '
      'same map, the route and markers stay', (t) async {
    final maps = paintedMaps();
    final (_, theme) = await pumpRide(t, maps, ThemeMode.light);
    final id = maps.created.single;
    final markersBefore = maps.markers[id]!.keys.toSet();
    final linesBefore = maps.polylines[id]!.keys.toSet();
    expect(linesBefore, isNotEmpty);
    final clearedBefore = maps.cleared;

    theme.value = ThemeMode.dark; // the sun sets
    await settle(t, maps);

    expect(maps.created, [id], reason: 'no new map');
    expect(maps.style[id], anyOf(_nightStyles));
    expect(maps.styles[id]!.where((s) => _nightStyles.contains(s)), isNotEmpty);
    expect(maps.markers[id]!.keys.toSet(), markersBefore);
    expect(maps.polylines[id]!.keys.toSet(), linesBefore);
    expect(maps.cleared, clearedBefore, reason: 'nothing taken off the map');
    expect(
      lineColours(maps),
      isNot(contains(DriverRouteStyle.destinationColor)),
    );

    theme.value = ThemeMode.light; // and back at sunrise
    await settle(t, maps);
    expect(maps.created, [id]);
    expect(maps.style[id], anyOf(_dayStyles));
    expect(maps.polylines[id]!.keys.toSet(), linesBefore);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a running ride with a Map ID, day -> night -> day: a new '
      'map each change, same marker and line ids, the ride keeps steering '
      'the NEW map, nothing sent to a map taken down', (t) async {
    final maps = paintedMaps();
    CustomGoogleMap.debugMapId = 'movera-test-map';
    addTearDown(() => CustomGoogleMap.debugMapId = null);
    final (_, theme) = await pumpRide(t, maps, ThemeMode.light);
    final day = maps.created.single;
    expect(maps.mapIdOf[day], 'movera-test-map');
    final markers = maps.markers[day]!.keys.toSet();
    final lines = maps.polylines[day]!.keys.toSet();

    theme.value = ThemeMode.dark; // the sun sets
    await settle(t, maps);
    expect(maps.created, hasLength(2));
    final night = maps.created.last;
    expect(maps.mapIdOf[night], isNull);
    expect(maps.style[night], moveraNightStyle);
    expect(maps.markers[night]!.keys.toSet(), markers);
    expect(maps.polylines[night]!.keys.toSet(), lines);
    final before = maps.cameraCalls[night] ?? 0;
    // The ride moves its camera on its own (the follow, the route fit).
    t.widget<SlidingUpPanel>(find.byType(SlidingUpPanel)).controller!.close();
    await settle(t, maps);
    t
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await settle(t, maps);
    expect(maps.cameraCalls[night] ?? 0, greaterThan(before));

    theme.value = ThemeMode.light; // and back at sunrise
    await settle(t, maps);
    expect(maps.created, hasLength(3));
    expect(maps.mapIdOf[maps.created.last], 'movera-test-map');
    expect(maps.callsAfterDispose, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  Future<void> pumpMap(
    WidgetTester t,
    ThemeMode mode, {
    String cloudMapId = '',
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: moveraLightTheme(),
        darkTheme: moveraDarkTheme(),
        themeMode: mode,
        home: Scaffold(
          body: CustomGoogleMap(
            cloudMapId: cloudMapId,
            polylines: {
              Polyline(
                polylineId: const PolylineId('route'),
                color: DriverRouteStyle.destinationColor,
                points: const [LatLng(59.33, 18.06), LatLng(59.34, 18.07)],
              ),
            },
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 50));
  }

  testWidgets('a cloud Map ID: in dark mode the map, its lines and its '
      'loading ground stay as by day', (t) async {
    final maps = paintedMaps();
    await pumpMap(t, ThemeMode.dark, cloudMapId: 'cloud-map-id');
    final id = maps.created.single;
    // No in-app style (the plugin sends null as ''), as by day today.
    expect(maps.style[id], anyOf(isNull, isEmpty));
    expect(lineColours(maps), {DriverRouteStyle.destinationColor});
    await t.pumpWidget(const SizedBox());

    // Without a Map ID the same dark app gets the night map (control).
    final night = paintedMaps();
    await pumpMap(t, ThemeMode.dark);
    expect(night.style[night.created.single], anyOf(_nightStyles));
    expect(lineColours(night), {MoveraNightMap.routeEnd});
    await t.pumpWidget(const SizedBox());

    // The loading ground (Maps not ready yet): day with a Map ID.
    final ready = CustomGoogleMap.mapsReadyProbe;
    CustomGoogleMap.mapsReadyProbe = () => false;
    addTearDown(() => CustomGoogleMap.mapsReadyProbe = ready);
    Color ground() => t
        .widget<ColoredBox>(
          find
              .descendant(
                of: find.byType(CustomGoogleMap),
                matching: find.byType(ColoredBox),
              )
              .first,
        )
        .color;
    await pumpMap(t, ThemeMode.dark, cloudMapId: 'cloud-map-id');
    expect(ground(), MoveraMapPalette.land);
    await pumpMap(t, ThemeMode.dark);
    expect(ground(), MoveraMapPalette.nightLand);
    await t.pumpWidget(const SizedBox());
  });

  test('the night route colours: the day ones turn, the others stay', () {
    expect(
      MoveraNightMap.line(DriverRouteStyle.destinationColor),
      MoveraNightMap.routeEnd,
    );
    expect(
      MoveraNightMap.line(DriverRouteStyle.pickupColor),
      DriverRouteStyle.pickupColor,
    );
    for (final c in DriverRouteStyle.gradientColors) {
      expect(
        contrastRatio(MoveraNightMap.line(c), const Color(0xFF1C242C)),
        greaterThanOrEqualTo(3),
      );
    }
  });

  Future<GlobalKey> pumpHome(WidgetTester t, ThemeMode mode) async {
    IslandMessages.reset();
    ScheduledRideStore.reset();
    DriverStartPosition.clearMemory();
    await (await SharedPreferences.getInstance()).setString(
      DriverStartPosition.key,
      '{"lat":59.3326,"lng":18.0649}',
    );
    paintedMaps();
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
    // The round buttons' pictures (the shield) finish loading.
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    return key;
  }

  for (final darkIsland in const [false, true]) {
    final look = darkIsland ? 'island-dark' : 'island-white';
    testWidgets('Home by night, top island and round buttons $look', (t) async {
      HomeIslandLook.darkWithApp = darkIsland;
      final key = await pumpHome(t, ThemeMode.dark);
      final island = t.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(HomeTopButton).first,
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final face = (island.decoration as BoxDecoration).color;
      expect(
        face,
        darkIsland ? const Color(0xFF1C242C) : const Color(0xFFFFFFFF),
      );
      await shot(t, key, 'g3-home-dark-$look');
      final issues = await contrastIssuesOnScreen(t, key, mode: ThemeMode.dark);
      final unexpected = [
        for (final i in issues)
          // White island (today's look, the default): its label stays the
          // light one, 3.15:1, owner decides (as in G1).
          if (!(i.text == 'LAST TRIP' && !darkIsland) &&
              !_bothModes.containsKey(i.text))
            i,
      ];
      expect(unexpected, isEmpty, reason: unexpected.join('\n'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('Home by day: the island is white whatever the setting', (
    t,
  ) async {
    HomeIslandLook.darkWithApp = true;
    final key = await pumpHome(t, ThemeMode.light);
    final ctx = t.element(find.byKey(const ValueKey<String>('home-island')));
    expect(HomeIslandLook.faceOf(ctx), const Color(0xFFFFFFFF));
    expect(HomeIslandLook.nightOf(ctx), isFalse);
    await shot(t, key, 'g3-home-light');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}

/// A few frames, the markers' pictures decoded, a few more frames.
Future<void> settle(WidgetTester t, PaintedMapPlatform maps) async {
  for (var round = 0; round < 3; round++) {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await maps.decode(t);
  }
  await t.pump(const Duration(milliseconds: 50));
}

/// The same in both modes, named (text -> why).
const _bothModes = <String, String>{
  // The sheet's heading lies under the Go button while the sheet is down
  // (not visible); G1 checks it with the sheet open.
  'Today': 'hidden under the Go button',
};

final _dayStyles = [moveraMapStyleFar, moveraMapStyleNear, moveraMapStyleClose];
final _nightStyles = [
  moveraNightStyleFar,
  moveraNightStyleNear,
  moveraNightStyleClose,
];

/// One fresh fix south of the demo pickup, then silence: the car stands.
class _OneFix implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3189, 18.0615),
    speedMetersPerSecond: 0,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

/// A road route between the two points, with a bend.
class _Routes implements RouteRepository {
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async => RoadRoute(
    points: [
      for (var i = 0; i <= 20; i++)
        GeoPoint(
          origin.latitude + (destination.latitude - origin.latitude) * i / 20,
          origin.longitude +
              (destination.longitude - origin.longitude) *
                  (i < 10 ? i / 40 : (i - 5) / 15),
        ),
    ],
    distanceMeters: 1500,
    durationSeconds: 300,
  );
}
