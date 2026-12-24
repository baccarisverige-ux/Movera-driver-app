// Owner 2026-12-23 (ANSWERS 19:25, item 4): the app started without a
// connection. Each page that reads the server when it opens says what is
// wrong (no connection), and when the connection is back it fills by itself,
// without a tap, while the page is open.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/vehicles/live_vehicles_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../large_text_walk/large_text_live_pages.dart' as walk;

bool online = false;
int calls = 0;

http.Client client() => MockClient((request) async {
  calls++;
  if (!online) throw http.ClientException('Failed host lookup');
  // A fresh copy: the request given here is already finalized.
  final copy = http.Request(request.method, request.url)
    ..headers.addAll(request.headers)
    ..bodyBytes = request.bodyBytes;
  return walk.liveClient().send(copy).then(http.Response.fromStream);
});

ApiClient api() => ApiClient(
  client: client(),
  baseUri: Uri.parse('https://api.test.movera.se'),
  tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
);

DriverAccountSession session() {
  final s = DriverAccountSession(repository: DriverAccountRepository(api()));
  final profile = walk.liveSession().account!;
  return s..replace(profile);
}

String texts(WidgetTester t) => find
    .byType(Text)
    .evaluate()
    .map(
      (e) =>
          (e.widget as Text).data ??
          (e.widget as Text).textSpan?.toPlainText() ??
          '',
    )
    .where((s) => s.trim().isNotEmpty)
    .join(' | ');

void main() {
  final pages = <String, Widget Function()>{
    'MyFleet': () => MyFleetScreen(account: session()),
    'LiveDocuments': () => LiveDocumentsScreen(account: session()),
    'LiveVehicles': () => LiveVehiclesScreen(account: session()),
    'LiveSupport': () =>
        LiveSupportInbox(tickets: ServerSupportTickets(api: api())),
  };
  for (final e in pages.entries) {
    for (final language in const ['sv', 'fr', 'en']) {
      testWidgets('${e.key} $language', (t) async {
        SharedPreferences.setMockInitialValues({});
        DriverAppTexts.language = language;
        addTearDown(() => DriverAppTexts.language = 'en');
        online = false;
        calls = 0;
        await t.binding.setSurfaceSize(const Size(390, 844));
        await t.pumpWidget(MaterialApp(home: e.value()));
        await t.pump(const Duration(seconds: 2));
        expect(
          texts(t),
          contains(tr.authErrOffline),
          reason: '${e.key} offline: it says there is no connection',
        );
        online = true;
        for (var i = 0; i < 60; i++) {
          await t.pump(const Duration(seconds: 1));
        }
        expect(
          texts(t),
          isNot(contains(tr.authErrOffline)),
          reason: '${e.key}: back by itself 60 s after the connection',
        );
        expect(find.text(tr.supportCouldNotLoadRetry), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(minutes: 5));
      });
    }
  }

  testWidgets('hidden, it does not try again; back on screen, it does', (
    t,
  ) async {
    online = false;
    calls = 0;
    DriverAppTexts.language = 'en';
    await t.pumpWidget(MaterialApp(home: MyFleetScreen(account: session())));
    await t.pump(const Duration(seconds: 2));
    expect(texts(t), contains(tr.authErrOffline));
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    online = true;
    final before = calls;
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(calls, before, reason: 'hidden: no tries (battery and data)');
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(texts(t), isNot(contains(tr.authErrOffline)));
    await t.pumpWidget(const SizedBox());
  });
}
