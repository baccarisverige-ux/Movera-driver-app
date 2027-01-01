import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';

/// Round 4: the live Documents screen lists what the server requires and
/// uploads a chosen file.
class _FakePicker implements DocumentFilePicker {
  _FakePicker(this.file);
  final PickedDocumentFile? file;
  final List<String> calls = [];

  @override
  Future<PickedDocumentFile?> takePhoto() async {
    calls.add('camera');
    return file;
  }

  @override
  Future<PickedDocumentFile?> choosePhoto() async {
    calls.add('gallery');
    return file;
  }

  @override
  Future<PickedDocumentFile?> chooseFile() async {
    calls.add('file');
    return file;
  }
}

const _profile = {
  'driverId': 'drv_1',
  'accountStatus': 'on_hold',
  'onlineStatus': 'offline',
  'firstName': 'Eva',
  'accountType': 'fleet',
  'country': 'SE',
  'zoneIds': ['Z001'],
  'categoryIds': [],
  'fleet': {
    'fleetId': 'flt_1',
    'name': 'Nord AB',
    'role': 'owner',
    'status': 'pending',
  },
  'documents': [
    {'documentId': 'doc_t', 'type': 'terms', 'status': 'approved'},
    {'documentId': 'doc_dl', 'type': 'driving_license', 'status': 'rejected'},
  ],
  'requiredDocuments': [
    'terms',
    'info_session',
    'driving_license',
    'profile_photo',
  ],
  'requiredFleetDocuments': ['company_registration', 'bank_statement'],
  'version': 2,
};

class _Server {
  /// More rows of `GET /documents`.
  final List<Map<String, Object?>> documents = [];

  /// `GET /driver/profile`.
  Map<String, Object?> profile = _profile;

  final List<http.Request> uploads = [];

  http.Client get client => MockClient((request) async {
    http.Response json(int status, Object map) => http.Response(
      jsonEncode(map),
      status,
      headers: {'content-type': 'application/json'},
    );
    switch (request.url.path) {
      case DriverAccountRepository.profilePath:
        return json(200, profile);
      case DriverAccountRepository.vehiclesPath:
        return json(200, {
          'items': [
            {
              'vehicleId': 'veh_1',
              'make': 'Volvo',
              'model': 'XC60',
              'year': 2022,
              'color': 'Black',
              'plate': 'ABC123',
              'seats': 4,
              'categoryIds': ['comfort'],
              'status': 'pending',
              'version': 1,
              'fleetId': 'flt_1',
              'documents': [
                {
                  'documentId': 'doc_v',
                  'type': 'insurance',
                  'status': 'in_review',
                },
              ],
              'requiredDocuments': ['vehicle_registration', 'insurance'],
            },
          ],
        });
      case DriverAccountRepository.documentsPath when request.method == 'GET':
        return json(200, {
          'items': [
            {
              'documentId': 'doc_dl',
              'ownerId': 'drv_1',
              'type': 'driving_license',
              'status': 'rejected',
              'reviewNote': 'Blurry photo',
              'version': 2,
            },
            ...documents,
          ],
        });
      case DriverAccountRepository.documentsPath:
        uploads.add(request);
        final type = RegExp(
          r'name="type"\r\n\r\n(\w+)',
        ).firstMatch(latin1.decode(request.bodyBytes))!.group(1);
        final owner = RegExp(
          r'name="ownerId"\r\n\r\n(\w+)',
        ).firstMatch(latin1.decode(request.bodyBytes))?.group(1);
        return json(201, {
          'documentId': 'doc_new',
          'ownerId': owner ?? 'drv_1',
          'type': type,
          'status': 'in_review',
          'fileName': 'photo.jpg',
          'version': 1,
        });
    }
    return json(404, {'code': 'not_found', 'message': 'x'});
  });
}

Future<_Server> _pump(
  WidgetTester tester,
  _FakePicker picker, {
  List<Map<String, Object?>> documents = const [],
  Map<String, Object?> profile = _profile,
}) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final server = _Server()
    ..profile = profile
    ..documents.addAll(documents);
  final api = ApiClient(
    client: server.client,
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );
  final session = DriverAccountSession(
    repository: DriverAccountRepository(api),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: LiveDocumentsScreen(account: session, filePicker: picker),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return server;
}

void main() {
  // The end dates here (2030) are counted from a fixed day, not the clock.
  setUp(() => LiveDocumentsScreen.debugNow = DateTime.utc(2026, 12, 30));
  tearDown(() => LiveDocumentsScreen.debugNow = null);

  testWidgets('the rows follow the server lists: You, Company and the car, '
      'with the status chips and the rejection note', (tester) async {
    await _pump(tester, _FakePicker(null));
    // wdoc1: the section labels as written ("You", "Car ABC 123").
    expect(find.text(tr.docYou), findsOneWidget);
    expect(find.text(tr.docCompany), findsOneWidget);
    expect(find.text(tr.docCar('ABC123')), findsOneWidget);
    // Names from the contract copy, in English.
    expect(find.text('Driving licence'), findsOneWidget);
    expect(find.text('Company registration'), findsOneWidget);
    expect(find.text('Registration certificate'), findsOneWidget);
    // terms is approved at sign-up; the information session is Movera's.
    final terms = find.byKey(const ValueKey('doc-row-drv_1-terms'));
    expect(
      find.descendant(
        of: terms,
        matching: find.text(tr.swDocumentStatusApproved),
      ),
      findsOneWidget,
    );
    // Owner 2026-12-25: "Virtual session", "Waiting for approval".
    expect(find.text(tr.docVirtualSession), findsOneWidget);
    expect(find.text(tr.docWaitingForApproval), findsOneWidget);
    expect(find.text(tr.infoHowToBook), findsNothing);
    expect(find.text('Blurry photo'), findsOneWidget);
    expect(find.text(tr.swDocumentStatusRejected), findsOneWidget);
    expect(find.text(tr.swDocumentStatusInReview), findsOneWidget);
    expect(find.text(tr.swDocumentStatusNeeded), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // Contract 0.18.332 `driverBankDetails.review.statementFile`: the bank
  // statement does not expire, so the server sends no end date for it.
  for (final end in const [null, '2030-11-10T00:00:00Z']) {
    testWidgets(
      'an approved bank statement ${end == null ? 'without an end '
                'date: no word about one, on its row and on its page' : 'with an '
                'end date (the words this test looks for)'}',
      (tester) async {
        final words = end == null ? findsNothing : findsOneWidget;
        await _pump(
          tester,
          _FakePicker(null),
          documents: [
            {
              'documentId': 'doc_bank',
              'ownerId': 'drv_1',
              'type': 'bank_statement',
              'status': 'approved',
              'expiresAt': ?end,
              'version': 1,
            },
          ],
        );
        final row = find.byKey(const ValueKey('doc-row-drv_1-bank_statement'));
        Finder inRow(Finder f) => find.descendant(of: row, matching: f);
        expect(inRow(find.text(tr.swDocumentStatusApproved)), findsOneWidget);
        expect(inRow(find.textContaining('2030')), words);
        expect(inRow(find.textContaining('xpires')), words);
        await tester.ensureVisible(row);
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('guide-status')), findsOneWidget);
        expect(find.textContaining('2030'), words);
        expect(find.textContaining('xpires'), words);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  // Contract 0.18.332 `driverBankDetails.review.statementFile`: where a bank
  // is typed, a driver without a company finds the bank statement last in
  // his own list; a company's driver finds it nowhere.
  Map<String, Object?> alone(List<String> documents, {String? role}) => {
    ..._profile,
    'accountType': 'driver',
    'fleet': role == null
        ? null
        : {
            'fleetId': 'flt_1',
            'name': 'Nord AB',
            'role': role,
            'status': 'approved',
          },
    'requiredDocuments': documents,
    'requiredFleetDocuments': <String>[],
  };

  testWidgets('a driver without a company sends his bank statement', (
    tester,
  ) async {
    final picker = _FakePicker(
      PickedDocumentFile(
        bytes: Uint8List.fromList([0xFF, 0xD8, 1, 2, 3]),
        fileName: 'photo.jpg',
        mediaType: 'image/jpeg',
      ),
    );
    final server = await _pump(
      tester,
      picker,
      profile: alone(['terms', 'driving_license', 'bank_statement']),
    );
    final you = find.byKey(const ValueKey('doc-card-you'));
    final row = find.byKey(const ValueKey('doc-row-drv_1-bank_statement'));
    expect(find.descendant(of: you, matching: row), findsOneWidget);
    // Its name today, as for a company's owner.
    for (final (country, language, name) in const [
      ('SE', 'en', 'Company bank account statement'),
      ('SE', 'sv', 'Kontobevis'),
      ('SE', 'fr', 'Relevé bancaire de l’entreprise'),
      ('FR', 'en', 'Company bank details (RIB)'),
      ('FR', 'sv', 'Företagets bankuppgifter (RIB)'),
      ('FR', 'fr', 'RIB de la société'),
    ]) {
      expect(
        OnboardingSettings.shownName(
          'bank_statement',
          language,
          country: country,
        ),
        name,
      );
    }
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('guide-upload')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('doc-pick-gallery')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    final sent = latin1.decode(server.uploads.single.bodyBytes);
    expect(sent, contains('name="type"\r\n\r\nbank_statement'));
    expect(
      find.descendant(
        of: row,
        matching: find.text(tr.swDocumentStatusInReview),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a company\'s driver has no row for a bank statement', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakePicker(null),
      profile: alone(['terms', 'driving_license'], role: 'member'),
    );
    expect(
      find.byKey(const ValueKey('doc-row-drv_1-driving_license')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('doc-row-drv_1-bank_statement')),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('tap a needed car document, choose a photo: multipart upload '
      'with the vehicle as owner, the row turns In review', (tester) async {
    final picker = _FakePicker(
      PickedDocumentFile(
        bytes: Uint8List.fromList([0xFF, 0xD8, 1, 2, 3]),
        fileName: 'photo.jpg',
        mediaType: 'image/jpeg',
      ),
    );
    final server = await _pump(tester, picker);
    final row = find.byKey(
      const ValueKey('doc-row-veh_1-vehicle_registration'),
    );
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    // Owner item 4: the upload guide first, one Upload button.
    await tester.tap(find.byKey(const ValueKey('guide-upload')));
    await tester.pumpAndSettle();
    expect(find.text(tr.docChooseHow), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('doc-pick-gallery')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(picker.calls, ['gallery']);
    final upload = server.uploads.single;
    expect(upload.headers['content-type'], startsWith('multipart/form-data'));
    expect(
      latin1.decode(upload.bodyBytes),
      contains('name="type"\r\n\r\nvehicle_registration'),
    );
    expect(
      latin1.decode(upload.bodyBytes),
      contains('name="ownerId"\r\n\r\nveh_1'),
    );
    expect(latin1.decode(upload.bodyBytes), contains('filename="photo.jpg"'));
    expect(
      find.descendant(
        of: row,
        matching: find.text(tr.swDocumentStatusInReview),
      ),
      findsOneWidget,
    );
    expect(find.text(tr.docUploaded), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a file over 10 MB is refused before it is sent', (tester) async {
    final picker = _FakePicker(
      PickedDocumentFile(
        bytes: Uint8List(10485761),
        fileName: 'big.pdf',
        mediaType: 'application/pdf',
      ),
    );
    final server = await _pump(tester, picker);
    final row = find.byKey(const ValueKey('doc-row-drv_1-profile_photo'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('guide-upload')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('doc-pick-file')));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(server.uploads, isEmpty);
    expect(find.text(tr.docFileTooLarge), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
