import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';

import '../design/design_pages_harness.dart';
import 'real_server.dart';

/// No demo: the support conversation in Notifications against a
/// movera-server on this computer (see [RealServer]). The driver writes,
/// a support person answers from the admin side
/// (`MOVERA_E2E_SUPPORT`: his access token there), the driver reads it.
/// The push itself needs a phone: its content is handed over.
void main() {
  final server = RealServer.fromEnvironment();
  final support = Platform.environment['MOVERA_E2E_SUPPORT'];

  setUpAll(loadDesignFonts);

  Future<void> answer(Uri base, String ticketId, String text) async {
    final client = HttpClient();
    try {
      final request = await client.openUrl(
        'POST',
        base.resolve('/api/v1/admin/tickets/$ticketId/reply'),
      );
      request.headers
        ..set('X-Api-Version', '0.5')
        ..set('Content-Type', 'application/json')
        ..set('Authorization', 'Bearer $support')
        ..set(
          'Idempotency-Key',
          'e2e-${DateTime.now().microsecondsSinceEpoch}',
        );
      request.add(utf8.encode(jsonEncode({'text': text})));
      final response = await request.close();
      await response.drain<void>();
      expect(response.statusCode, 200);
    } finally {
      client.close();
    }
  }

  testWidgets(
    'he writes: the conversation stands in Notifications; support answers: '
    'the same row is new; a tap opens the answer; read after it',
    (tester) async {
      final home = server!;
      late LiveDriverServices live;
      late DriverAccountSession session;
      late ServerTicket sent;
      const subject = 'Wrong drop-off address';
      // The server gives the same words within a minute one ticket.
      final text =
          'The address was wrong (${DateTime.now().millisecondsSinceEpoch}).';
      await tester.runAsync(() async {
        await loadDeferredScreens();
        live = await home.signIn(const StillGps(GeoPoint(59.33, 18.06)));
        LiveDriverServices.instance = live;
        // Unread notices of earlier runs would stand above his row.
        await home.sql(
          'update notifications set read_at=now() where read_at is null',
        );
        session = DriverAccountSession(
          repository: DriverAccountRepository(live.api),
        );
        sent = await ServerSupportTickets(
          api: live.api,
        ).open(category: 'help', subject: subject, text: text);
      });
      addTearDown(() => LiveDriverServices.instance = null);
      final row = find.byKey(ValueKey('notification-ticket-${sent.id}'));
      final dot = find.byKey(ValueKey('notification-unread-ticket-${sent.id}'));

      final key = await pumpDesignPage(
        tester,
        ServerNotificationsScreen(account: session),
      );
      await realUntil(tester, () => row.evaluate().isNotEmpty, 'his row, All');
      final messages = find.byKey(
        const ValueKey('notifications-chip-messages'),
      );
      await tester.ensureVisible(messages);
      await realTime(tester, 5);
      await tester.tap(messages);
      await realTime(tester, 20);
      expect(row, findsOneWidget);
      expect(dot, findsNothing);
      expect(
        find.descendant(of: row, matching: find.text(subject)),
        findsOneWidget,
      );
      await designShot(tester, key, 'real-notifications-sent');
      // Reading the list read nothing at the server.
      expect(home.asked, contains('GET /api/v1/support/tickets'));
      expect(
        home.asked,
        isNot(contains('GET /api/v1/support/tickets/${sent.id}')),
      );

      await tester.runAsync(
        () => answer(home.base, sent.id, 'Hi! We are checking it now.'),
      );
      ForegroundNotices.instance.received({'kind': 'support_reply'});
      await realUntil(tester, () => dot.evaluate().isNotEmpty, 'the dot');
      await realTime(tester, 10);
      expect(row, findsOneWidget);
      expect(
        find.byKey(const ValueKey('notifications-chip-badge-messages')),
        findsOneWidget,
      );
      await designShot(tester, key, 'real-notifications-answered');

      await tester.tap(row);
      await realUntil(
        tester,
        () => find.text('Hi! We are checking it now.').evaluate().isNotEmpty,
        'the answer in the conversation',
      );
      expect(find.text(text), findsOneWidget);
      await realTime(tester, 10);
      await designShot(tester, key, 'real-conversation');

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator.pop();
      await realTime(tester, 8);
      navigator.pop();
      await realTime(tester, 25);
      expect(row, findsOneWidget);
      expect(dot, findsNothing);
      final unread = await tester.runAsync(
        () => home.sql(
          "select count(*) from notifications where read_at is null "
          "and data->>'ticketId'='${sent.id}'",
        ),
      );
      expect(unread, '0');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
      await live.dispose();
      await tester.pump(const Duration(seconds: 30));
    },
    skip: server == null || support == null,
  );
}
