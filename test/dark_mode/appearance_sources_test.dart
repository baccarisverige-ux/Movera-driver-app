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
/// arrives and when the app comes back; only with nothing known at all
/// the phone's clock decides (PROPOSAL: dark 18:00 to 07:00).
void main() {
  const stockholm = GeoPoint(59.3293, 18.0686);
  // 18:40 in Stockholm, sunset about 14:50: night.
  final night = DateTime.utc(2026, 12, 30, 17, 40);
  // 13:00 in Stockholm: day.
  final day = DateTime.utc(2026, 12, 30, 12);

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

  testWidgets('nothing known at all: the phone clock decides, dark from '
      '18:00 to 07:00 local (PROPOSAL), never the phone setting', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    expect(DriverAppearance.knownPosition(), isNull);
    ThemeMode at(int hour, [int minute = 0]) => DriverAppearance.themeModeFor(
      AppearanceMode.auto,
      now: DateTime(2026, 12, 30, hour, minute),
    );
    expect(at(18), ThemeMode.dark);
    expect(at(23, 59), ThemeMode.dark);
    expect(at(6, 59), ThemeMode.dark);
    expect(at(7), ThemeMode.light);
    expect(at(17, 59), ThemeMode.light);
  });

  testWidgets('a saved start position that arrives later turns the app at '
      'once, and the live services keep their own listener', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    var liveTold = 0;
    DriverStartPosition.onMoved = () => liveTold++;
    // 17:40 by the phone clock: before 18:00, the fallback says light.
    DriverAppearance.clock = () => DateTime(2026, 12, 30, 17, 40);
    wireLikeMain();
    await DriverAppearance.start();
    expect(DriverAppearance.themeMode.value, ThemeMode.light);

    // The clock is in UTC here, so this is 18:40 in Stockholm.
    DriverAppearance.clock = () => night;
    await DriverStartPosition.save(stockholm);
    expect(DriverAppearance.themeMode.value, ThemeMode.dark, reason: 'at once');
    expect(liveTold, 1, reason: 'not stolen from the live services');
    DriverAppearance.resetForTest(); // the minute timer
  });

  testWidgets("Home's own GPS fix turns the app at once", (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    DriverAppearance.clock = () => DateTime(2026, 12, 30, 17, 40);
    wireLikeMain();
    await DriverAppearance.start();
    expect(DriverAppearance.themeMode.value, ThemeMode.light);
    DriverAppearance.clock = () => night;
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
}
