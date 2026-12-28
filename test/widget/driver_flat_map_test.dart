// Owner 2026-12-14: "remove from the driver app when zooming, it's showing
// like 3D rotation. I want only rotation with 2 fingers works only."
// The driver map stays flat (tilt 0) at every zoom, in navigation and on
// arrival; the tilt gesture is off; two-finger rotation, pinch and pan stay.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/navigation/driver_camera_controller.dart';
import 'package:movera/widgets/custom_google_map.dart';

import '../../integration_test/headless_map_platform.dart';

void main() {
  test('driver map tilt is 0 at every zoom and on arrival', () {
    expect(DriverCameraPolicy.tiltEnabled, isFalse);
    for (var z = 3.0; z <= 21; z += .25) {
      expect(DriverCameraPolicy.tiltForZoom(z), 0, reason: 'zoom $z');
    }
  });

  testWidgets('flat map: no tilt gesture, rotate/zoom/pan stay on', (
    tester,
  ) async {
    final original = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CustomGoogleMap(
            myLocationEnabled: false,
            tiltGesturesEnabled: true,
          ),
        ),
      ),
    );
    await tester.pump();
    final sdk = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(sdk.tiltGesturesEnabled, isFalse);
    // Owner 2026-12-24: the driver map without 3D, so no raised buildings.
    expect(sdk.buildingsEnabled, isFalse);
    expect(sdk.rotateGesturesEnabled, isTrue);
    expect(sdk.zoomGesturesEnabled, isTrue);
    expect(sdk.scrollGesturesEnabled, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('no driver screen turns the tilt gesture on', () {
    final hits = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where(
          (f) => f.readAsStringSync().contains('tiltGesturesEnabled: true'),
        )
        .map((f) => f.path)
        .toList();
    expect(hits, isEmpty);
  });

  test('no driver screen turns 3D buildings on', () {
    final hits = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains('buildingsEnabled: true'))
        .map((f) => f.path)
        .toList();
    expect(hits, isEmpty);
  });

  test('web pinch keeps the map flat', () {
    final js = File('web/driver_map_camera.js').readAsStringSync();
    expect(js, contains('const TILT_ENABLED = false;'));
  });
}
