import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dark mode S1: the App settings moon row. Flag off = exactly as before;
/// flag on = Auto / Light / Dark, saved on the phone.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppearance.resetForTest();
  });
  tearDown(DriverAppearance.resetForTest);

  Future<void> pump(WidgetTester t) async {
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
  }

  testWidgets('flag off (every release): the row as before, no picker', (
    t,
  ) async {
    await pump(t);
    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('Unavailable in demo'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-dark-mode')), findsNothing);
    await t.tap(find.text('Dark mode'));
    await t.pumpAndSettle();
    expect(find.text('Auto'), findsNothing);
    expect(DriverAppearance.themeMode.value, ThemeMode.light);
  });

  testWidgets('flag on: Auto by default, Dark picked, saved, theme dark', (
    t,
  ) async {
    DriverAppearance.enabledForTest = true;
    await pump(t);
    expect(find.byKey(const ValueKey('settings-dark-mode')), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Unavailable in demo'), findsNothing);
    await t.tap(find.text('Dark mode'));
    await t.pumpAndSettle();
    for (final m in ['auto', 'light', 'dark']) {
      expect(find.byKey(ValueKey('settings-dark-mode-$m')), findsOneWidget);
    }
    await t.tap(find.byKey(const ValueKey('settings-dark-mode-dark')));
    await t.pumpAndSettle();
    expect(DriverAppearance.mode.value, AppearanceMode.dark);
    expect(DriverAppearance.themeMode.value, ThemeMode.dark);
    expect(find.text('Dark'), findsOneWidget);
    DriverAppearance.mode.value = AppearanceMode.auto;
    expect(await DriverAppearance.restore(), AppearanceMode.dark);
  });
}
