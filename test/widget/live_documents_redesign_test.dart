import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';

/// Owner 2026-11-29 "Yes, build": the Dokument screen redesign. No file
/// name under a document, the status as a small label with a dot in the
/// mockup's colours, a Solar icon per document.
const _profile = {
  'driverId': 'drv_1',
  'accountStatus': 'on_hold',
  'onlineStatus': 'offline',
  'firstName': 'Eva',
  'accountType': 'individual',
  'country': 'SE',
  'zoneIds': ['Z001'],
  'categoryIds': [],
  'documents': [
    {'documentId': 'doc_t', 'type': 'terms', 'status': 'approved'},
  ],
  'requiredDocuments': [
    'terms',
    'info_session',
    'driving_license',
    'profile_photo',
    'taxi_driver_license',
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
      return json({'items': []});
    case DriverAccountRepository.documentsPath:
      return json({
        'items': [
          {
            'documentId': 'doc_p',
            'ownerId': 'drv_1',
            'type': 'profile_photo',
            'status': 'in_review',
            'fileName': 'IMG_2041.jpg',
            'version': 1,
          },
          {
            'documentId': 'doc_dl',
            'ownerId': 'drv_1',
            'type': 'driving_license',
            'status': 'rejected',
            'reviewNote': 'Blurry photo',
            'fileName': 'license.pdf',
            'version': 2,
          },
        ],
      });
  }
  return http.Response('{"code":"not_found","message":"x"}', 404);
});

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final session = DriverAccountSession(
    repository: DriverAccountRepository(
      ApiClient(
        client: _client(),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    ),
  );
  await tester.pumpWidget(
    MaterialApp(home: LiveDocumentsScreen(account: session)),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

// The approved picture wdoc1 (24 Dec 2026): the status word alone, in
// the shared colours; the solid Solar icon of the type, grey.
const _green = Color(0xFF2F8F55);
const _amber = Color(0xFFB0700B);
const _red = Color(0xFFC2352A);
const _neutral = Color(0xFF5B5F68);
const _grey = Color(0xFF777C86);

Color? _labelColor(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label).first).style?.color;

void main() {
  testWidgets('no file name under a document', (tester) async {
    await _pump(tester);
    expect(find.text('IMG_2041.jpg'), findsNothing);
    expect(find.text('license.pdf'), findsNothing);
    // The rejection note still shows: grey under the name, the status
    // word "Rejected" in red (wdoc1).
    expect(tester.widget<Text>(find.text('Blurry photo')).style?.color, _grey);
    expect(_labelColor(tester, tr.swDocumentStatusRejected), _red);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the status is a word in the picture colours, no dot', (
    tester,
  ) async {
    await _pump(tester);
    expect(_labelColor(tester, tr.swDocumentStatusApproved), _green);
    expect(_labelColor(tester, tr.swDocumentStatusInReview), _amber);
    expect(_labelColor(tester, tr.swDocumentStatusWaitingForMovera), _amber);
    expect(_labelColor(tester, tr.swDocumentStatusRejected), _red);
    expect(_labelColor(tester, tr.swDocumentStatusNeeded), _neutral);
    expect(find.byKey(const ValueKey('doc-dot-approved')), findsNothing);
    expect(find.byKey(const ValueKey('doc-status-approved')), findsOneWidget);
    // A solid Solar icon per document, in one white band.
    expect(find.byType(SvgPicture), findsWidgets);
    expect(find.byKey(const ValueKey('doc-card-you')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
