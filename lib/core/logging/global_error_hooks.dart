import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movera/core/logging/driver_log.dart';

/// Routes framework and uncaught asynchronous errors into [DriverLog], so a
/// future crash-reporting sink sees them. Previous handlers keep running.
void installGlobalErrorHooks() {
  final previousFlutter = FlutterError.onError;
  FlutterError.onError = (details) {
    DriverLog.crash(
      'Flutter framework error',
      details.exception,
      details.stack,
    );
    previousFlutter?.call(details);
  };
  final previousPlatform = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    DriverLog.crash('Uncaught async error', error, stack);
    return previousPlatform?.call(error, stack) ?? true;
  };
}

/// L-WEB-UNCAUGHT-ASYNC, driver (medium, 2026-12-24): on the web an async
/// error that nobody catches does not reach
/// `PlatformDispatcher.instance.onError`; the root zone throws it to the
/// browser (an "Error" with no text) and [DriverLog.crash] never sees it.
/// On the web the whole start (the binding, runApp and all they schedule)
/// therefore runs in one guarded zone that hands such errors to onError,
/// which [installGlobalErrorHooks] sets, and then to the browser as before
/// (once each). One zone for the binding and
/// runApp: no "Zone mismatch". On a phone onError already gets them: the
/// start runs in the caller's zone, as before. [web] is for tests.
Future<void> runStartZone(Future<void> Function() start, {bool web = kIsWeb}) {
  if (!web) return start();
  return runZoned(
    start,
    zoneSpecification: ZoneSpecification(
      handleUncaughtError: (self, parent, zone, error, stack) {
        // Once to DriverLog.crash (onError, set by installGlobalErrorHooks)
        // ...
        PlatformDispatcher.instance.onError?.call(error, stack);
        // ... and once on to the browser, as before: the release checks find
        // these errors by the page's error event.
        parent.handleUncaughtError(zone, error, stack);
      },
    ),
  );
}
