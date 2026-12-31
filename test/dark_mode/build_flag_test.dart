import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark mode S9 (B2): the REAL build flag, nothing faked. Run twice:
///   flutter test test/dark_mode/build_flag_test.dart
///     -> the default build: no Auto / Light / Dark row, always light;
///   flutter test test/dark_mode/build_flag_test.dart \
///     --dart-define=MOVERA_DARK_MODE=true
///     -> the row on Settings, Auto by default.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppearance.resetForTest();
    DriverAppearance.enabledForTest = null;
  });
  tearDown(DriverAppearance.resetForTest);

  const built = bool.fromEnvironment('MOVERA_DARK_MODE');

  test('the app reads the build flag as built', () {
    expect(DriverAppearance.switchEnabled, built);
    expect(DriverAppearance.isOn, built);
  });

  testWidgets(
    built
        ? 'built with MOVERA_DARK_MODE=true: the row shows, Auto by default'
        : 'default build: no dark mode row, the app stays light',
    (t) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Settings(),
        ),
      );
      await t.pumpAndSettle();
      final row = find.byKey(const ValueKey('settings-dark-mode'));
      if (built) {
        expect(row, findsOneWidget);
        expect(find.text('Auto'), findsOneWidget);
      } else {
        expect(row, findsNothing);
        expect(find.text('Auto'), findsNothing);
        // The driver's pick is Dark: still light while the flag is off.
        DriverAppearance.mode.value = AppearanceMode.dark;
        DriverAppearance.refresh();
        expect(DriverAppearance.themeMode.value, ThemeMode.light);
      }
    },
  );
}
