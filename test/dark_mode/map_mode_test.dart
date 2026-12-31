import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/styles/movera_map_style.dart';
import 'package:movera/styles/movera_night_map.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'painted_map_platform.dart';

/// TestFlight 123, owner (18:50 UTC): the dark map exactly as build 123
/// (the app's own night style, no Map ID), and by day the usual cloud map
/// (the Map ID). A Map ID is fixed when a map is created, so a mode change
/// with a Map ID builds the map once more; without one, nothing is rebuilt;
/// zooming never rebuilds.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => CustomGoogleMap.debugMapId = null);

  PaintedMapPlatform paintedMaps() {
    final before = GoogleMapsFlutterPlatform.instance;
    final maps = PaintedMapPlatform();
    GoogleMapsFlutterPlatform.instance = maps;
    addTearDown(() => GoogleMapsFlutterPlatform.instance = before);
    return maps;
  }

  final route = Polyline(
    polylineId: const PolylineId('route'),
    color: DriverRouteStyle.destinationColor,
    points: const [LatLng(59.33, 18.06), LatLng(59.34, 18.07)],
  );

  Future<ValueNotifier<ThemeMode>> pumpMap(
    WidgetTester t,
    ThemeMode mode,
  ) async {
    final theme = ValueNotifier(mode);
    await t.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: theme,
        builder: (_, mode, _) => MaterialApp(
          theme: moveraLightTheme(),
          darkTheme: moveraDarkTheme(),
          themeMode: mode,
          home: Scaffold(
            body: CustomGoogleMap(
              initialPosition: const CameraPosition(
                target: LatLng(59.33, 18.06),
                zoom: 15,
              ),
              polylines: {route},
            ),
          ),
        ),
      ),
    );
    // The theme animates: the first frame starts it, the next ends it.
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    return theme;
  }

  testWidgets('light with a Map ID: the cloud map, no own style', (t) async {
    final maps = paintedMaps();
    CustomGoogleMap.debugMapId = 'movera-test-map';
    await pumpMap(t, ThemeMode.light);
    final id = maps.created.single;
    expect(maps.mapIdOf[id], 'movera-test-map');
    expect(maps.style[id], anyOf(isNull, isEmpty));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('dark with a Map ID: no Map ID, the night style, night '
      'lines', (t) async {
    final maps = paintedMaps();
    CustomGoogleMap.debugMapId = 'movera-test-map';
    await pumpMap(t, ThemeMode.dark);
    final id = maps.created.single;
    expect(maps.mapIdOf[id], isNull);
    expect(maps.style[id], moveraNightStyle);
    expect(
      maps.polylines[id]!.values.single.color,
      MoveraNightMap.routeEnd,
      reason: 'the night line',
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('with a Map ID, day -> night -> day: a new map each change, '
      'at the last camera, the line kept, nothing sent to a map taken '
      'down', (t) async {
    final maps = paintedMaps();
    CustomGoogleMap.debugMapId = 'movera-test-map';
    final theme = await pumpMap(t, ThemeMode.light);
    final first = maps.created.single;
    const moved = CameraPosition(
      target: LatLng(59.35, 18.1),
      zoom: 13.2,
      bearing: 30,
    );
    t.widget<GoogleMap>(find.byType(GoogleMap)).onCameraMove!(moved);
    await t.pump();
    theme.value = ThemeMode.dark;
    // The theme animates: the first frame starts it, the next ends it.
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(maps.created, hasLength(2), reason: 'one new map');
    final night = maps.created.last;
    expect(maps.disposed, contains(first));
    expect(maps.mapIdOf[night], isNull);
    expect(maps.openedAt[night], moved, reason: 'the last camera');
    expect(maps.polylines[night]!.keys, [route.polylineId]);
    theme.value = ThemeMode.light;
    // The theme animates: the first frame starts it, the next ends it.
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(maps.created, hasLength(3));
    expect(maps.mapIdOf[maps.created.last], 'movera-test-map');
    expect(maps.callsAfterDispose, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('no Map ID in the build: a mode change rebuilds nothing', (
    t,
  ) async {
    final maps = paintedMaps();
    final theme = await pumpMap(t, ThemeMode.light);
    theme.value = ThemeMode.dark;
    // The theme animates: the first frame starts it, the next ends it.
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    theme.value = ThemeMode.light;
    // The theme animates: the first frame starts it, the next ends it.
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(maps.created, hasLength(1));
    await t.pumpWidget(const SizedBox());
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('with a Map ID, zooming never rebuilds the map ($mode)', (
      t,
    ) async {
      final maps = paintedMaps();
      CustomGoogleMap.debugMapId = 'movera-test-map';
      await pumpMap(t, mode);
      for (var z = 16.0; z >= 5; z -= 0.5) {
        t.widget<GoogleMap>(find.byType(GoogleMap)).onCameraMove!(
          CameraPosition(target: const LatLng(59.33, 18.06), zoom: z),
        );
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(maps.created, hasLength(1));
      await t.pumpWidget(const SizedBox());
    });
  }
}
