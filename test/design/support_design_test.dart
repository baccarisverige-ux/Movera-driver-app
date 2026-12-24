import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Support in the new design (approved picture wsup1): the card, the
/// driver's tickets, the topics as rows; the card and a topic open the same
/// write form as before, a topic with that topic chosen.
class _Server {
  int topicReads = 0;

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  ServerSupportTickets get tickets => ServerSupportTickets(
    api: ApiClient(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/support/topics')) {
          topicReads++;
          return _json({'country': 'SE', 'topics': supportTopics});
        }
        return _json({
          'items': [
            {
              'ticketId': 'tkt_1',
              'subject': 'Missing payout',
              'category': 'payment',
              'status': 'open',
              'unread': true,
            },
          ],
          'nextCursor': null,
        });
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

Finder _key(String name) => find.byKey(ValueKey<String>(name));

void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the picture (393 x 852, en)', (t) async {
    final server = _Server();
    final key = await pumpDesignPage(
      t,
      LiveSupportInbox(tickets: server.tickets),
    );
    await t.pumpAndSettle();
    expect(find.text('Support'), findsOneWidget);
    expect(find.text('Chat with Movera Support'), findsOneWidget);
    expect(find.text('Write to Movera'), findsOneWidget);
    expect(find.text('Missing payout'), findsOneWidget);
    expect(_key('live-ticket-unread-tkt_1'), findsOneWidget);
    for (final topic in supportTopics) {
      expect(_key('support-topic-$topic'), findsOneWidget, reason: topic);
    }
    await designShot(t, key, 'wsup1-built');
  });

  testWidgets('the card opens the write form, as the old button did', (
    t,
  ) async {
    await pumpDesignPage(t, LiveSupportInbox(tickets: _Server().tickets));
    await t.pumpAndSettle();
    await t.tap(_key('live-ticket-new'));
    await t.pumpAndSettle();
    expect(_key('live-ticket-send'), findsOneWidget);
  });

  testWidgets('a topic opens the write form with that topic chosen', (t) async {
    final key = await pumpDesignPage(
      t,
      LiveSupportInbox(tickets: _Server().tickets),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(_key('support-topic-lost_item'));
    await t.tap(_key('support-topic-lost_item'));
    await t.pumpAndSettle();
    expect(_key('live-ticket-send'), findsOneWidget);
    // wsup2: the chosen topic is the page's title, no topic list.
    expect(_key('live-ticket-category'), findsNothing);
    expect(find.text('Lost item'), findsWidgets);
    await designShot(t, key, 'wsup2-built-form');
  });
}
