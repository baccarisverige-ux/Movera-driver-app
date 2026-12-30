import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/styles/movera_map_style.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'painted_map_platform.dart';

/// TestFlight build 123, owner: "white mode appears for less than a second
/// and back again dark" when he zooms the map out. A new style string makes
/// the native map redraw its base map (light for a moment). By night the
/// map gets ONE style, from its first frame, and keeps it while the camera
/// moves; by day the zoom bands stay exactly as before.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  PaintedMapPlatform paintedMaps() {
    final before = GoogleMapsFlutterPlatform.instance;
    final maps = PaintedMapPlatform();
    GoogleMapsFlutterPlatform.instance = maps;
    addTearDown(() => GoogleMapsFlutterPlatform.instance = before);
    return maps;
  }

  Future<void> pumpMap(WidgetTester t, ThemeMode mode, double zoom) async {
    await t.pumpWidget(
      MaterialApp(
        theme: moveraLightTheme(),
        darkTheme: moveraDarkTheme(),
        themeMode: mode,
        home: Scaffold(
          body: CustomGoogleMap(
            cloudMapId: '',
            initialPosition: CameraPosition(
              target: const LatLng(59.33, 18.06),
              zoom: zoom,
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 50));
  }

  /// The finger zooms from [from] to [to] in small steps.
  Future<void> zoom(WidgetTester t, double from, double to) async {
    final steps = 40;
    for (var i = 1; i <= steps; i++) {
      final z = from + (to - from) * i / steps;
      t.widget<GoogleMap>(find.byType(GoogleMap)).onCameraMove!(
        CameraPosition(target: const LatLng(59.33, 18.06), zoom: z),
      );
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('dark, no Map ID: the night style from the first frame, and '
      'the same style the whole way from 16 down to 5 and back up', (t) async {
    final maps = paintedMaps();
    await pumpMap(t, ThemeMode.dark, 16);
    final id = maps.created.single;
    await zoom(t, 16, 5);
    await zoom(t, 5, 16);
    expect(maps.created, [id], reason: 'no new map');
    expect(
      maps.styles[id],
      hasLength(1),
      reason: 'a style sent again while zooming flashes the base map',
    );
    expect(
      maps.styles[id]!.single,
      moveraNightStyleNear,
      reason: 'the night style from the first frame (no day style first)',
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('dark, opened far out: the same one night style', (t) async {
    final maps = paintedMaps();
    await pumpMap(t, ThemeMode.dark, 8);
    expect(maps.styles[maps.created.single], [moveraNightStyleNear]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('by day the zoom bands are as before (far / near / close)', (
    t,
  ) async {
    final maps = paintedMaps();
    await pumpMap(t, ThemeMode.light, 16);
    final id = maps.created.single;
    expect(maps.styles[id]!.first, moveraMapStyleClose);
    await zoom(t, 16, 5);
    expect(maps.style[id], moveraMapStyleFar);
    await zoom(t, 5, 16);
    expect(maps.style[id], moveraMapStyleClose);
    expect(maps.styles[id]!.toSet(), {
      moveraMapStyleClose,
      moveraMapStyleNear,
      moveraMapStyleFar,
    });
    await t.pumpWidget(const SizedBox());
  });
}
