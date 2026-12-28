import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/safety/sos_contacts_sms.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Two made-up contacts (no real name or number).
class _Two extends SettingsRepository {
  @override
  Future<Map<String, dynamic>> read(String section) async => {
    'rows': [
      {'name': 'Contact one', 'phone': '0700000001', 'relation': 'Family'},
      {'name': 'Contact two', 'phone': '0700000002', 'relation': 'Family'},
    ],
  };

  @override
  Future<void> save(String section, Map<String, dynamic> values) async {}
}

/// Emergency contacts in the new design (approved picture wemc1): the
/// same rows, calls and adding; Add trusted contact is a row.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => SosContactsSmsConfig.current = null);

  testWidgets('the picture (393 x 852, en)', (t) async {
    SosContactsSmsConfig.current = const SosContactsSmsConfig(
      on: true,
      connected: true,
    );
    final key = await pumpDesignPage(
      t,
      EmergencyContactsScreen(repository: _Two()),
    );
    expect(find.text('Emergency services — 112'), findsOneWidget);
    expect(find.text('Contact two'), findsOneWidget);
    await designShot(t, key, 'wemc1-built');
  });

  testWidgets('a call button dials that number; Add opens the form', (t) async {
    final dialled = <Uri>[];
    await pumpDesignPage(
      t,
      EmergencyContactsScreen(
        repository: _Two(),
        launchDialer: (uri) async {
          dialled.add(uri);
          return true;
        },
      ),
    );
    await t.tap(find.byTooltip('Call Contact one'));
    await t.pump(const Duration(milliseconds: 400));
    expect(dialled, [Uri.parse('tel:0700000001')]);
    await t.tap(find.byKey(const ValueKey('add-emergency-contact')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Save contact'), findsOneWidget);
    expect(find.byType(MoveraRow), findsWidgets);
  });
}
