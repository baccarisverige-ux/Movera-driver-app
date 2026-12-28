import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/presentation/driver/pin%20verification/pin_verification.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/presentation/driver/settings/trip_settings.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// App settings in the new design (approved picture wset3): the same rows,
/// in the same order, opening the same pages; the language sheet still picks
/// and saves. The picture is written beside wset3 (DESIGN_SHOTS).
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(DriverLanguage.resetForTest);

  testWidgets('the picture (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(t, const Settings());
    expect(find.byType(MoveraPage), findsOneWidget);
    expect(find.text('App settings'), findsOneWidget);
    await designShot(t, key, 'wset3-built');
  });

  testWidgets('the rows in the order of the picture', (t) async {
    await pumpDesignPage(t, const Settings());
    final titles = [
      'Sound & voice',
      'Trip settings',
      'Dark mode',
      'Language',
      'Accessibility',
      'PIN verification',
      'Emergency contacts',
      'Safety',
    ];
    double? last;
    for (final title in titles) {
      final y = t.getTopLeft(find.text(title)).dy;
      if (last != null) expect(y, greaterThan(last), reason: title);
      last = y;
    }
  });

  for (final (row, page) in [
    ('Sound & voice', SoundAndVoice),
    ('Trip settings', TripSettings),
    ('Accessibility', Accessibility),
    ('PIN verification', PinVerification),
    ('Emergency contacts', EmergencyContactsScreen),
  ]) {
    testWidgets('$row opens the same page as before', (t) async {
      await pumpDesignPage(t, const Settings());
      await t.tap(find.text(row));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(page), findsOneWidget);
      t.takeException();
    });
  }

  testWidgets('Dark mode is not a button; Language shows the language and '
      'its sheet picks and saves', (t) async {
    await pumpDesignPage(t, const Settings());
    final dark = find.ancestor(
      of: find.text('Dark mode'),
      matching: find.byType(MoveraRow),
    );
    expect(t.widget<MoveraRow>(dark.first).onTap, isNull);
    expect(find.textContaining('English'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('settings-language')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(MoveraSheet), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('settings-language-sv')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(DriverLanguage.current.value, 'sv');
  });
}
