import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';

/// The app of today against a server that already sends the new support
/// fields (`auto`, `unread`, stars): nothing breaks, and an automatic
/// message without a name is from "Movera Support".
void main() {
  final ticket = {
    'ticketId': 'T-1',
    'subject': 'Hello',
    'category': 'help',
    'status': 'resolved',
    'origin': 'person',
    'unread': true,
    'feedback': {'stars': 5, 'at': '2026-12-22T10:00:00Z'},
    'messages': [
      {'from': 'driver', 'text': 'First'},
      {'from': 'support', 'text': 'We got it', 'auto': 'received'},
      {
        'from': 'support',
        'text': 'I am here',
        'auto': 'started',
        'supportName': 'Ada',
      },
      {'from': 'support', 'text': 'Bye', 'auto': 'finished'},
    ],
  };

  testWidgets('new fields do not break the list or the ticket', (tester) async {
    final tickets = ServerSupportTickets(
      api: ApiClient(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode(
              request.url.path.endsWith('/T-1')
                  ? ticket
                  : {
                      'items': [ticket],
                      'nextCursor': null,
                    },
            ),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: LiveSupportInbox(tickets: tickets)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('live-ticket-T-1')));
    await tester.pumpAndSettle();
    for (final text in ['First', 'We got it', 'I am here', 'Bye']) {
      expect(find.text(text), findsOneWidget);
    }
    // The top bar: her name, "Movera Support" under it.
    expect(find.text(tr.supportMovera), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
