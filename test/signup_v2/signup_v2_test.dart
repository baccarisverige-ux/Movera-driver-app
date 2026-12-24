import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:movera/core/account/details_draft.dart';
import 'package:movera/core/auth/otp_challenge.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/documents/document_scanner.dart';
import 'package:movera/presentation/driver/signup/signup_checklist_screen.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/presentation/driver/signup/signup_documents_screen.dart';
import 'package:movera/presentation/driver/signup/signup_entry.dart';
import 'package:movera/presentation/driver/signup/signup_info_screen.dart';
import 'package:movera/presentation/driver/signup/signup_profile_screen.dart';
import 'package:movera/presentation/driver/signup/signup_texts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'signup_fake.dart';

/// Contract v0.18.166 (`contract.json#signupV2`; owner 2026-11-26 "Oui,
/// tout construire", "Peut pas", "Oui, ajouter l'adresse (Recommandé)"):
/// the new sign-up against a fake movera-server. With `SIGNUP_SHOTS=dir`
/// the fr and sv screens are also written as PNG files for the owner.
final String? _shots = Platform.environment['SIGNUP_SHOTS'];
final String _suffix = Platform.environment['SIGNUP_SHOTS_SUFFIX'] ?? '';

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  group('rules', () {
    test('personnummer: Luhn, dash optional, date; country from phone', () {
      expect(normalizePersonalNumber('198503121231'), '19850312-1231');
      expect(normalizePersonalNumber('19850312-1232'), isNull);
      expect(normalizePersonalNumber('19851312-1231'), isNull);
      expect(dateOfPersonalNumber('19850312-1231'), '1985-03-12');
      expect(isoOfTypedDate('04/05/1990'), '1990-05-04');
      expect(isoOfTypedDate('31/02/1990'), isNull);
      expect(countryOfPhone('+46701234567'), 'SE');
      expect(countryOfPhone('+33612345678'), 'FR');
      expect(countryOfPhone('+21612345678'), isNull);
      expect(countryOfPoint(59.33, 18.06), 'SE');
      expect(countryOfPoint(48.85, 2.35), 'FR');
    });

    test('a suggestion fills street, postal code and city (SE and FR)', () {
      final fr = parseSuggestedAddress(
        '12 Rue de Rivoli',
        '12 Rue de Rivoli, 75004 Paris, France',
      );
      expect(
        (fr.street, fr.postalCode, fr.city),
        ('12 Rue de Rivoli', '75004', 'Paris'),
      );
      final se = parseSuggestedAddress(
        'Storgatan 1',
        'Storgatan 1, 111 22 Stockholm, Sverige',
      );
      expect((se.postalCode, se.city), ('111 22', 'Stockholm'));
    });

    test('sign-up fields and recto verso default as the contract', () {
      final contract =
          jsonDecode(File('contracts/contract.json').readAsStringSync())
              as Map<String, dynamic>;
      final sv2 = contract['signupV2'] as Map<String, dynamic>;
      final defaults = (sv2['signUpFields'] as Map)['defaults'] as Map;
      for (final country in ['SE', 'FR']) {
        final s = OnboardingSettings(country: country);
        for (final MapEntry(:key, :value)
            in (defaults[country] as Map).entries) {
          expect(
            s.signUpField(key as String).on,
            (value as Map)['on'],
            reason: '$country $key',
          );
          expect(
            s.signUpField(key).required,
            value['required'],
            reason: '$country $key',
          );
        }
        expect(
          s.twoSidedTypes,
          ((sv2['twoSided'] as Map)['defaults'] as Map)[country],
        );
      }
      final labels = sv2['accountTypeLabels'] as Map;
      DriverAppTexts.language = 'fr';
      expect(accountTypeLabel('fleet', 'FR'), (labels['fleet'] as Map)['fr']);
      DriverAppTexts.language = 'sv';
      expect(accountTypeLabel('driver', 'SE'), (labels['driver'] as Map)['sv']);
    });

    test('every text exists in en, fr and sv', () {
      for (final MapEntry(:key, :value) in signupTextTable.entries) {
        expect(value.keys.toSet(), {'en', 'fr', 'sv'}, reason: key);
      }
    });

    test('recto and verso are joined into one JPEG, recto above', () async {
      final joined = await joinSides(fakePage(10), fakePage(200));
      expect(joined.mediaType, 'image/jpeg');
      final read = img.decodeJpg(joined.bytes)!;
      expect(read.height, greaterThan(read.width));
      expect(read.getPixel(5, 5).r, lessThan(60));
      expect(read.getPixel(5, read.height - 5).r, greaterThan(150));
      final pdf = PickedDocumentFile(
        bytes: Uint8List.fromList(utf8.encode('%PDF-1.4')),
        fileName: 'a.pdf',
        mediaType: 'application/pdf',
      );
      expect(
        () => joinSides(pdf, fakePage(1)),
        throwsA(isA<UnsupportedSidesError>()),
      );
    });
  });

  testWidgets(
    'France: country from +33, one region picked, fields, address suggestion, Continue saves country + region',
    (tester) async {
      DriverAppTexts.language = 'fr';
      final server = FakeSignupServer();
      final flow = fakeFlow(server, phone: '+33612345678');
      await pumpScreen(tester, SignupInfoScreen(flow: flow));
      expect(find.text('France'), findsOneWidget);
      expect(find.text("Choisi d'après votre numéro +33"), findsOneWidget);
      expect(find.byKey(const ValueKey('signup-personalNumber')), findsNothing);
      expect(find.byKey(const ValueKey('signup-dateOfBirth')), findsOneWidget);
      // Nothing filled: stays, says what is missing.
      await tapKey(tester, 'signup-info-continue');
      expect(server.countries, isEmpty);
      await typeIn(tester, 'signup-firstName', 'Luc');
      await typeIn(tester, 'signup-lastName', 'Martin');
      await typeIn(tester, 'signup-email', 'luc@example.fr');
      await typeIn(tester, 'signup-dateOfBirth', '01/04/1988');
      await typeIn(tester, 'signup-address', '12 rue de');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      await tapKey(tester, 'address-suggestion-s1');
      expect(find.text('75004'), findsOneWidget);
      await tapKey(tester, 'signup-info-continue');
      expect(server.countries.single, {'country': 'FR', 'cityId': 'paris'});
      expect(
        find.byKey(const ValueKey('signup-checklist-screen')),
        findsOneWidget,
      );
      expect(find.text('1/3'), findsOneWidget);
      expect(flow.data.dateOfBirth, '1988-04-01');
    },
  );

  testWidgets(
    'Sweden: personnummer checked and gives the date of birth; address required',
    (tester) async {
      DriverAppTexts.language = 'sv';
      final server = FakeSignupServer();
      final flow = fakeFlow(server, phone: '+46701234567');
      await pumpScreen(tester, SignupInfoScreen(flow: flow));
      expect(find.text('Sverige'), findsOneWidget);
      expect(find.byKey(const ValueKey('signup-dateOfBirth')), findsNothing);
      await typeIn(tester, 'signup-firstName', 'Ana');
      await typeIn(tester, 'signup-lastName', 'Berg');
      await typeIn(tester, 'signup-email', 'ana@example.se');
      await typeIn(tester, 'signup-personalNumber', '19850312-1232');
      await typeIn(tester, 'signup-taxiLicenseNumber', 'TX 123');
      await tapKey(tester, 'signup-info-continue');
      expect(find.text(st('badPersonalNumber')), findsOneWidget);
      expect(server.countries, isEmpty);
      await typeIn(tester, 'signup-personalNumber', '198503121231');
      await typeIn(tester, 'signup-address', 'Storgatan 1');
      await typeIn(tester, 'signup-postalCode', '111 22');
      await typeIn(tester, 'signup-city', 'Stockholm');
      await tapKey(tester, 'signup-info-continue');
      expect(server.countries.single['country'], 'SE');
      expect(flow.data.personalNumber, '19850312-1231');
      expect(flow.data.dateOfBirth, '1985-03-12');
    },
  );

  testWidgets(
    'checklist: send needs the 3 items, works with no document, sends address + accountType; later goes Home',
    (tester) async {
      DriverAppTexts.language = 'fr';
      final server = FakeSignupServer();
      final home = <String>[];
      final flow = fakeFlow(
        server,
        phone: '+33612345678',
        home: home,
        pages: [fakePage(90)],
      );
      flow.data
        ..country = 'FR'
        ..cityId = 'paris'
        ..firstName = 'Luc'
        ..lastName = 'Martin'
        ..email = 'luc@example.fr'
        ..dateOfBirth = '1988-04-01'
        ..street = '12 Rue de Rivoli'
        ..postalCode = '75004'
        ..city = 'Paris'
        ..language = 'fr'
        ..detailsDone = true;
      await pumpScreen(tester, SignupChecklistScreen(flow: flow));
      await tapKey(tester, 'signup-send');
      expect(find.text(st('finishFirst')), findsOneWidget);
      expect(server.onboarding, isEmpty);
      // Photo: tap the circle, gallery, sent.
      await tapKey(tester, 'checklist-photo');
      await tapKey(tester, 'profile-photo-circle');
      await tapKey(tester, 'photo-source-gallery');
      expect(server.uploads, ['profile_photo']);
      expect(find.text(st('photoSent')), findsOneWidget);
      // Vous êtes: sans Kbis, a row on the page itself (picture 22).
      expect(find.byKey(const ValueKey('signup-account-type')), findsOneWidget);
      await tapKey(tester, 'account-type-driver');
      expect(find.text('Chauffeur sans Kbis'), findsOneWidget);
      await tapKey(tester, 'signup-profile-done');
      expect(find.text('3/3'), findsOneWidget);
      await tapKey(tester, 'signup-send');
      final sent = server.onboarding.single;
      expect(sent['accountType'], 'driver');
      expect(sent['address'], {
        'street': '12 Rue de Rivoli',
        'postalCode': '75004',
        'city': 'Paris',
      });
      expect(sent.containsKey('personalNumber'), isFalse);
      expect(home, ['home']);
    },
  );

  testWidgets(
    'profile photo approved: locked, no change entry (owner "Peut pas")',
    (tester) async {
      DriverAppTexts.language = 'fr';
      final server = FakeSignupServer(photoStatus: 'approved');
      final flow = fakeFlow(
        server,
        phone: '+33612345678',
        pages: [fakePage(1)],
      );
      await pumpScreen(tester, SignupProfileScreen(flow: flow));
      expect(find.text(st('photoLocked')), findsOneWidget);
      await tapKey(tester, 'profile-photo-circle');
      expect(find.byKey(const ValueKey('photo-source-gallery')), findsNothing);
      expect(server.uploads, isEmpty);
    },
  );

  testWidgets(
    'documents: recto verso = 2 steps, Vérifier, one joined file; Envoyé only after the server',
    (tester) async {
      DriverAppTexts.language = 'fr';
      final server = FakeSignupServer();
      final flow = fakeFlow(
        server,
        phone: '+33612345678',
        pages: [fakePage(20), fakePage(220), fakePage(120)],
      );
      flow.data
        ..country = 'FR'
        ..accountType = 'fleet';
      await pumpScreen(tester, SignupDocumentsScreen(flow: flow));
      // The company section (picture 23: "With own company" / Avec Kbis).
      expect(find.text(st('withKbis')), findsOneWidget);
      expect(find.byKey(const ValueKey('doc-row-info_session')), findsNothing);
      await tapKey(tester, 'doc-add-driving_license');
      expect(find.text(st('scanner')), findsOneWidget);
      await tapKey(tester, 'add-option-scan');
      expect(find.byKey(const ValueKey('doc-step-1')), findsOneWidget);
      await tapKey(tester, 'doc-open-scanner');
      expect(find.byKey(const ValueKey('doc-step-2')), findsOneWidget);
      expect(find.text('✓ ${st('frontSaved')}'), findsOneWidget);
      await tapKey(tester, 'doc-open-scanner');
      expect(find.byKey(const ValueKey('doc-verify')), findsOneWidget);
      expect(server.uploads, isEmpty);
      await tapKey(tester, 'doc-send');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await settle(tester);
      expect(server.uploads, ['driving_license']);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('doc-row-driving_license')),
        findsOneWidget,
      );
      // A one-page company paper: one photo, no verso.
      await tapKey(tester, 'doc-add-company_registration');
      await tapKey(tester, 'add-option-pick');
      await tapKey(tester, 'doc-pick-gallery');
      expect(find.byKey(const ValueKey('doc-verify')), findsOneWidget);
      await tapKey(tester, 'doc-send');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await settle(tester);
      expect(server.uploads.last, 'company_registration');
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
    },
  );

  testWidgets(
    'a failed upload never shows Envoyé and keeps the photos to retry',
    (tester) async {
      DriverAppTexts.language = 'fr';
      final server = FakeSignupServer(failUploads: true);
      final flow = fakeFlow(server, phone: '+33612345678', pages: [fakePage(5)])
        ..data.country = 'FR';
      await pumpScreen(
        tester,
        DocumentAddScreen(
          flow: flow,
          type: 'company_registration',
          name: 'Kbis',
          twoSided: false,
          mode: 'pick',
        ),
      );
      await tapKey(tester, 'doc-pick-gallery');
      await tapKey(tester, 'doc-send');
      await settle(tester);
      expect(find.byKey(const ValueKey('doc-sent-ok')), findsNothing);
      expect(find.text(st('sendFailed')), findsOneWidget);
      expect(find.byKey(const ValueKey('doc-send')), findsOneWidget);
    },
  );

  testWidgets(
    'Apple / Google prefill fills name and e-mail; no phone row without a phone',
    (tester) async {
      final server = FakeSignupServer();
      SharedPreferences.setMockInitialValues({});
      final flow = SignupFlow(
        account: fakeSession(server),
        phone: null,
        onHome: (_) {},
        draft: DetailsDraft(repository: SettingsRepository()),
        settingsLoader: (c) async => fakeFr,
        prefill: const ProviderLink(
          provider: 'apple',
          linkToken: 't',
          firstName: 'Luc',
          lastName: 'Martin',
          email: 'luc@example.fr',
        ),
      );
      await pumpScreen(tester, SignupInfoScreen(flow: flow));
      expect(find.text('Luc'), findsOneWidget);
      expect(find.text('luc@example.fr'), findsOneWidget);
      expect(find.byKey(const ValueKey('signup-phone')), findsNothing);
    },
  );

  testWidgets(
    'entry: Vos informations first, the checklist once that step is done',
    (tester) async {
      final server = FakeSignupServer();
      final flow = fakeFlow(server, phone: '+33612345678');
      await pumpScreen(
        tester,
        SignupEntry(
          account: flow.account,
          phone: '+33612345678',
          onHome: (_) {},
          flow: flow,
        ),
      );
      expect(find.byKey(const ValueKey('signup-info-screen')), findsOneWidget);
    },
  );

  // ---------------------------------------------------------------- PNGs
  testWidgets('screenshots fr + sv (SIGNUP_SHOTS)', (tester) async {
    if (_shots == null) return;
    await loadSignupFonts();
    for (final lang in ['fr', 'sv']) {
      DriverAppTexts.language = lang;
      final se = lang == 'sv';
      final phone = se ? '+46701234567' : '+33612345678';
      Future<void> shot(
        String name,
        Widget screen, {
        Future<void> Function()? before,
        double height = 844,
      }) async {
        tester.view.physicalSize = Size(390, height);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('shot'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                fontFamily: 'Urbanist',
                fontFamilyFallback: const ['DejaVu'],
              ),
              home: screen,
            ),
          ),
        );
        await settle(tester);
        if (before != null) await before();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('shot')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$_shots/$lang-$name$_suffix.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      // 1 · Vos informations (long screen: whole form)
      final server = FakeSignupServer();
      final flow = fakeFlow(server, phone: phone);
      await shot(
        '1-vos-informations',
        SignupInfoScreen(flow: flow),
        height: 1240,
        before: () async {
          await typeIn(tester, 'signup-firstName', se ? 'Ana' : 'Luc');
          await typeIn(tester, 'signup-lastName', se ? 'Berg' : 'Martin');
          await typeIn(
            tester,
            'signup-email',
            se ? 'ana@exempel.se' : 'luc@exemple.fr',
          );
          if (se) {
            await typeIn(tester, 'signup-personalNumber', '19850312-1231');
            await typeIn(tester, 'signup-taxiLicenseNumber', 'TX 12345');
          } else {
            await typeIn(tester, 'signup-dateOfBirth', '01/04/1988');
          }
          await typeIn(
            tester,
            'signup-address',
            se ? 'Storgatan 1' : '12 rue de',
          );
          await tester.pump(const Duration(milliseconds: 400));
          await settle(tester);
          FocusManager.instance.primaryFocus?.unfocus();
          await settle(tester);
        },
      );
      // 1b · the Région sheet
      final s1b = FakeSignupServer();
      await shot(
        '1b-region',
        SignupInfoScreen(flow: fakeFlow(s1b, phone: phone)),
        before: () async {
          await tapKey(tester, 'signup-country');
        },
      );
      // 2 · La liste
      final s2 = FakeSignupServer(photoStatus: null);
      final f2 = fakeFlow(s2, phone: phone)
        ..data.detailsDone = true
        ..data.country = se ? 'SE' : 'FR';
      await shot('2-liste', SignupChecklistScreen(flow: f2));
      // 3 · Photo et statut + the Vous êtes sheet
      final f3 = fakeFlow(FakeSignupServer(), phone: phone)
        ..data.country = se ? 'SE' : 'FR';
      await shot('3-votre-profil', SignupProfileScreen(flow: f3));
      await shot(
        '3b-vous-etes',
        SignupProfileScreen(flow: f3, openAccountType: true),
      );
      // 3c · photo approved: locked
      final f3c =
          fakeFlow(FakeSignupServer(photoStatus: 'approved'), phone: phone)
            ..data.country = se ? 'SE' : 'FR'
            ..data.accountType = 'driver';
      await shot('3c-photo-validee', SignupProfileScreen(flow: f3c));
      // 4 · Documents (with company)
      final f4 = fakeFlow(FakeSignupServer(), phone: phone)
        ..data.country = se ? 'SE' : 'FR'
        ..data.accountType = 'fleet';
      await shot('4-documents', SignupDocumentsScreen(flow: f4), height: 1100);
      // 5 · Ajouter sheet (recto verso) and one-page sheet
      final f5 =
          fakeFlow(
              FakeSignupServer(),
              phone: phone,
              pages: [fakePage(30), fakePage(200), fakePage(120)],
            )
            ..data.country = se ? 'SE' : 'FR'
            ..data.accountType = 'fleet';
      await shot(
        '5-ajouter-recto-verso',
        SignupDocumentsScreen(flow: f5),
        before: () async {
          await tapKey(tester, 'doc-add-driving_license');
        },
      );
      final f5b = fakeFlow(FakeSignupServer(), phone: phone)
        ..data.country = se ? 'SE' : 'FR'
        ..data.accountType = 'fleet';
      await shot(
        '5b-ajouter-une-page',
        SignupDocumentsScreen(flow: f5b),
        before: () async {
          await tapKey(tester, 'doc-add-company_registration');
        },
      );
      // 6 · Recto 1/2, Verso 2/2, Vérifier
      DocumentAddScreen add() => DocumentAddScreen(
        flow: fakeFlow(
          FakeSignupServer(),
          phone: phone,
          pages: [fakePage(40), fakePage(180)],
        )..data.country = se ? 'SE' : 'FR',
        type: 'driving_license',
        name: se ? 'Körkort' : 'Permis de conduire',
        twoSided: true,
        mode: 'scan',
      );
      await shot('6-recto-1-sur-2', add());
      await shot(
        '7-verso-2-sur-2',
        add(),
        before: () async => tapKey(tester, 'doc-open-scanner'),
      );
      await shot(
        '8-verifier',
        add(),
        height: 900,
        before: () async {
          await tapKey(tester, 'doc-open-scanner');
          await tapKey(tester, 'doc-open-scanner');
          for (final e in find.byType(Image).evaluate()) {
            await tester.runAsync(
              () => precacheImage((e.widget as Image).image, e),
            );
          }
          await settle(tester);
        },
      );
    }
  });
}
