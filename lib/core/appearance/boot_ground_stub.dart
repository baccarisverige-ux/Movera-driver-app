import 'dart:async';

import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// TestFlight 124 (owner: "when close and reopen its black but for less
/// than second its white"): phones remember the look the app shows (`dark`
/// or `light`) for the next start. iOS (AppDelegate.swift) and Android
/// (MainActivity.kt, MoveraBootLook.kt) read it before the window shows, so
/// the start screen until Flutter's first frame is drawn in it. Stored by
/// shared_preferences as `flutter.movera.bootLook` (UserDefaults on iOS,
/// the FlutterSharedPreferences file on Android). Written only when it
/// changes, and only with the dark-mode flag on.
const String bootLookKey = 'movera.bootLook';

/// The next two moments Auto turns the look (epoch ms, as text), so the
/// phone can show "the color of the mode in that moment" at the next start
/// (owner, TestFlight 124). Only for Auto; none for a Light or Dark pick.
const String bootSwitchKeys = 'movera.bootLookSwitch';
const String bootSwitch1Key = '${bootSwitchKeys}1';
const String bootSwitch2Key = '${bootSwitchKeys}2';

void rememberBootGround(String look) {
  // The dark-mode flag off: nothing is written (main() takes the saved
  // look away), the start screen follows the phone.
  if (!DriverAppearance.isOn) return;
  final word = look == 'dark' ? 'dark' : 'light';
  unawaited(_write(word));
}

Future<void> _write(String word) async {
  try {
    final store = await SharedPreferences.getInstance();
    if (store.getString(bootLookKey) != word) {
      await store.setString(bootLookKey, word);
    }
  } catch (_) {
    // No storage: the start screen follows the phone, as before.
  }
}

/// The dark-mode flag is off: the saved look goes, the start screen follows
/// the phone as in every build before dark mode.
void forgetBootGround() {
  unawaited(_forget());
}

Future<void> _forget() async {
  try {
    final store = await SharedPreferences.getInstance();
    if (store.containsKey(bootLookKey)) await store.remove(bootLookKey);
  } catch (_) {
    // Nothing to take away.
  }
}

final Stopwatch _boot = Stopwatch();

/// main() starts: the boot trace's clock.
void markBootStart() {
  _boot
    ..reset()
    ..start();
}

/// main() is about to call runApp: one trace line with the milliseconds
/// spent before it (no position, nothing personal).
void traceBootDone() {
  TraceLog.instance.record('app', 'start', {
    'kind': 'boot',
    'ms': _boot.elapsedMilliseconds,
  });
}
