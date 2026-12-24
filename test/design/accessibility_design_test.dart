import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Accessibility in the new design (approved picture wacc1): the same
/// Hearing dialog, the same two switches, saved the same way.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the picture (393 x 852, en, the live build)', (t) async {
    // The approved picture is the live build's: its sentence, not demo's.
    final previous = DriverRuntimeConfig.current;
    addTearDown(() => DriverRuntimeConfig.current = previous);
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      authRequired: true,
    );
    final key = await pumpDesignPage(t, const Accessibility());
    expect(find.text('Hearing'), findsOneWidget);
    expect(
      t.widget<MoveraNotice>(find.byType(MoveraNotice)).text,
      'These preferences are saved on this phone.',
    );
    await designShot(t, key, 'wacc1-built');
  });

  testWidgets('a tap on Flash saves it; Hearing opens its dialog', (t) async {
    await pumpDesignPage(t, const Accessibility());
    await t.tap(find.byType(MoveraSwitch).first);
    await t.pump(const Duration(milliseconds: 400));
    expect(
      t.widget<MoveraSwitch>(find.byType(MoveraSwitch).first).value,
      isTrue,
    );
    final saved = await t.runAsync(
      () => SettingsRepository().read('accessibility'),
    );
    expect(saved?['flash'], isTrue);
    await t.tap(find.text('Hearing'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
