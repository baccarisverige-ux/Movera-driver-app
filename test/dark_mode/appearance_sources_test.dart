import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/auth/phone_country_default.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// TestFlight build 123, owner (Sweden, 18:40 local, sunset about 15:00):
/// "when Auto mode is set it's not dark and now it's night". His decision:
/// Auto = light by day, dark after sunset. Auto must find a place to read
/// the sun at (live fix, saved start position, Home's own GPS fix, the
/// country or zone the phone already knows), turn at once when one first
/// arrives and when the app comes back; with nothing known at all, the
/// sun at a point taken from the phone's time zone (owner: always the real
/// sunset, never fixed hours, never the phone's setting).
void main() {
  const stockholm = GeoPoint(59.3293, 18.0686);
  // 18:40 in Stockholm, sunset about 14:50: night.
  final night = DateTime.utc(2026, 12, 30, 17, 40);
  // 13:00 in Stockholm: day.
  final day = DateTime.utc(2026, 12, 30, 12);
  // After Stockholm's sunset (about 13:50 UTC), before sunset at
  // longitude 0 (about 15:10 UTC).
  final betweenSunsets = DateTime.utc(2026, 12, 30, 14, 30);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppearance.resetForTest();
    DriverAppearance.enabledForTest = true;
    DriverAppearance.bootGround = (_) {};
    DriverStartPosition.clearMemory();
    StartCountryHints.reset();
  });
  tearDown(() {
    DriverAppearance.resetForTest();
    DriverStartPosition.clearMemory();
    DriverStartPosition.onMoved = null;
    StartCountryHints.reset();
  });

  /// Auto reads the sun where main.dart says: the known sources.
  void wireLikeMain() =>
      DriverAppearance.position = () => DriverAppearance.knownPosition();

  test('Auto at 17:40 UTC (18:40 in Stockholm) with a Stockholm position: '
      'dark', () {
    expect(
      DriverAppearance.themeModeFor(
        AppearanceMode.auto,
        now: night,
        position: stockholm,
      ),
      ThemeMode.dark,
    );
  });

  testWidgets('no precise position, but the phone is in Sweden (its '
      'region): still by the sun, dark at 18:40', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('sv', 'SE');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    wireLikeMain();
    DriverAppearance.refresh(now: night);
    expect(DriverAppearance.themeMode.value, ThemeMode.dark);
    DriverAppearance.refresh(now: day);
    expect(DriverAppearance.themeMode.value, ThemeMode.light);
  });

  testWidgets('nothing known at all: the sun at the time-zone point, '
      'never fixed hours, never the phone setting', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    // The phone in Stockholm's zone: UTC+1 in winter, +2 in summer.
    Duration stockholmZone(DateTime local) =>
        Duration(hours: local.month >= 4 && local.month <= 10 ? 2 : 1);
    final point = DriverAppearance.timeZonePoint(
      night,
      offsetAt: stockholmZone,
    );
    expect(point.longitude, 15, reason: '15 degrees an hour, summer hour off');
    expect(point.latitude, closeTo(59.33, .01), reason: 'Sweden by default');
    ThemeMode at(DateTime when) => DriverAppearance.themeModeFor(
      AppearanceMode.auto,
      now: when,
      position: DriverAppearance.timeZonePoint(when, offsetAt: stockholmZone),
    );
    expect(at(night), ThemeMode.dark);
    expect(at(DateTime.utc(2026, 12, 30, 10, 30)), ThemeMode.light);
    // In summer the same zone (+2) still gives 15 degrees.
    expect(
      DriverAppearance.timeZonePoint(
        DateTime.utc(2026, 7, 1, 12),
        offsetAt: stockholmZone,
      ).longitude,
      15,
    );
    // No position given at all: Auto still never answers "the phone".
    for (final hour in [0, 6, 10, 14, 18, 22]) {
      expect(
        DriverAppearance.themeModeFor(
          AppearanceMode.auto,
          now: DateTime.utc(2026, 12, 30, hour),
        ),
        isNot(ThemeMode.system),
      );
    }
  });

  testWidgets('a saved start position that arrives later turns the app at '
      'once, and the live services keep their own listener', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    var liveTold = 0;
    DriverStartPosition.onMoved = () => liveTold++;
    // 14:30 UTC: night in Stockholm, still day at this test's time-zone
    // point (UTC: longitude 0).
    DriverAppearance.clock = () => betweenSunsets;
    wireLikeMain();
    await DriverAppearance.start();
    expect(DriverAppearance.themeMode.value, ThemeMode.light);

    await DriverStartPosition.save(stockholm);
    expect(DriverAppearance.themeMode.value, ThemeMode.dark, reason: 'at once');
    expect(liveTold, 1, reason: 'not stolen from the live services');
    DriverAppearance.resetForTest(); // the minute timer
  });

  testWidgets("Home's own GPS fix turns the app at once", (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    DriverAppearance.clock = () => betweenSunsets;
    wireLikeMain();
    await DriverAppearance.start();
    expect(DriverAppearance.themeMode.value, ThemeMode.light);
    DriverAppearance.noteHomeFix(stockholm);
    expect(DriverAppearance.knownPosition(), stockholm);
    expect(DriverAppearance.themeMode.value, ThemeMode.dark);
    DriverAppearance.resetForTest(); // the minute timer
  });

  testWidgets('coming back from the background re-checks at once', (t) async {
    await DriverStartPosition.save(stockholm);
    DriverAppearance.clock = () => day;
    wireLikeMain();
    await DriverAppearance.start();
    expect(DriverAppearance.themeMode.value, ThemeMode.light);
    // The phone sat in a pocket past sunset (no minute timer there).
    DriverAppearance.clock = () => night;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(DriverAppearance.themeMode.value, ThemeMode.dark);
    DriverAppearance.resetForTest(); // the minute timer
  });

  testWidgets('the order: live fix, then the saved position, then Home', (
    t,
  ) async {
    const paris = GeoPoint(48.8566, 2.3522);
    const tunis = GeoPoint(36.8065, 10.1815);
    DriverAppearance.noteHomeFix(tunis);
    expect(DriverAppearance.knownPosition(), tunis);
    await DriverStartPosition.save(paris);
    expect(DriverAppearance.knownPosition(), paris);
    expect(DriverAppearance.knownPosition(live: stockholm), stockholm);
  });

  testWidgets("Home tells its fix through DriverStartPosition.seen: Auto "
      'turns, nothing is kept there or saved', (t) async {
    DriverAppearance.clock = () => betweenSunsets;
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    wireLikeMain();
    await DriverAppearance.start();
    expect(DriverAppearance.themeMode.value, ThemeMode.light);
    DriverStartPosition.seen(stockholm);
    expect(DriverAppearance.themeMode.value, ThemeMode.dark);
    expect(DriverStartPosition.cached, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(DriverStartPosition.key), isNull);
    DriverAppearance.resetForTest(); // the minute timer
  });
}
