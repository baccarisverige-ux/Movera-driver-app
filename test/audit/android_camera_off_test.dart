import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Job 33: while the identity scan is off, the Android app must not list the
/// camera permission. Once it is listed, Android refuses "take a photo" and
/// the document scanner's fallback until the driver allows the camera.
void main() {
  test('the camera package\'s CAMERA permission is taken out again', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final camera = RegExp(
      r'<uses-permission[^>]*android\.permission\.CAMERA"[^>]*>',
    ).allMatches(manifest).single[0]!;
    expect(camera, contains('tools:node="remove"'));
  });

  test('the camera package\'s camera feature is taken out too', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final features = RegExp(
      r'<uses-feature[^>]*>',
    ).allMatches(manifest).map((match) => match[0]!).toList();
    expect(features, hasLength(1));
    expect(features.single, contains('android.hardware.camera.any'));
    expect(features.single, contains('tools:node="remove"'));
  });

  test('no other Android manifest brings it back', () {
    final others = Directory('android/app/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('AndroidManifest.xml'))
        .where((file) => !file.path.contains('/main/'));
    for (final file in others) {
      expect(
        file.readAsStringSync(),
        isNot(contains('android.permission.CAMERA')),
        reason: file.path,
      );
    }
  });
}
