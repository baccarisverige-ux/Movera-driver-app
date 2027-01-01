import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';

import 'rides_b_harness.dart';

/// Documents and the upload guide in the new design (approved picture
/// wdoc1): the server's lists with the status words in their colours, a
/// tap opens the guide; the guide's Upload button chooses how.
const _profile = {
  'driverId': 'drv_1',
  'accountStatus': 'on_hold',
  'onlineStatus': 'offline',
  'firstName': 'Test',
  'accountType': 'fleet',
  'country': 'SE',
  'zoneIds': ['Z001'],
  'categoryIds': [],
  'fleet': {
    'fleetId': 'flt_1',
    'name': 'Test AB',
    'role': 'owner',
    'status': 'pending',
  },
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
            'fleetId': 'flt_1',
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

DriverAccountSession _session() => DriverAccountSession(
  repository: DriverAccountRepository(
    ApiClient(
      client: _client(),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  ),
);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadDesignFonts);
  // The driving licence ends 2027-06-30: counted from a fixed day, it
  // stays "approved" (not "expiring" from 2027-05-31).
  setUp(() => LiveDocumentsScreen.debugNow = DateTime.utc(2026, 12, 30));
  tearDown(() => LiveDocumentsScreen.debugNow = null);

  testWidgets('the picture, Documents (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(
      t,
      LiveDocumentsScreen(account: _session()),
    );
    await _settle(t);
    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Car ABC 123'), findsOneWidget);
    expect(find.text('The photo is blurred.'), findsOneWidget);
    expect(find.byKey(const ValueKey('doc-status-approved')), findsOneWidget);
    expect(find.byKey(const ValueKey('doc-status-rejected')), findsOneWidget);
    expect(find.byKey(const ValueKey('doc-status-in_review')), findsOneWidget);
    expect(find.byKey(const ValueKey('doc-status-needed')), findsNWidgets(2));
    await designShot(t, key, 'wdoc1-left-built');
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a tap on a document opens its upload guide, as before', (
    t,
  ) async {
    await pumpDesignPage(t, LiveDocumentsScreen(account: _session()));
    await _settle(t);
    await t.tap(
      find.byKey(const ValueKey('doc-row-drv_1-taxi_driver_license')),
    );
    await _settle(t);
    expect(find.byType(UploadGuideScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('guide-upload')), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the picture, upload guide (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(
      t,
      UploadGuideScreen(
        type: 'driving_license',
        ownerId: 'drv_1',
        isCar: false,
        country: 'SE',
        status: 'approved',
        expiresAt: DateTime.utc(2027, 6, 30, 12),
      ),
    );
    expect(find.byKey(const ValueKey('guide-status')), findsOneWidget);
    expect(find.byKey(const ValueKey('guide-tips')), findsOneWidget);
    await designShot(t, key, 'wdoc1-right-built');
    // The tips still open and close.
    await t.tap(find.byKey(const ValueKey('guide-tips')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('guide-tips')));
    await t.pumpAndSettle();
  });

  testWidgets('Upload in the demo still says it is not available', (t) async {
    await pumpDesignPage(
      t,
      const UploadGuideScreen(
        type: 'driving_license',
        ownerId: '',
        isCar: false,
        country: 'SE',
      ),
    );
    await t.ensureVisible(find.byKey(const ValueKey('guide-upload')));
    await t.tap(find.byKey(const ValueKey('guide-upload')));
    await t.pump();
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
