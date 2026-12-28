import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/settings/navigation_app.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/presentation/driver/settings/trip_settings.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Trip settings in the new design (approved picture wtset1): the same
/// choice of navigation app (kept), the same Ride preferences page.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the picture (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(t, const TripSettings());
    expect(find.text('Navigation app'), findsOneWidget);
    await designShot(t, key, 'wtset1-built');
  });

  testWidgets('a tap on Waze chooses it; Ride preferences opens', (t) async {
    await pumpDesignPage(t, const TripSettings());
    await t.tap(find.byKey(const ValueKey('trip-settings-waze')));
    await t.pump(const Duration(milliseconds: 400));
    expect(NavigationAppSetting.current.value, NavigationApp.waze);
    expect(
      t
          .widget<MoveraCheckRow>(
            find.descendant(
              of: find.byKey(const ValueKey('trip-settings-waze')),
              matching: find.byType(MoveraCheckRow),
            ),
          )
          .selected,
      isTrue,
    );
    await t.tap(find.text('Ride preferences'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(Preferences), findsOneWidget);
    t.takeException();
  });
}
