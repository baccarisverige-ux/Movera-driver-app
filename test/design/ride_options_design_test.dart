import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/widgets/movera_page.dart';

import 'design_pages_harness.dart';

class _Settings extends SettingsRepository {
  final saves = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> read(String section) async => {};

  @override
  Future<void> save(String section, Map<String, dynamic> values) async =>
      saves.add(values);
}

/// Ride options in the new design (approved picture wpre4): a switch per
/// ride type that still saves by itself, with the same list as before.
void main() {
  setUpAll(loadDesignFonts);

  testWidgets('the picture (393 x 852, en); a switch saves the same list', (
    t,
  ) async {
    final settings = _Settings();
    final key = await pumpDesignPage(t, Preferences(repository: settings));
    await t.pumpAndSettle();
    await designShot(t, key, 'wpre4-built');
    // wpre4: the first ride type begins at 818 px.
    final rows = find.byKey(const ValueKey('ride-type-box-on'));
    expect(rows, findsNWidgets(6));
    expect(t.getCenter(rows.first).dy, closeTo((818 + 92) / 3.069, 2.5));
    expect(t.widget<MoveraSwitch>(rows.at(1)).label, 'Comfort');
    await t.tap(rows.at(1));
    await t.pumpAndSettle(const Duration(milliseconds: 400));
    expect(settings.saves.single['selected'], [
      true,
      false,
      true,
      true,
      true,
      true,
      true,
      true,
    ]);
    // Cash is always on: its switch does nothing.
    await t.tap(find.byKey(const ValueKey('preferences-cash-locked')));
    await t.pumpAndSettle(const Duration(milliseconds: 400));
    expect(settings.saves, hasLength(1));
  });
}
