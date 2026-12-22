import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';

/// Jobs already live, LIVE-21 (owner "Admin setting", contract.json
/// #countryLimits.emergencyContactsPerPerson): the server refuses a contact
/// over the country's limit (400 too_many_contacts). The driver reads that,
/// not "Retry", and what was typed stays.
/// Pictures: `--dart-define=LIVE_WORDS_SHOTS=dir --update-goldens`.
const _shots = String.fromEnvironment('LIVE_WORDS_SHOTS');

const _limit = {
  'en': 'You have reached the limit for emergency contacts.',
  'sv': 'Du har nått gränsen för nödkontakter.',
  'fr': "Vous avez atteint la limite de contacts d'urgence.",
};

class _Refusing extends SettingsRepository {
  _Refusing(this.reason);
  final String reason;

  @override
  Future<Map<String, dynamic>> read(String section) async => {};

  @override
  Future<void> save(String section, Map<String, dynamic> values) async =>
      throw ApiError(
        code: 'invalid_request',
        reason: reason,
        statusCode: 400,
        message: 'At most 10 emergency contacts per person.',
      );
}

Future<void> _save(WidgetTester t, String reason) async {
  t.view
    ..physicalSize = const Size(320, 700)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Urbanist'),
        home: child,
      ),
      child: EmergencyContactsScreen(repository: _Refusing(reason)),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.byKey(const ValueKey('add-emergency-contact')));
  await t.pumpAndSettle();
  await t.enterText(find.byType(TextFormField).at(0), 'Test');
  await t.enterText(find.byType(TextFormField).at(1), '+46 700000000');
  await t.tap(find.byType(FilledButton));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Urbanist');
    for (final w in ['500', '600', '800']) {
      final file = File('assets/fonts/urbanist/Urbanist-$w.ttf');
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await loader.load();
  });
  tearDown(DriverAppTexts.reset);

  for (final language in ['en', 'sv', 'fr']) {
    testWidgets('over the limit of emergency contacts ($language)', (t) async {
      DriverAppTexts.language = language;
      await _save(t, 'too_many_contacts');
      expect(find.text(_limit[language]!), findsOneWidget);
      expect(find.text(tr.contactCouldNotBeSavedRetry), findsNothing);
      expect(
        t
            .widget<TextFormField>(find.byType(TextFormField).at(0))
            .controller!
            .text,
        'Test',
      );
      if (_shots.isNotEmpty) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('$_shots/contacts-limit-$language.png'),
        );
      }
    });
  }

  testWidgets('another refusal keeps its text', (t) async {
    await _save(t, 'something_else');
    expect(find.text(tr.contactCouldNotBeSavedRetry), findsOneWidget);
  });
}
