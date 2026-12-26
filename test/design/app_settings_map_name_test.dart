import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// A2-2 (owner, 26 Dec 21:15 local; approved picture
/// plan/pictures/driver-turns/mock-settings-map-name-1.png): the map's name,
/// very small (8 pt) and light grey, is the last line of App settings, and
/// the same words in every language.
const _words = '© OpenStreetMap contributors';

void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(DriverLanguage.resetForTest);

  testWidgets('the last line, very small and light grey', (t) async {
    await pumpDesignPage(t, const Settings());
    final line = find.text(_words);
    expect(line, findsOneWidget);
    final text = t.widget<Text>(line);
    final style = DefaultTextStyle.of(t.element(line)).style.merge(text.style);
    expect(style.fontSize, 8);
    expect(style.color, const Color(0xFFA3A8B1));
    expect(
      t.getTopLeft(line).dy,
      greaterThan(t.getTopLeft(find.text('Safety')).dy),
    );
    // At the bottom of the page, above the phone's edge (34).
    expect(t.getBottomLeft(line).dy, greaterThan(852 - 34 - 40));
    expect(t.getBottomLeft(line).dy, lessThanOrEqualTo(852 - 34));
    expect(t.getCenter(line).dx, closeTo(393 / 2, 1));
  });

  for (final code in const ['sv', 'fr']) {
    testWidgets('the same words in $code', (t) async {
      DriverLanguage.current.value = code;
      await pumpDesignPage(t, const Settings());
      expect(find.text(_words), findsOneWidget);
    });
  }
}
