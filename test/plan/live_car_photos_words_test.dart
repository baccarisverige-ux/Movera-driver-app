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
      'Framifrån och bakifrån med registreringsskylt, från sidan och inifrån.',
  'fr': 'Avant avec plaque, arrière avec plaque, côté et intérieur.',
};

const _blocked = {
  'en': "You can't go online until Movera approves all 4.",
  'sv': 'Du kan inte gå online förrän Movera har godkänt alla 4.',
  'fr':
      'Vous ne pouvez pas passer en ligne '
      "tant que Movera n'a pas validé les 4 photos.",
};

const _front = 'vehicle_photo_front';
const _back = 'vehicle_photo_back';
const _side = 'vehicle_photo_side';
const _inside = 'vehicle_photo_inside';

/// The line as the server sends it: only the first missing photo is named,
/// or (v0.18.252 `documentTypes`) every one still to do in [missing].
DriverReminder _line({Object? missing, String first = _front}) =>
    DriverReminder.fromJson({
      'kind': 'vehicle_photos_needed',
      'level': 'blocks_online',
      'scope': 'vehicle',
      'vehicleId': 'veh_1',
      'documentType': first,
      'documentTypes': ?missing,
      'fix': {
        'target': 'document',
        'documentType': first,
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

ReminderWords _words({bool active = true, String? car, Object? missing}) =>
    reminderWords(
      _line(missing: missing),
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

  // L-PHOTOS-MISSING-LIST (contract v0.18.252 photosList): with the
  // server's list only the photos still to do are named.
  const one = {
    'en': ('Add 1 photo of your car', 'Still needed: inside.'),
    'sv': ('Lägg till 1 foto av din bil', 'Behövs fortfarande: inifrån.'),
    'fr': (
      'Ajoutez 1 photo de votre voiture',
      'Encore à envoyer\u00a0: intérieur.',
    ),
  };
  const three = {
    'en': (
      'Add 3 photos of your car',
      'Still needed: front with plate, back with plate, side.',
    ),
    'sv': (
      'Lägg till 3 foton av din bil',
      'Behövs fortfarande: framifrån med registreringsskylt, bakifrån med '
          'registreringsskylt, från sidan.',
    ),
    'fr': (
      'Ajoutez 3 photos de votre voiture',
      'Encore à envoyer\u00a0: avant avec plaque, arrière avec plaque, côté.',
    ),
  };
  for (final language in ['en', 'sv', 'fr']) {
    test('$language: only the photos still to do, when the server lists '
        'them', () {
      DriverAppTexts.language = language;
      for (final (missing, words) in [
        ([_inside], one[language]!),
        ([_front, _back, _side], three[language]!),
      ]) {
        final said = _words(missing: missing);
        expect(said.title, words.$1);
        expect(said.detail, '${words.$2} ${_blocked[language]}');
        expect(said.action, tr.remUpload);
        expect(_words(missing: missing, active: false).detail, words.$2);
        expect(
          _words(missing: missing, car: 'ABC 123').title,
          '${words.$1} · ABC 123',
        );
      }
    });

    test('$language: no list, all four, or a list that cannot be read: '
        'exactly as before', () {
      DriverAppTexts.language = language;
      for (final missing in [
        null,
        <Object>[],
        [_front, _back, _side, _inside],
        'x',
        [3, null],
      ]) {
        final said = _words(missing: missing);
        expect(said.title, _contractText(language), reason: '$missing');
        expect(said.detail, '${_which[language]} ${_blocked[language]}');
      }
    });
  }

  test('a photo type this app does not know has the server\'s name for it', () {
    DriverAppTexts.language = 'en';
    final said = reminderWords(
      _line(
        missing: ['vehicle_photo_roof', _side],
        first: 'vehicle_photo_roof',
      ),
      nameOf: (type) => 'Photo: roof',
      active: false,
    );
    expect(said.title, 'Add 2 photos of your car');
    expect(said.detail, 'Still needed: Photo: roof, side.');
  });

  testWidgets('Home shows one missing photo; Upload opens that one', (t) async {
    DriverAppTexts.language = 'en';
    final store = DriverRemindersStore()
      ..replace(
        DriverReminderList([
          _line(missing: [_inside], first: _inside),
        ]),
      );
    final fixed = <String?>[];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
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
    expect(find.text('Add 1 photo of your car'), findsOneWidget);
    expect(find.textContaining('front with plate'), findsNothing);
    await t.tap(find.text(tr.remUpload));
    expect(fixed, [_inside]);
  });

  test('the hold sheet names the four photos too', () {
    DriverAppTexts.language = 'en';
    expect(
      holdHeadline(DriverReminderList([_line()]), nameOf: (type) => type),
      _contractText('en'),
    );
    expect(
      holdHeadline(
        DriverReminderList([
          _line(missing: [_inside], first: _inside),
        ]),
        nameOf: (type) => type,
      ),
      'Add 1 photo of your car',
    );
  });
}
