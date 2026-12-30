import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/appearance/boot_ground_stub.dart'
    if (dart.library.js_interop) 'package:movera/core/appearance/boot_ground_web.dart';
import 'package:movera/core/appearance/sun_times.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/settings/settings_repository.dart';

/// The driver's pick in the menu (owner 2026-12-30): Auto is the default.
enum AppearanceMode { auto, light, dark }

/// Dark mode S1: the mode Auto / Light / Dark, kept on this phone only
/// (Rule 0: no contract field, no server route, no admin setting).
///
/// Until the owner's yes (plan step S9) the whole thing sits behind the
/// build flag MOVERA_DARK_MODE (off by default): with it off the app is
/// ALWAYS light, whatever is saved and whatever the time, and the switch
/// row is not shown.
abstract final class DriverAppearance {
  /// `--dart-define=MOVERA_DARK_MODE=true`. Off in every release build.
  static const bool switchEnabled = bool.fromEnvironment('MOVERA_DARK_MODE');

  /// Tests only: the flag as if built on or off.
  @visibleForTesting
  static bool? enabledForTest;

  /// The flag. Tests may pretend it is on or off ([enabledForTest]); that
  /// is read inside an assert, so a release build sees only the constant
  /// flag and drops all dark mode code while it is off (web size).
  static bool get isOn {
    var on = switchEnabled;
    assert(() {
      on = enabledForTest ?? switchEnabled;
      return true;
    }());
    return on;
  }

  static const String section = 'appearance';
  static const String key = 'mode';

  /// The driver's pick (Auto until they choose).
  static final ValueNotifier<AppearanceMode> mode =
      ValueNotifier<AppearanceMode>(AppearanceMode.auto);

  /// What MaterialApp uses now. Light while the flag is off.
  static final ValueNotifier<ThemeMode> themeMode = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

  /// The position Auto reads the sun at: the one the app already has (set
  /// by main.dart from the live location reporter). Nothing new is saved
  /// and no permission is asked for this.
  static GeoPoint? Function() position = () => null;

  /// The clock Auto reads. Tests replace it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// The position Auto reads the sun at, from the sources the app has.
  /// main.dart passes the live reporter's fix as [live].
  static GeoPoint? knownPosition({GeoPoint? live}) =>
      live ?? DriverStartPosition.cached;

  /// Home's own GPS fix (memory only).
  static void noteHomeFix(GeoPoint point) {}

  /// The ThemeMode for [pick] at [now]. Auto: dark from sunset to sunrise at
  /// [position]; without a position the phone's own setting
  /// ([ThemeMode.system]).
  static ThemeMode themeModeFor(
    AppearanceMode pick, {
    required DateTime now,
    GeoPoint? position,
    bool? enabled,
  }) {
    if (!(enabled ?? isOn)) return ThemeMode.light;
    switch (pick) {
      case AppearanceMode.light:
        return ThemeMode.light;
      case AppearanceMode.dark:
        return ThemeMode.dark;
      case AppearanceMode.auto:
        if (position == null || !position.isValid) return ThemeMode.system;
        return SunTimes.isDark(now, position)
            ? ThemeMode.dark
            : ThemeMode.light;
    }
  }

  /// Works [themeMode] out again (a pick, a new minute, a new position).
  static void refresh({DateTime? now, GeoPoint? position}) {
    themeMode.value = themeModeFor(
      mode.value,
      now: now ?? clock(),
      position: position ?? DriverAppearance.position(),
    );
    // G7: the web loading page starts in this look next time.
    bootGround(switch (themeMode.value) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    });
  }

  /// Where the look is remembered for the web loading page. Tests replace
  /// it.
  @visibleForTesting
  static void Function(String look) bootGround = rememberBootGround;

  static Timer? _ticker;

  /// main.dart: loads the pick and, only with the flag on, checks the sun
  /// once a minute so Auto turns at sunset while the app is open.
  static Future<void> start() async {
    if (!isOn) return;
    await restore();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
  }

  /// Loads the saved pick. A missing, unknown or unreadable value is Auto.
  static Future<AppearanceMode> restore([
    SettingsRepository? repository,
  ]) async {
    try {
      final saved = (await (repository ?? SettingsRepository()).read(
        section,
      ))[key];
      mode.value = AppearanceMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => AppearanceMode.auto,
      );
    } catch (_) {
      mode.value = AppearanceMode.auto;
    }
    refresh();
    return mode.value;
  }

  /// The driver picks [pick] in the menu: used now and saved on the phone.
  static Future<void> choose(
    AppearanceMode pick, [
    SettingsRepository? repository,
  ]) {
    mode.value = pick;
    refresh();
    return (repository ?? SettingsRepository()).save(section, {key: pick.name});
  }

  /// Tests: Auto, light, no position, no ticker.
  static void resetForTest() {
    _ticker?.cancel();
    _ticker = null;
    mode.value = AppearanceMode.auto;
    themeMode.value = ThemeMode.light;
    position = () => null;
    clock = DateTime.now;
    enabledForTest = null;
    bootGround = rememberBootGround;
  }
}
