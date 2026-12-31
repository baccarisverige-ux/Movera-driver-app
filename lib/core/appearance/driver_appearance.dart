import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/appearance/boot_ground_stub.dart'
    if (dart.library.js_interop) 'package:movera/core/appearance/boot_ground_web.dart'
    as boot_ground;
import 'package:movera/core/appearance/sun_times.dart';
import 'package:movera/core/auth/phone_country_default.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_start_centre.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/settings/settings_repository.dart';

/// The driver's pick in the menu (owner 2026-12-30): Auto is the default.
enum AppearanceMode { auto, light, dark }

/// Dark mode S1: the mode Auto / Light / Dark, kept on this phone only
/// (Rule 0: no contract field, no server route, no admin setting).
///
/// The whole thing sits behind the build flag MOVERA_DARK_MODE (off by
/// default in the code; the owner's answer 2026-12-31 "iOS and android":
/// the iOS and Android driver builds set it on, the web stays light, see
/// docs/dark-mode/README.md): with it off the app is
/// ALWAYS light, whatever is saved and whatever the time, and the switch
/// row is not shown.
abstract final class DriverAppearance {
  /// `--dart-define=MOVERA_DARK_MODE=true`. On in every iOS and Android
  /// driver build, off on the web (owner 2026-12-31 "iOS and android").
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

  /// The position Auto reads the sun at: main.dart sets it to
  /// [knownPosition] with the live reporter's fix.
  static GeoPoint? Function() position = () => null;

  /// The clock Auto reads. Tests replace it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// The position Auto reads the sun at (TestFlight 123), the first known
  /// of: the live reporter's fix ([live], passed by main.dart), the start
  /// position of this run ([DriverStartPosition.cached]), Home's own GPS
  /// fix ([noteHomeFix]), the last of these three seen in this run (a fix
  /// lost later never sends Auto back), then the centre of the zone or
  /// country the phone already knows ([coarsePosition], enough for sunset
  /// within about half an hour), and last the point of the phone's time
  /// zone ([timeZonePoint]). Never null: Auto always follows the real sun
  /// (owner, 30 Dec). Memory only: nothing new is saved, no permission.
  static GeoPoint knownPosition({GeoPoint? live}) {
    final precise =
        _valid(live) ?? _valid(DriverStartPosition.cached) ?? _valid(_homeFix);
    if (precise != null) _last = precise;
    return _last ?? coarsePosition() ?? timeZonePoint(clock());
  }

  static GeoPoint? _last;

  static GeoPoint? _valid(GeoPoint? point) =>
      point != null && point.isValid ? point : null;

  /// The centre of the driver's last working zone, else of the country the
  /// phone knows (the zone's, the last fix's, else the phone's region),
  /// only for a country Movera has a centre for. Null otherwise: no city
  /// is made up for the sun.
  static GeoPoint? coarsePosition() {
    final zone = StartCountryHints.zoneCentre;
    if (zone != null && zone.isValid) return zone;
    for (final iso in [
      StartCountryHints.zoneCountry,
      StartCountryHints.fixCountry,
      deviceRegion(),
    ]) {
      final centre = DriverStartCentre.countries[iso?.toUpperCase()];
      if (centre != null) return centre;
    }
    return null;
  }

  /// The last source, when nothing else is known (TestFlight 123, owner:
  /// "the real sunset"): a point from the phone's time zone. The app has no
  /// time-zone NAME (no package for it), only the UTC offset, so this is
  /// the offset kind: longitude = 15 degrees per hour of the zone's
  /// STANDARD offset (the smaller of January's and July's, so the summer
  /// hour is taken off), latitude = the centre of the app's default country
  /// (Sweden unless the phone says France or Tunisia).
  ///
  /// How far off: sunset moves 4 minutes per degree of longitude. In the
  /// Central European zone (UTC+1, longitude 15): Stockholm (18.1) about
  /// 12 minutes, Tunis (10.2) about 19 minutes, Paris (2.4) about 50
  /// minutes; the latitude adds more far from the default country. Used
  /// only with no fix and no country or zone hint at all.
  static GeoPoint timeZonePoint(
    DateTime now, {
    Duration Function(DateTime local)? offsetAt,
  }) {
    final offset = offsetAt ?? (DateTime local) => local.timeZoneOffset;
    final year = now.toLocal().year;
    final january = offset(DateTime(year));
    final july = offset(DateTime(year, 7));
    final standard = january < july ? january : july;
    final longitude = (standard.inMinutes / 60 * 15).clamp(-180.0, 180.0);
    final country =
        DriverStartCentre.countries[defaultPhoneCountry().iso] ??
        DriverStartCentre.stockholm;
    return GeoPoint(country.latitude, longitude);
  }

  /// main.dart, before runApp: the pick restored and Auto decided with the
  /// best source known at once (the saved start position read from the
  /// phone, short wait; else the hints; else the time zone), so a night
  /// start is dark from its first frame (TestFlight 123).
  static Future<void> boot({GeoPoint? Function()? live}) async {
    position = () => knownPosition(live: live?.call());
    try {
      await DriverStartPosition.load().timeout(
        const Duration(milliseconds: 800),
      );
    } catch (_) {
      // No saved position in time: the hints or the time zone decide.
    }
    try {
      await start().timeout(const Duration(seconds: 2));
    } catch (_) {
      // The pick did not load in time: Auto, still by the sun.
      refresh();
    }
  }

  static GeoPoint? _homeFix;

  /// Home's own GPS fix (memory only, never saved): Auto can read the sun
  /// before the driver goes online. Turns the app at once when it changes
  /// the look.
  static void noteHomeFix(GeoPoint point) {
    if (!point.isValid) return;
    _homeFix = point;
    _recheck();
  }

  /// Works the look out again, and only when it changes applies it (a
  /// position that first becomes known, the app coming back).
  static void _recheck() {
    if (!isOn) return;
    final next = themeModeFor(mode.value, now: clock(), position: position());
    if (next != themeMode.value) refresh();
  }

  /// The ThemeMode for [pick] at [now]. Auto: dark from sunset to sunrise at
  /// [position], else at the time-zone point ([timeZonePoint]); never the
  /// phone's own setting (TestFlight 123, owner: the real sunset).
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
        final where = position != null && position.isValid
            ? position
            : timeZonePoint(now);
        return SunTimes.isDark(now, where) ? ThemeMode.dark : ThemeMode.light;
    }
  }

  /// Works [themeMode] out again (a pick, a new minute, a new position).
  static void refresh({DateTime? now, GeoPoint? position}) {
    themeMode.value = themeModeFor(
      mode.value,
      now: now ?? clock(),
      position: position ?? DriverAppearance.position(),
    );
    // G7: the web loading page starts in this look next time; TestFlight
    // 124: so does the phone's start screen (phones: only with the flag on).
    bootGround(switch (themeMode.value) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    });
  }

  /// The dark-mode flag is off: the phone's start screen follows the phone,
  /// as in every build before dark mode (no saved look is left for it).
  static void bootOff() => boot_ground.forgetBootGround();

  /// TestFlight 124 (phones): the moment and the place Auto reads, the same
  /// as [refresh] and [themeModeFor] (for the saved next switch moments).
  static DateTime autoNow() => clock();
  static GeoPoint autoWhere(DateTime now) {
    final where = position();
    return where != null && where.isValid ? where : timeZonePoint(now);
  }

  /// The boot trace (phones): main() starts, and is about to call runApp.
  static void markBootStart() => boot_ground.markBootStart();
  static void traceBootDone() => boot_ground.traceBootDone();

  /// Where the look is remembered for the web loading page. Tests replace
  /// it.
  @visibleForTesting
  static void Function(String look) bootGround = boot_ground.rememberBootGround;

  static Timer? _ticker;
  static AppLifecycleListener? _lifecycle;

  /// main.dart: loads the pick and, only with the flag on, checks the sun
  /// once a minute so Auto turns at sunset while the app is open.
  static Future<void> start() async {
    if (!isOn) return;
    await restore();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
    // TestFlight 123: a position that first becomes known turns the app at
    // once (a second listener: the live services keep onMoved), and so
    // does coming back (the minute timer does not run in the background).
    DriverStartPosition.removeMovedListener(_recheck);
    DriverStartPosition.addMovedListener(_recheck);
    DriverStartPosition.removeSeenListener(noteHomeFix);
    DriverStartPosition.addSeenListener(noteHomeFix);
    _lifecycle?.dispose();
    _lifecycle = AppLifecycleListener(onResume: refresh);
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
    _lifecycle?.dispose();
    _lifecycle = null;
    DriverStartPosition.removeMovedListener(_recheck);
    DriverStartPosition.removeSeenListener(noteHomeFix);
    _homeFix = null;
    _last = null;
    mode.value = AppearanceMode.auto;
    themeMode.value = ThemeMode.light;
    position = () => null;
    clock = DateTime.now;
    enabledForTest = null;
    bootGround = boot_ground.rememberBootGround;
  }
}
