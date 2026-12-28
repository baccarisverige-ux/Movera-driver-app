import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// The Safety sheets in the new design (approved picture wsaf1, opened
/// from App settings): Safety tools with Call 112 and Safety preferences;
/// Safety preferences with its fixed switches.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the two pictures (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(t, const Settings());
    await t.tap(find.text('Safety'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('safety-call-112')), findsOneWidget);
    await designShot(t, key, 'wsaf1-built-tools');
    await t.tap(find.byKey(const ValueKey('safety-preferences')));
    await t.pumpAndSettle();
    final ride = find.byKey(const ValueKey('ride-check-preference'));
    expect(
      t
          .widget<MoveraSwitch>(
            find.descendant(of: ride, matching: find.byType(MoveraSwitch)),
          )
          .value,
      isTrue,
    );
    await designShot(t, key, 'wsaf1-built-preferences');
  });

  testWidgets('the X closes each sheet; the switches cannot be changed', (
    t,
  ) async {
    await pumpDesignPage(t, const Settings());
    await t.tap(find.text('Safety'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('safety-preferences')));
    await t.pumpAndSettle();
    for (final s in t.widgetList<MoveraSwitch>(find.byType(MoveraSwitch))) {
      expect(s.onChanged, isNull);
    }
    // PIN and Ride check; automatic trip sharing is not built, so not shown.
    expect(find.byType(MoveraSwitch), findsNWidgets(2));
    await t.tap(find.byTooltip('Close').last);
    await t.pumpAndSettle();
    expect(find.text('Safety preferences'), findsOneWidget);
    await t.tap(find.byTooltip('Close').last);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('safety-call-112')), findsNothing);
  });
}
