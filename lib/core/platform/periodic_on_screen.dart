import 'dart:async';

import 'package:movera/core/logging/sentry_extras.dart' show appOnScreen;

/// Owner 2026-12-23 (ANSWERS 19:28, item 6, battery and data): a timer whose
/// [tick] runs only while the app is on screen. For reads that are made again
/// anyway when the app comes back (a resume listener): hidden, they cost
/// battery and data and show nothing.
Timer periodicOnScreen(
  Duration every,
  void Function() tick, {
  bool Function() onScreen = appOnScreen,
}) => Timer.periodic(every, (_) {
  if (onScreen()) tick();
});
