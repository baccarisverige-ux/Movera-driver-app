import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/contact_change_screen.dart';
import 'package:movera/core/account/details_draft.dart';
import 'package:movera/presentation/driver/account/driver_country_screen.dart';
import 'package:movera/presentation/driver/account/driver_details_screen.dart';
import 'package:movera/presentation/driver/add%20vehicle/add_vehicle.dart';
import 'package:movera/presentation/driver/documents/documents.dart';
import 'package:movera/presentation/driver/documents/info_session_screen.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';
import 'package:movera/presentation/driver/documents/virtual_session_sheet.dart';
import 'package:movera/presentation/driver/pin%20verification/pin_verification.dart';
import 'package:movera/presentation/driver/signup/signup_checklist_screen.dart';
import 'package:movera/presentation/driver/signup/signup_documents_screen.dart';
import 'package:movera/presentation/driver/signup/signup_info_screen.dart';
import 'package:movera/presentation/driver/signup/signup_profile_screen.dart';
import 'package:movera/presentation/driver/vehicles/live_vehicles_screen.dart';
import 'package:movera/presentation/driver/vehicles/vehicles.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import '../signup_v2/signup_fake.dart';
import 'contrast_harness.dart';

/// Dark mode G6 (plan DARK-MODE-DRIVER-PLAN-2026-12-30), part 2: sign-up,
/// documents, the details step, cars, vehicles and the PIN in light AND
/// dark. Only colours moved; words, actions and handlers are as before
/// (their own tests, unchanged, say so). Photos of documents, the capture
/// view (dark in both modes) and the guide's drawn examples stay as they
/// are (listed in docs/dark-mode/README.md).
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    final urbanist = FontLoader('Urbanist');
    for (final w in [500, 600, 800]) {
      urbanist.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/urbanist/Urbanist-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await urbanist.load();
    if (Platform.environment['DARK_SHOTS'] != null) {
      final roboto = FontLoader('Roboto');
      for (final w in ['400', '500', '600']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await roboto.load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    // The driving licence ends 2027-06-30: counted from a fixed day, it
    // stays "approved" (not "expiring" from 2027-05-31).
    LiveDocumentsScreen.debugNow = DateTime.utc(2026, 12, 30);
  });
  tearDown(() => LiveDocumentsScreen.debugNow = null);

  final shots = Platform.environment['DARK_SHOTS'];

  /// As G5 and part 1: dark reads (4.5:1, icons 3:1); light is today, a
  /// text reading below that TODAY is named in [lightToday] (light only; a
  /// key names the start of a long text); [bothModes] names exceptions.
  Future<void> readable(
    WidgetTester t,
    Future<_Screen> Function(WidgetTester t) make, {
    required String shot,
    Map<String, String> lightToday = const {},
    Map<String, String> bothModes = const {},
    Size size = const Size(393, 852),
  }) async {
    final issues = <ContrastIssue>[];
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      final screen = await make(t);
      issues.addAll(
        await contrastIssuesIn(
          t,
          (_) => screen.page,
          mode: mode,
          light: moveraLightTheme(),
          dark: moveraDarkTheme(),
          size: size,
          settle: (t) async {
            for (var i = 0; i < 6; i++) {
              await t.pump(const Duration(milliseconds: 400));
            }
            await screen.settle?.call(t);
          },
        ),
      );
      await _shot(t, shots, '$shot-${mode.name}');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }
    final unexpected = [
      for (final i in issues)
        if (!bothModes.keys.any(i.text.startsWith) &&
            (i.mode == ThemeMode.dark ||
                !lightToday.keys.any(i.text.startsWith)))
          i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  const today = 'light as it is today; owner decides';
  const blue =
      'white on the brand blue, the same in both modes (3.39:1 today), as '
      'the kit button';
  // What reads below 4.5:1 in light TODAY on these screens (light only,
  // kept as it is).
  final onboardingToday = <String, String>{
    for (final grey in const [
      '2/3',
      'City',
      'Colour',
      'Country',
      'E-mail',
      'Example drawn by Movera',
      'Expires 30 Jun 2027',
      'First name',
      'Front and back',
      'Fuel',
      'Home address',
      'I have my own taxi company',
      'I work for a taxi company',
      'Language',
      'Last name',
      'Make',
      'Model',
      'New e-mail',
      'Number on your card',
      'One page',
      'Personal identity number',
      'Phone',
      'Plate',
      'Postal code',
      'Region',
      'Riders will see this photo.',
      'Seats',
      'Start typing your address',
      'Step 1',
      'Taxi driver licence, number',
      'The photo is blurred.',
      'With or without own company',
      'YYYYMMDD-XXXX',
      'Year',
      'You can do it later',
      'example@mail.com',
      'Ask for the rider PIN on every pickup.',
      'Ask until you go offline.',
      'Skip the PIN on this device.',
      'Gallery, Files (PDF)',
      'Photo taken automatically',
      'MVR 418',
      'Trips only',
      'Connect with a fleet partner',
    ])
      grey: '4.19:1 (777C86 on white) $today',
    for (final grey in const [
      '11 left',
      'DRIVING IN',
      'Earn anywhere in Sweden',
      'Bolagsverket or Skatteverket extract',
      'Sample list',
    ])
      grey: '3.59:1 (7D898F on white) $today',
    'Added': '4.05:1 (2F8F55 on white) $today',
    'Approved': '4.05:1 (2F8F55 on white) $today',
    'In review': '4.06:1 (B0700B on white) $today',
    'Waiting for Movera': '3.29:1 (B8740F on F6EEE2) $today',
    'Contact support': '4.14:1 (0A73E0 on F1F2F7) $today',
    'Continue later': '4.14:1 (0A73E0 on F1F2F7) $today',
    'DRIVER': '4.45:1 (65716B on EEF1E8) $today',
    'Movera checks these before you can drive': '4.45:1 (65716B) $today',
    'YYYY-MM-DD': '2.39:1 (9AA49D on F5F7F4, a hint) $today',
    'Add car':
        '1.73:1 (white on 8ECBFF), a button that cannot be used; '
        '$today',
    'icon U+F00D8': '1.59:1 (C7CFC9 on white, a radio not chosen) $today',
    'icon U+F63B': '1.96:1 (B4BBB8 on white, a chevron) $today',
  };
  final both = {
    for (final b in const [
      'Done',
      'Send code',
      'Send the registration',
      'Upload',
      'OK',
      'Close preview',
    ])
      b: blue,
    'Continue':
        "a button that cannot be used, in Material's own disabled look "
        '(light 2.27:1 today, dark 2.85:1)',
    'Remove vehicle':
        "a button that cannot be used (a draft not saved), in Material's "
        'own disabled look (light 2.33:1 today, dark 2.97:1)',
    'icon U+E246':
        "the kit's chevron token (decoration; light 1.99:1 today, dark "
        '2.45:1 as the kit sets it)',
  };

  testWidgets('Sign-up: the checklist', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        SignupChecklistScreen(
          flow:
              fakeFlow(
                  FakeSignupServer(photoStatus: 'approved'),
                  phone: '+46701740605',
                )
                ..data.country = 'SE'
                ..data.detailsDone = true,
        ),
      ),
      shot: 'g6-signup-checklist',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('Sign-up: your profile', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        SignupProfileScreen(
          flow: fakeFlow(FakeSignupServer(), phone: '+46701740605')
            ..data.country = 'SE'
            ..data.accountType = 'driver',
        ),
      ),
      shot: 'g6-signup-profile',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('Sign-up: your details', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        SignupInfoScreen(
          flow: fakeFlow(FakeSignupServer(), phone: '+46700000000')
            ..data.country = 'SE'
            ..data.cityId = 'stockholm_lan'
            ..data.firstName = 'Alex'
            ..data.lastName = 'Sample'
            ..data.language = 'en',
        ),
      ),
      shot: 'g6-signup-details',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('Sign-up: your documents and the add sheet', (t) async {
    SignupDocumentsScreen page() => SignupDocumentsScreen(
      flow:
          fakeFlow(
              FakeSignupServer(),
              phone: '+46700000000',
              pages: [fakePage(200), fakePage(210)],
            )
            ..data.country = 'FR'
            ..data.accountType = 'fleet',
    );
    await readable(
      t,
      (t) async => _Screen(page()),
      shot: 'g6-signup-documents',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => _Screen(
        page(),
        settle: (t) async {
          await t.tap(find.byKey(const ValueKey('doc-add-driving_license')));
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 300));
          }
        },
      ),
      shot: 'g6-signup-add-sheet',
      lightToday: onboardingToday,
      bothModes: {
        ...both,
        for (final under in const [
          'With Kbis',
          'You',
          'Add',
          'A sharp photo of the original',
        ])
          under: 'behind the open sheet: not seen',
      },
    );
  });

  testWidgets('Documents (signed in)', (t) async {
    await readable(
      t,
      (t) async => _Screen(LiveDocumentsScreen(account: _session())),
      shot: 'g6-documents',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('A document guide', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        UploadGuideScreen(
          type: 'driving_license',
          ownerId: 'drv_1',
          isCar: false,
          country: 'SE',
          status: 'approved',
          expiresAt: DateTime.utc(2027, 6, 30, 12),
        ),
      ),
      shot: 'g6-document-guide',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('Documents (demo) and the virtual session', (t) async {
    await readable(
      t,
      (t) async => const _Screen(DriverDocuments()),
      shot: 'g6-documents-demo',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => const _Screen(
        Scaffold(body: VirtualSessionSheet(status: 'waiting_for_movera')),
      ),
      shot: 'g6-virtual-session',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async =>
          const _Screen(InfoSessionScreen(status: 'waiting_for_movera')),
      shot: 'g6-info-session',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('The details step and the country', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        DriverDetailsScreen(
          account: _session(),
          onDone: (_) {},
          clock: () => DateTime(2026, 10, 25),
          phone: '+46701234567',
          draft: DetailsDraft(repository: SettingsRepository()),
        ),
      ),
      shot: 'g6-details',
      lightToday: onboardingToday,
      bothModes: both,
      size: const Size(393, 1400),
    );
    await readable(
      t,
      (t) async =>
          _Screen(DriverCountryScreen(account: _session(), onDone: (_, _) {})),
      shot: 'g6-country',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('Cars: add a car, vehicles, add vehicle (demo)', (t) async {
    await readable(
      t,
      (t) async => _Screen(AddCarScreen(account: _session())),
      shot: 'g6-add-car',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => _Screen(LiveVehiclesScreen(account: _session())),
      shot: 'g6-vehicles',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => const _Screen(DriverVehicles()),
      shot: 'g6-vehicles-demo',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => const _Screen(AddVehicle()),
      shot: 'g6-add-vehicle',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => const _Screen(
        VehicleDocuments(
          make: 'Volvo',
          model: 'XC60',
          year: '2022',
          plate: 'ABC 123',
        ),
      ),
      shot: 'g6-vehicle-documents',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });

  testWidgets('Contact change and the PIN', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        ContactChangeScreen(account: _session(), kind: ContactKind.email),
      ),
      shot: 'g6-contact-change',
      lightToday: onboardingToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => const _Screen(PinVerification()),
      shot: 'g6-pin',
      lightToday: onboardingToday,
      bothModes: both,
    );
  });
}

class _Screen {
  const _Screen(this.page, {this.settle});

  final Widget page;
  final Future<void> Function(WidgetTester t)? settle;
}

Future<void> _shot(WidgetTester t, String? dir, String name) async {
  if (dir == null) return;
  final render = t.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await t.runAsync(() async {
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

const _profile = {
  'driverId': 'drv_1',
  'accountStatus': 'on_hold',
  'onlineStatus': 'offline',
  'firstName': 'Test',
  'lastName': 'Driver',
  'accountType': 'driver',
  'country': 'SE',
  'zoneIds': ['Z001'],
  'categoryIds': [],
  'documents': [],
  'requiredDocuments': [
    'driving_license',
    'taxi_driver_license',
    'profile_photo',
  ],
  'requiredFleetDocuments': [],
  'version': 2,
};

http.Client _client() => MockClient((request) async {
  http.Response json(Object map) => http.Response(
    jsonEncode(map),
    200,
    headers: {'content-type': 'application/json'},
  );
  switch (request.url.path) {
    case DriverAccountRepository.profilePath:
      return json(_profile);
    case DriverAccountRepository.vehiclesPath:
      return json({
        'items': [
          {
            'vehicleId': 'veh_1',
            'make': 'Volvo',
            'model': 'XC60',
            'year': 2022,
            'color': 'Black',
            'plate': 'ABC 123',
            'seats': 4,
            'categoryIds': ['comfort'],
            'status': 'pending',
            'version': 1,
            'documents': [],
            'requiredDocuments': ['vehicle_registration', 'insurance'],
          },
        ],
      });
    case DriverAccountRepository.documentsPath:
      return json({
        'items': [
          {
            'documentId': 'doc_dl',
            'ownerId': 'drv_1',
            'type': 'driving_license',
            'status': 'approved',
            'expiresAt': '2027-06-30T12:00:00Z',
            'version': 1,
          },
          {
            'documentId': 'doc_tx',
            'ownerId': 'drv_1',
            'type': 'taxi_driver_license',
            'status': 'rejected',
            'reviewNote': 'The photo is blurred.',
            'version': 2,
          },
          {
            'documentId': 'doc_p',
            'ownerId': 'drv_1',
            'type': 'profile_photo',
            'status': 'in_review',
            'version': 1,
          },
        ],
      });
  }
  return http.Response('{"code":"not_found","message":"x"}', 404);
});

DriverAccountSession _session() =>
    DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: _client(),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    )..replace(
      const DriverAccount(
        driverId: 'drv_1',
        accountStatus: 'on_hold',
        firstName: 'Test',
        version: 1,
      ),
    );
