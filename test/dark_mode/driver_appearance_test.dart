import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark mode S1: the mode Auto / Light / Dark, kept on the phone only.
void main() {
  const stockholm = GeoPoint(59.3293, 18.0686);
  final noon = DateTime.utc(2026, 12, 21, 11);
  final evening = DateTime.utc(2026, 12, 21, 18);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppearance.resetForTest();
  });

  test('Auto is the default', () {
    expect(DriverAppearance.mode.value, AppearanceMode.auto);
  });

  test('Auto follows the sun where there is a position', () {
    ThemeMode at(DateTime t) => DriverAppearance.themeModeFor(
      AppearanceMode.auto,
      now: t,
      position: stockholm,
      enabled: true,
    );
    expect(at(noon), ThemeMode.light);
    expect(at(evening), ThemeMode.dark);
  });

  test('Auto without any position: the sun at the time-zone point '
      '(TestFlight 123), no longer the phone setting', () {
    ThemeMode at(DateTime t) => DriverAppearance.themeModeFor(
      AppearanceMode.auto,
      now: t,
      enabled: true,
    );
    expect(at(evening), ThemeMode.dark);
    expect(at(noon), ThemeMode.light);
  });

  test('Light and Dark win over the sun', () {
    expect(
      DriverAppearance.themeModeFor(
        AppearanceMode.light,
        now: evening,
        position: stockholm,
        enabled: true,
      ),
      ThemeMode.light,
    );
    expect(
      DriverAppearance.themeModeFor(
        AppearanceMode.dark,
        now: noon,
        position: stockholm,
        enabled: true,
      ),
      ThemeMode.dark,
    );
  });

  test('build flag off: always light, whatever is saved or the time', () {
    for (final m in AppearanceMode.values) {
      expect(
        DriverAppearance.themeModeFor(
          m,
          now: evening,
          position: stockholm,
          enabled: false,
        ),
        ThemeMode.light,
      );
    }
    // The real build has the flag off by default.
    expect(DriverAppearance.switchEnabled, false);
    DriverAppearance.refresh(now: evening, position: stockholm);
    expect(DriverAppearance.themeMode.value, ThemeMode.light);
  });

  test('a pick is saved on the phone and restored; junk falls back', () async {
    await DriverAppearance.choose(AppearanceMode.dark);
    DriverAppearance.resetForTest();
    expect(await DriverAppearance.restore(), AppearanceMode.dark);
    await SettingsRepository().save(DriverAppearance.section, {
      DriverAppearance.key: 'purple',
    });
    expect(await DriverAppearance.restore(), AppearanceMode.auto);
  });
}
