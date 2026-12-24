import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/history/trip_history.dart';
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
        if (request.url.path.endsWith('/support/tickets/tkt_1')) {
          return _json({
            'ticketId': 'tkt_1',
            'subject': 'Missing payout',
            'category': 'payment',
            'status': 'open',
            'messages': [
              {
                'from': 'driver',
                'text': 'Hi! My payout for last week has not come.',
              },
              {
                'from': 'support',
                'text': 'Hi! We are checking it now.',
                'supportName': 'Anna',
              },
              {'from': 'driver', 'text': 'Thanks!'},
            ],
          });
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
    // Owner 24 Dec 12:38: Lost or found item asks for the ride first now
    // (test/audit/support_ride_card_test.dart); a topic without a ride.
    await t.ensureVisible(_key('support-topic-payment'));
    await t.tap(_key('support-topic-payment'));
    await t.pumpAndSettle();
    expect(_key('live-ticket-send'), findsOneWidget);
    // wsup2: the chosen topic is the page's title, no topic list.
    expect(_key('live-ticket-category'), findsNothing);
    expect(find.text(tr.supportTopicPayment), findsWidgets);
    await designShot(t, key, 'wsup2-built-form');
  });

  testWidgets('the conversation (wsup2, right): bubbles, reply, Send', (
    t,
  ) async {
    final key = await pumpDesignPage(
      t,
      LiveSupportInbox(tickets: _Server().tickets),
    );
    await t.pumpAndSettle();
    await t.tap(_key('live-ticket-tkt_1'));
    await t.pumpAndSettle();
    expect(find.text('Missing payout'), findsOneWidget);
    expect(find.text('Thanks!'), findsOneWidget);
    expect(_key('live-ticket-reply'), findsOneWidget);
    expect(_key('live-ticket-reply-send'), findsOneWidget);
    await designShot(t, key, 'wsup2-built-chat');
    // The back arrow goes back to Support.
    await t.tap(find.byTooltip('Back').last);
    await t.pumpAndSettle();
    expect(_key('live-ticket-new'), findsOneWidget);
  });

  testWidgets('"Problem with a ride": the trip picker first; the picked trip '
      'goes with the ticket, back writes nothing', (t) async {
    Widget picker() => Builder(
      builder: (context) => Scaffold(
        body: Column(
          children: [
            TextButton(
              key: const ValueKey('pick'),
              onPressed: () => Navigator.of(context).pop(
                const TripHistoryRecord(
                  tripId: 'trip_42',
                  riderName: '',
                  whenLabel: '',
                  pickup: '',
                  dropoff: '',
                  fare: '',
                  category: '',
                ),
              ),
              child: const Text('pick'),
            ),
            TextButton(
              key: const ValueKey('back'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('back'),
            ),
          ],
        ),
      ),
    );
    await pumpDesignPage(
      t,
      LiveSupportInbox(tickets: _Server().tickets, tripPicker: picker),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(_key('support-topic-ride_dispute'));
    await t.tap(_key('support-topic-ride_dispute'));
    await t.pumpAndSettle();
    await t.tap(_key('back'));
    await t.pumpAndSettle();
    expect(_key('live-ticket-send'), findsNothing);

    await t.tap(_key('support-topic-ride_dispute'));
    await t.pumpAndSettle();
    await t.tap(_key('pick'));
    await t.pumpAndSettle();
    expect(_key('live-ticket-send'), findsOneWidget);
    expect(_key('live-ticket-category'), findsNothing);
  });
}
