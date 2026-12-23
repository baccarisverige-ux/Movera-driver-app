import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/logging/sentry_extras.dart' show appOnScreen;

/// Owner 2026-12-23 (ANSWERS 19:25, item 4): a page that could not read
/// the server because the phone had no connection fills by itself when the
/// connection is back, without a tap. It tries again after 10 s, 20 s, then
/// every 30 s, only while the page is open and the app on screen (hidden,
/// it waits and tries once when the app comes back: battery and data); any
/// other failure (a refusal, the server's own fault) waits for the driver's
/// Retry, as before.
mixin ComesBackOnline<T extends StatefulWidget> on State<T> {
  Timer? _offlineRetry;
  int _offlineTries = 0;
  AppLifecycleListener? _offlineResume;

  /// After a failed read: [reload] again later when [error] says the call
  /// never reached Movera.
  void retryWhenOffline(Object? error, VoidCallback reload) {
    _offlineRetry?.cancel();
    if (error is! ApiError || !error.neverReachedServer) {
      _offlineTries = 0;
      return;
    }
    _offlineTries++;
    final wait = Duration(seconds: min(30, 10 * _offlineTries));
    _offlineRetry = Timer(wait, () {
      if (!mounted) return;
      if (appOnScreen()) {
        reload();
        return;
      }
      _offlineResume ??= AppLifecycleListener(
        onResume: () {
          _offlineResume?.dispose();
          _offlineResume = null;
          if (mounted) reload();
        },
      );
    });
  }

  /// The read worked: no more tries.
  void backOnline() {
    _offlineRetry?.cancel();
    _offlineRetry = null;
    _offlineTries = 0;
    _offlineResume?.dispose();
    _offlineResume = null;
  }

  @override
  void dispose() {
    _offlineRetry?.cancel();
    _offlineResume?.dispose();
    super.dispose();
  }
}
