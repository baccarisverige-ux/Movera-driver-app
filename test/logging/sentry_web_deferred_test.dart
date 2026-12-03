import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Coordinator 2026-12-03 "Go with (b)": with SENTRY_DSN set the Sentry SDK
/// put the live web main.dart.js 46 KB gzip over its budget. The SDK is only
/// reached through a deferred import, so it ships as its own part file; no
/// other lib/ file imports it directly.
void main() {
  test('the Sentry SDK is only reached through the deferred sentry_app', () {
    final start = File(
      'lib/core/logging/crash_catcher_start.dart',
    ).readAsStringSync();
    expect(
      start,
      contains(
        "import 'package:movera/core/logging/sentry_start_app.dart'\n"
        '    deferred as sentry_app;',
      ),
    );
    expect(start, contains('await sentry_app.loadLibrary();'));
    final eager = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.contains('/logging/sentry_')) continue;
      final text = f.readAsStringSync();
      if (text.contains('package:sentry') ||
          RegExp(
            r"import 'package:movera/core/logging/sentry_(start|start_app|allow|scrub)\.dart';",
          ).hasMatch(text)) {
        eager.add(f.path);
      }
    }
    expect(eager, isEmpty);
  });
}
