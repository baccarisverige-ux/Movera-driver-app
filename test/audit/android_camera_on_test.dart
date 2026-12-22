import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Job 33, the release that switches the identity scan on: Android lists the
/// camera, and `MainActivity` asks for it (lib/core/device/
/// camera_permission.dart). While the scan was off the line was taken out.
void main() {
  test('the Android app lists the camera and can ask for it', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final camera = RegExp(
      r'<uses-permission[^>]*android\.permission\.CAMERA"[^>]*>',
    ).allMatches(manifest).single[0]!;
    expect(camera, isNot(contains('tools:node')));
    expect(
      File(
        'android/app/src/main/kotlin/se/movera/driver/MainActivity.kt',
      ).readAsStringSync(),
      contains('"se.movera.driver/camera"'),
    );
  });

  test('a phone without a camera can still install the app', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final name in ['camera', 'camera.any', 'camera.autofocus']) {
      final feature = RegExp(
        '<uses-feature[^>]*"android\\.hardware\\.${RegExp.escape(name)}"[^>]*>',
      ).allMatches(manifest).single[0]!;
      expect(feature, contains('android:required="false"'), reason: name);
    }
  });
}
