// L-DRIVER-WWT-COPY: lib/widgets/wwt.dart came in with 5da6eebd (job 39) as
// an unused byte-for-byte copy of whole_words_text.dart. No two files in lib
// may be the same file twice.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no file in lib is an exact copy of another', () {
    final seen = <String, String>{};
    final copies = <String>[];
    final files =
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final text = file.readAsStringSync();
      final first = seen[text];
      if (first != null) {
        copies.add('${file.path} = $first');
      } else {
        seen[text] = file.path;
      }
    }
    expect(copies, isEmpty);
  });
}
