import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android manifest does not request legacy external storage', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    // The camera package (job 33) asks to write, and Android then adds the
    // read permission by itself. Movera takes both out again.
    for (final name in ['READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE']) {
      final line = RegExp(
        '<uses-permission[^>]*android\\.permission\\.$name"[^>]*>',
      ).allMatches(manifest).single[0]!;
      expect(line, contains('tools:node="remove"'), reason: name);
      expect(name.allMatches(manifest), hasLength(1), reason: name);
    }
    expect(manifest, contains('android.permission.INTERNET'));
    expect(manifest, contains('ACCESS_FINE_LOCATION'));
    expect(manifest, contains('ACCESS_COARSE_LOCATION'));
  });
}
