import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/home/components/important_reminders.dart';

/// Jobs already live, LIVE-12 (owner decision 16, contract.json
/// #driverOnboarding.reminders vehicle_photos_needed): the driver cannot go
/// online without the four photos of the car, and reads that four are
/// needed and which ones, not only the name of the first one.
/// Pictures: `--dart-define=LIVE_WORDS_SHOTS=dir --update-goldens`.
const _shots = String.fromEnvironment('LIVE_WORDS_SHOTS');

const _which = {
  'en': 'Front with plate, back with plate, side and inside.',
  'sv':
      'Framifrån med registreringsskylt, bakifrån med registreringsskylt, '
      'från sidan och insidan.',
  'fr': 'Avant avec plaque, arrière avec plaque, côté et intérieur.',
};

const _blocked = {
  'en': "You can't go online until Movera approves all 4.",
  'sv': 'Du kan inte gå online förrän Movera har godkänt alla 4.',
  'fr': 'Vous ne pouvez pas passer en ligne avant que Movera valide les 4.',
};

/// The line as the server sends it: only the first missing photo is named.
DriverReminder _line() => DriverReminder.fromJson({
  'kind': 'vehicle_photos_needed',
  'level': 'blocks_online',
  'scope': 'vehicle',
  'vehicleId': 'veh_1',
  'documentType': 'vehicle_photo_front',
  'fix': {
    'target': 'document',
    'documentType': 'vehicle_photo_front',
    'scope': 'vehicle',
    'vehicleId': 'veh_1',
  },
});

String _contractText(String language) {
  final contract =
      jsonDecode(File('contracts/contract.json').readAsStringSync()) as Map;
  final reminders =
      ((contract['driverOnboarding'] as Map)['reminders'] as Map)['texts']
          as Map;
  return (reminders['vehicle_photos_needed'] as Map)[language] as String;
}

ReminderWords _words({bool active = true, String? car}) => reminderWords(
  _line(),
  nameOf: (type) =>
      OnboardingSettingsStore.instance.nameOf(type, tr.localeName),
  carName: (_) => car,
  active: active,
);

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
    test('$language: four photos, the words of the contract', () {
      DriverAppTexts.language = language;
      expect(_words().title, _contractText(language));
      expect(_words().detail, '${_which[language]} ${_blocked[language]}');
      expect(_words().action, tr.remUpload);
      expect(
        _words(car: 'ABC 123').title,
        '${_contractText(language)} · ABC 123',
      );
    });

    test('$language: an account that waits reads nothing about online', () {
      DriverAppTexts.language = language;
      expect(_words(active: false).detail, _which[language]);
    });

    testWidgets('$language: Home, a small phone', (t) async {
      DriverAppTexts.language = language;
      t.view.physicalSize = const Size(640, 560);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final store = DriverRemindersStore()
        ..replace(DriverReminderList([_line()]));
      final fixed = <String?>[];
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Urbanist'),
          home: Scaffold(
            backgroundColor: Colors.white,
            body: ListView(
              children: [
                ImportantRemindersBox(
                  store: store,
                  onFix: (r) => fixed.add(r.fix?.documentType),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text(_contractText(language)), findsOneWidget);
      if (_shots.isNotEmpty) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('$_shots/car-photos-$language.png'),
        );
      }
      await t.tap(find.text(tr.remUpload));
      expect(fixed, ['vehicle_photo_front']);
    });
  }

  test('the hold sheet names the four photos too', () {
    DriverAppTexts.language = 'en';
    expect(
      holdHeadline(DriverReminderList([_line()]), nameOf: (type) => type),
      _contractText('en'),
    );
  });
}
