@TestOn('browser')
library;

import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/logging/global_error_hooks.dart';

/// Medium (driver twin of the rider's L-WEB-UNCAUGHT-ASYNC, report E
/// 2026-12-24): on the web an async error that nobody catches must still
/// reach DriverLog.crash. installGlobalErrorHooks sets
/// `PlatformDispatcher.instance.onError`, but on the web an error raised
/// outside a guarded zone is thrown to the browser (an "Error" with no
/// text) and onError is never called. The start ([runStartZone], which
/// main runs in) now hands such errors to onError.
/// Run: flutter test --platform chrome test/core/web_uncaught_async_error_test.dart
void main() {
  test(
    'an uncaught async error in the start reaches onError on the web',
    () async {
      final seen = <Object>[];
      final before = PlatformDispatcher.instance.onError;
      installGlobalErrorHooks();
      final hooks = PlatformDispatcher.instance.onError!;
      PlatformDispatcher.instance.onError = (error, stack) {
        seen.add(error);
        return hooks(error, stack);
      };
      addTearDown(() => PlatformDispatcher.instance.onError = before);
      // As the app's start: its own async work, nobody awaits the error.
      Zone.root.run(() {
        unawaited(
          runStartZone(() async {
            Future<void>.delayed(
              Duration.zero,
              () => throw StateError('probe'),
            );
          }),
        );
      });
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(seen, [isA<StateError>()]);
    },
  );
}
