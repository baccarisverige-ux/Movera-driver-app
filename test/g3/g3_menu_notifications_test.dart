import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// G3-D1 (moved from g3_deep_decisions_test.dart, job 4): the live side
/// menu opens the server's notifications. Its own file: the screen is
/// loaded on open (deferred) and the VM test isolate keeps one deferred
/// load per test file healthy.
void main() {
  late List<http.Request> seen;
  late Map<String, http.Response Function(http.Request)> routes;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  ApiClient api() => ApiClient(
    client: MockClient((request) async {
      seen.add(request);
      final route = routes['${request.method} ${request.url.path}'];
      return route == null
          ? json(503, {'code': 'unavailable', 'message': 'down'})
          : route(request);
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );

  Future<void> pumpMenu(
    WidgetTester tester, {
    DriverAccountSession? account,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: DriverRuntimeScope(
          session: controller,
          homeBuilder: () => const SizedBox(),
          account: account,
          child: const Scaffold(body: DriverSideMenu()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    seen = [];
    routes = {};
    DriverAppTexts.language = 'en';
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('live: the menu shows the bell\'s unread count and opens '
      'the server list', (tester) async {
    routes['GET /api/v1/notifications'] = (_) => json(200, {'items': []});
    final account = DriverAccountSession(
      repository: DriverAccountRepository(api()),
    )..unreadNotifications.value = 3;
    await pumpMenu(tester, account: account);
    final row = find.ancestor(
      of: find.text('Notifications'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: row.first, matching: find.text('3')),
      findsOneWidget,
    );
    // G3-D6: a live build has no campaign source: never "NEW".
    expect(find.text('NEW'), findsNothing);
    await tester.tap(find.text('Notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(ServerNotificationsScreen), findsOneWidget);
    // Job 4 step 5d: one screen; a live build reads the server, never
    // the demo's list.
    expect(
      tester
          .widget<ServerNotificationsScreen>(
            find.byType(ServerNotificationsScreen),
          )
          .source,
      isNull,
    );
    expect(
      seen.where((r) => r.url.path == '/api/v1/notifications'),
      isNotEmpty,
    );
  });
}
