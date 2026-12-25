// W1-17: the driver's emergency contacts live on the server and a save sends
// the whole list. So the list is only ever sent on top of the server's own
// list, read in this session: after a read that failed, the page says so,
// keeps the phone's copy to call from, and sends nothing.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/settings/server_settings_sync.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/storage/local_write_session.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _anna = {'name': 'Anna', 'phone': '+46701111111', 'relation': 'Family'};
const _bo = {'name': 'Bo', 'phone': '+46702222222', 'relation': 'Friend'};

void main() {
  late Map<String, dynamic> onServer;
  late List<String> calls;
  late bool readFails;
  late bool signedIn;

  setUp(() {
    onServer = {
      'items': [_anna, _bo],
      'updatedAt': '2026-12-01T10:00:00Z',
    };
    calls = [];
    readFails = false;
    signedIn = true;
    SharedPreferences.setMockInitialValues({});
    SettingsRepository.remote = ServerSettingsSync(
      signedIn: () async => signedIn,
      api: ApiClient(
        client: MockClient((request) async {
          calls.add(request.method);
          if (request.method == 'GET' && readFails) {
            return http.Response(
              jsonEncode({
                'code': 'unavailable',
                'message': 'x',
                'requestId': 'r',
                'retryable': true,
              }),
              503,
            );
          }
          if (request.method == 'PUT') {
            onServer = {
              ...jsonDecode(request.body) as Map<String, dynamic>,
              'updatedAt': '2026-12-25T10:00:00Z',
            };
          }
          return http.Response(jsonEncode(onServer), 200);
        }),
        baseUri: Uri.parse('https://api.example.test'),
        tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
      ),
    );
  });
  tearDown(() => SettingsRepository.remote = null);

  List<Object?> namesOnServer() => [
    for (final item in onServer['items'] as List) (item as Map)['name'],
  ];

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, child) => MaterialApp(home: child),
        child: EmergencyContactsScreen(repository: SettingsRepository()),
      ),
    );
    await tester.pumpAndSettle();
  }

  final add = find.byKey(const ValueKey('add-emergency-contact'));
  final retry = find.text('Could not load trusted contacts — Retry');

  Future<void> addCarl(WidgetTester tester) async {
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    if (find.byType(TextFormField).evaluate().isEmpty) return;
    await tester.enterText(find.byType(TextFormField).at(0), 'Carl');
    await tester.enterText(find.byType(TextFormField).at(1), '+46703333333');
    await tester.tap(find.text('Save contact'));
    await tester.pumpAndSettle();
  }

  testWidgets('the server cannot be read: the page says so and adding sends '
      'nothing; after Retry the new contact joins the server\'s list', (
    tester,
  ) async {
    readFails = true;
    await open(tester);
    await addCarl(tester);
    expect(namesOnServer(), ['Anna', 'Bo']);
    expect(calls, isNot(contains('PUT')));
    expect(retry, findsOneWidget);
    expect(tester.widget<MoveraRow>(add).onTap, isNull);

    readFails = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(find.text('Anna'), findsOneWidget);
    await addCarl(tester);
    expect(namesOnServer(), ['Anna', 'Bo', 'Carl']);
    expect(find.text('Carl'), findsOneWidget);
  });

  testWidgets('the phone\'s copy stays on the page to call from while the '
      'server cannot be read', (tester) async {
    await SettingsRepository().read('contacts');
    readFails = true;
    await open(tester);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('Bo'), findsOneWidget);
    expect(find.byTooltip('Call Anna'), findsOneWidget);
    expect(retry, findsOneWidget);
  });

  testWidgets('a page that opened before the server could be asked reads the '
      'list before it saves', (tester) async {
    signedIn = false;
    await open(tester);
    expect(calls, isEmpty);
    signedIn = true;
    await addCarl(tester);
    expect(calls, ['GET', 'PUT']);
    expect(namesOnServer(), ['Anna', 'Bo', 'Carl']);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('Carl'), findsOneWidget);
  });

  testWidgets('that read fails: the save fails with its own words and nothing '
      'is sent', (tester) async {
    signedIn = false;
    await open(tester);
    signedIn = true;
    readFails = true;
    await addCarl(tester);
    expect(find.text('Contact could not be saved. Retry.'), findsOneWidget);
    expect(calls, isNot(contains('PUT')));
    expect(namesOnServer(), ['Anna', 'Bo']);
    readFails = false;
    await tester.tap(find.text('Save contact'));
    await tester.pumpAndSettle();
    expect(namesOnServer(), ['Anna', 'Bo', 'Carl']);
  });

  testWidgets('a number the page does not show stays on the server when '
      'another contact is added', (tester) async {
    onServer = {
      'items': [
        _anna,
        {'name': 'Work', 'phone': '12345'},
      ],
      'updatedAt': '2026-12-01T10:00:00Z',
    };
    await open(tester);
    await addCarl(tester);
    expect(namesOnServer(), ['Anna', 'Work', 'Carl']);
  });

  test('whoever saves: the list never goes out before the server\'s list was '
      'read in this session', () async {
    final rows = {
      'rows': [
        {'name': 'Carl', 'phone': '+46703333333'},
      ],
    };
    await expectLater(
      SettingsRepository().save('contacts', rows),
      throwsA(anything),
    );
    expect(calls, isEmpty);
    await SettingsRepository().read('contacts');
    await SettingsRepository().save('contacts', rows);
    expect(namesOnServer(), ['Carl']);
    // The next driver on this phone starts afresh.
    calls.clear();
    LocalWriteSession.beginCleanup();
    LocalWriteSession.endCleanup();
    await expectLater(
      SettingsRepository().save('contacts', rows),
      throwsA(anything),
    );
    expect(calls, isEmpty);
  });
}
