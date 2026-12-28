import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:movera/core/account/details_draft.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/destination/destination_search.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/documents/document_scanner.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/presentation/driver/signup/signup_documents_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../large_text_walk/whole_labels.dart';

/// The fake movera-server, flow and helpers of the sign-up tests (moved out
/// of signup_v2_test.dart unchanged, for the P6 picture tests too).
class FakeSignupServer {
  FakeSignupServer({this.photoStatus, this.failUploads = false});

  /// Every document upload answers 500.
  final bool failUploads;

  String? photoStatus;
  final List<Map<String, dynamic>> countries = [];
  final List<Map<String, dynamic>> onboarding = [];
  final List<String> uploads = [];
  final List<int> uploadSizes = [];
  String country = 'FR';

  Map<String, Object?> profile({String status = 'pending'}) => {
    'driverId': 'drv_1',
    'accountStatus': status,
    'onlineStatus': 'offline',
    'firstName': '',
    'country': country,
    'cityId': country == 'SE' ? 'stockholm_lan' : 'paris',
    'zoneIds': [],
    'categoryIds': [],
    'documents': [
      if (photoStatus != null)
        {'documentId': 'doc_p', 'type': 'profile_photo', 'status': photoStatus},
      for (final type in uploads)
        if (type != 'profile_photo')
          {'documentId': 'doc_$type', 'type': type, 'status': 'in_review'},
    ],
    'version': 2,
  };

  http.Client get client => MockClient((request) async {
    http.Response json(int status, Map<String, Object?> map) => http.Response(
      jsonEncode(map),
      status,
      headers: {'content-type': 'application/json'},
    );
    final path = request.url.path;
    if (failUploads && path == DriverAccountRepository.documentsPath) {
      return json(500, {'code': 'internal', 'message': 'down'});
    }
    if (path == DriverAccountRepository.documentsPath &&
        request.method == 'POST') {
      final text = latin1.decode(request.bodyBytes);
      final type = RegExp(
        r'name="type"\r\n\r\n([a-z_]+)',
      ).firstMatch(text)!.group(1)!;
      if (type == 'profile_photo' &&
          (photoStatus == 'approved' || photoStatus == 'expired')) {
        return json(409, {
          'code': 'invalid_transition',
          'message': 'locked',
          'reason': 'profile_photo_locked',
        });
      }
      uploads.add(type);
      uploadSizes.add(request.bodyBytes.length);
      if (type == 'profile_photo') photoStatus = 'in_review';
      return json(201, {
        'documentId': 'doc_$type',
        'ownerId': 'drv_1',
        'type': type,
        'status': 'in_review',
        'version': 1,
      });
    }
    if (path == DriverAccountRepository.countryPath) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      countries.add(body);
      country = body['country'] as String;
      return json(200, profile());
    }
    if (path == DriverAccountRepository.onboardingPath) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      onboarding.add(body);
      return json(200, profile(status: 'on_hold'));
    }
    if (path.endsWith('/driver/profile')) return json(200, profile());
    return json(404, {'code': 'not_found', 'message': 'x'});
  });
}

class FakePicker implements DocumentFilePicker {
  FakePicker(this.pages);
  final List<PickedDocumentFile> pages;
  @override
  Future<PickedDocumentFile?> takePhoto() async => pages.removeAt(0);
  @override
  Future<PickedDocumentFile?> choosePhoto() async => pages.removeAt(0);
  @override
  Future<PickedDocumentFile?> chooseFile() async => pages.removeAt(0);
}

class FakeScanner implements DocumentScanner {
  FakeScanner(this.pages);
  final List<PickedDocumentFile> pages;
  @override
  bool get available => true;
  @override
  Future<PickedDocumentFile?> scanOnePage() async => pages.removeAt(0);
}

class FakePlaces implements DestinationSearch {
  @override
  Future<List<DestinationPlace>> search(String query, {GeoPoint? near}) async =>
      query.toLowerCase().startsWith('storg')
      ? const [
          DestinationPlace(
            id: 's1',
            name: 'Storgatan 1',
            address: 'Storgatan 1, 111 22 Stockholm, Sverige',
          ),
          DestinationPlace(
            id: 's2',
            name: 'Storgatan 10',
            address: 'Storgatan 10, 114 55 Stockholm, Sverige',
          ),
        ]
      : const [
          DestinationPlace(
            id: 's1',
            name: '12 Rue de Rivoli',
            address: '12 Rue de Rivoli, 75004 Paris, France',
          ),
          DestinationPlace(
            id: 's2',
            name: '12 Rue des Rosiers',
            address: '12 Rue des Rosiers, 75004 Paris, France',
          ),
        ];
  @override
  Future<DestinationPlace?> resolve(DestinationPlace place) async => place;
}

PickedDocumentFile fakePage(int shade, {int w = 640, int h = 400}) {
  final page = img.Image(width: w, height: h);
  img.fill(page, color: img.ColorRgb8(shade, shade, 240));
  return PickedDocumentFile(
    bytes: img.encodePng(page),
    fileName: 'p$shade.png',
    mediaType: 'image/png',
  );
}

const fakeFr = OnboardingSettings(
  country: 'FR',
  driverDocuments: [
    'terms',
    'info_session',
    'vtc_card',
    'driving_license',
    'national_id',
    'profile_photo',
  ],
  fleetDocuments: [
    'company_registration',
    'vtc_register_certificate',
    'rc_pro_insurance',
    'bank_statement',
  ],
);
const fakeSe = OnboardingSettings(
  country: 'SE',
  driverDocuments: [
    'terms',
    'info_session',
    'driving_license',
    'profile_photo',
    'taxi_driver_license',
  ],
  fleetDocuments: [
    'company_registration',
    'taxi_traffic_permit',
    'tax_settings',
    'bank_statement',
  ],
);

DriverAccountSession fakeSession(FakeSignupServer server) {
  final api = ApiClient(
    client: server.client,
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );
  return DriverAccountSession(repository: DriverAccountRepository(api))
    ..replace(
      DriverAccount.fromJson(
        server.profile()
          ..['country'] = null
          ..['cityId'] = null,
      ),
    );
}

SignupFlow fakeFlow(
  FakeSignupServer server, {
  required String phone,
  List<String>? home,
  List<PickedDocumentFile>? pages,
}) {
  SharedPreferences.setMockInitialValues({});
  return SignupFlow(
    account: fakeSession(server),
    phone: phone,
    onHome: (_) => home?.add('home'),
    draft: DetailsDraft(repository: SettingsRepository()),
    picker: FakePicker(pages ?? []),
    scanner: FakeScanner(pages ?? []),
    places: FakePlaces(),
    settingsLoader: (c) async => c == 'SE' ? fakeSe : fakeFr,
    joiner: joinSidesHere,
  );
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<void> typeIn(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.enterText(finder, text);
  await tester.pump();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> pumpScreen(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: child));
  await settle(tester);
}

Future<void> loadSignupFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(f);
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }

  await load('Urbanist', [
    for (final w in [500, 600, 800]) 'assets/fonts/urbanist/Urbanist-$w.ttf',
  ]);
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/var/tmp/fl/flutter';
  await load('MaterialIcons', [
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
  // Test only: a fallback with the check and cross signs (phones have one).
  await load('DejaVu', ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']);
  await load('Roboto', [
    '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
  ]);

  testWidgets(
    'L-BUTTON-HEIGHT-54: the buttons that pick a document keep their words at '
    'large text',
    (tester) async {
      final flow = fakeFlow(
        FakeSignupServer(),
        phone: '+33612345678',
        pages: [fakePage(5)],
      )..data.country = 'FR';
      for (final mode in const ['pick', 'scan']) {
        await pumpScreen(
          tester,
          DocumentAddScreen(
            key: ValueKey(mode),
            flow: flow,
            type: 'company_registration',
            name: 'Kbis',
            twoSided: false,
            mode: mode,
          ),
        );
        await expectWholeLabels(tester, find.bySubtype<ButtonStyleButton>());
      }
    },
  );
}
