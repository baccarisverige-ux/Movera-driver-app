import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android manifest does not request legacy external storage', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, isNot(contains('READ_EXTERNAL_STORAGE')));
    // The camera package (job 33) asks for it; Movera takes it out again.
    final write = RegExp(
      r'<uses-permission[^>]*WRITE_EXTERNAL_STORAGE[^>]*>',
    ).allMatches(manifest).single[0]!;
    expect(write, contains('tools:node="remove"'));
    expect('WRITE_EXTERNAL_STORAGE'.allMatches(manifest), hasLength(1));
    expect(manifest, contains('android.permission.INTERNET'));
    expect(manifest, contains('ACCESS_FINE_LOCATION'));
    expect(manifest, contains('ACCESS_COARSE_LOCATION'));
  });
}
