import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';

/// Job 4 step 6b (contract v0.18.202 `SupportTicket.origin`): a message
/// from Movera is a ticket opened by Movera; the driver answers in its
/// chat while it is open; a closed one says so instead of the box.
void main() {
  late Map<String, Object?> ticket;
  late List<http.Request> posts;
  late http.Response Function(http.Request) onWrite;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  setUp(() {
    DriverAppTexts.language = 'en';
    posts = [];
    ticket = {
      'ticketId': 'T-1',
      'subject': 'Nytt i appen',
      'category': 'other',
      'status': 'pending',
      'origin': 'movera',
      'messages': [
        {'from': 'support', 'text': 'Nytt: bokade resor i kalendern.'},
      ],
    };
    onWrite = (request) {
      final text = (jsonDecode(request.body) as Map)['text'];
      ticket = {
        ...ticket,
        'status': 'open',
        'messages': [
          ...(ticket['messages']! as List),
          {'from': 'driver', 'text': text},
        ],
      };
      return json(200, ticket);
    };
  });

  ServerSupportTickets tickets() => ServerSupportTickets(
    api: ApiClient(
      client: MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path == '/api/v1/support/tickets/T-1') {
          return json(200, ticket);
        }
        if (request.method == 'GET' &&
            request.url.path == '/api/v1/support/tickets') {
          return json(200, {
            'items': [ticket],
          });
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/support/tickets/T-1/messages') {
          posts.add(request);
          return onWrite(request);
        }
        return json(404, {'code': 'not_found', 'message': 'x'});
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );

  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: LiveSupportInbox(tickets: tickets(), openTicketId: 'T-1'),
      ),
    );
    await tester.pumpAndSettle();
  }

  final closedLine = find.byKey(const ValueKey('live-ticket-closed-by-movera'));
  final box = find.byKey(const ValueKey('live-ticket-reply'));

  test('origin is read; a ticket without it was opened by a person', () {
    expect(ServerTicket.fromJson(ticket.cast()).fromMovera, isTrue);
    expect(
      ServerTicket.fromJson({...ticket, 'origin': null}.cast()).fromMovera,
      isFalse,
    );
  });

  testWidgets('an open Movera ticket shows the reply box and sending works', (
    tester,
  ) async {
    await open(tester);
    expect(box, findsOneWidget);
    expect(closedLine, findsNothing);
    await tester.enterText(box, 'Tack!');
    await tester.tap(find.byKey(const ValueKey('live-ticket-reply-send')));
    await tester.pumpAndSettle();
    expect(posts, hasLength(1));
    expect(find.text('Tack!'), findsOneWidget);
  });

  testWidgets('a closed Movera ticket shows "closed by Movera" instead of '
      'the box', (tester) async {
    ticket = {...ticket, 'status': 'closed'};
    await open(tester);
    expect(closedLine, findsOneWidget);
    expect(find.text(tr.supportClosedByMovera), findsOneWidget);
    expect(box, findsNothing);
    expect(find.byKey(const ValueKey('live-ticket-comment')), findsNothing);
  });

  testWidgets('409 ticket_closed on send: the line replaces the box and the '
      'typed text stays visible', (tester) async {
    onWrite = (_) => json(409, {
      'code': 'invalid_transition',
      'reason': 'ticket_closed',
      'message': 'closed',
    });
    await open(tester);
    await tester.enterText(box, 'Hej, en fråga till');
    await tester.tap(find.byKey(const ValueKey('live-ticket-reply-send')));
    await tester.pumpAndSettle();
    expect(closedLine, findsOneWidget);
    expect(box, findsNothing);
    expect(find.text('Hej, en fråga till'), findsOneWidget);
  });

  testWidgets('a Movera ticket shows Movera and the green M as the sender', (
    tester,
  ) async {
    await open(tester);
    final sender = find.byKey(const ValueKey('live-ticket-sender-movera'));
    expect(sender, findsOneWidget);
    expect(
      find.descendant(of: sender, matching: find.text('Movera')),
      findsOneWidget,
    );
    final m = find.descendant(of: sender, matching: find.text('M'));
    expect(m, findsOneWidget);
    expect(tester.widget<Text>(m).style!.color, const Color(0xFF1C6B45));
  });
}
