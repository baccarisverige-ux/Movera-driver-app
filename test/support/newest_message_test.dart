import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SC-14: the support chat opens at the newest message, follows a new
/// answer at the end, and does not jump when the driver has scrolled up.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  var messages = <Map<String, Object?>>[];

  void say(int n, [String? text]) => messages.add({
    'messageId': 'm$n',
    'from': n.isOdd ? 'driver' : 'support',
    'text': text ?? 'Message $n',
    'at': '2026-12-22T10:00:00Z',
  });

  Map<String, Object?> ticket() => {
    'ticketId': 'tkt_1',
    'category': 'account',
    'subject': 'My question',
    'status': 'open',
    'messages': messages,
  };

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<void> open(WidgetTester tester, int count, {String? text}) async {
    tester.view
      ..physicalSize = const Size(393, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    messages = [];
    for (var n = 1; n <= count; n++) {
      say(n, text);
    }
    final tickets = ServerSupportTickets(
      api: ApiClient(
        client: MockClient((request) async {
          final path = request.url.path;
          if (request.method == 'POST') {
            say(13);
            return json(ticket(), 201);
          }
          if (path.endsWith('/support/topics')) {
            return json({'country': 'SE', 'topics': supportTopics});
          }
          if (path.endsWith('/support/tickets')) {
            return json({
              'items': [ticket()],
              'nextCursor': null,
            });
          }
          return json(ticket());
        }),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: LiveSupportInbox(tickets: tickets)),
    );
    await tester.pumpAndSettle();
    final row = find.text('My question');
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, int n) async {
    say(n);
    ForegroundNotices.instance.received(const {});
    await tester.pumpAndSettle();
  }

  final chat = find.ancestor(
    of: find.text('Message 2', skipOffstage: false),
    matching: find.byType(Scrollable),
  );
  double left(WidgetTester tester) {
    final p = tester.state<ScrollableState>(chat.first).position;
    return p.maxScrollExtent - p.pixels;
  }

  testWidgets('opens at the newest message, from the first frame', (
    tester,
  ) async {
    await open(tester, 12);
    expect(find.text('Message 12').hitTestable(), findsOneWidget);
    expect(find.text('Message 1').hitTestable(), findsNothing);
    expect(left(tester), 0);
  });

  testWidgets('at the end it follows a new answer', (tester) async {
    await open(tester, 12);
    for (var n = 13; n <= 16; n++) {
      await answer(tester, n);
      expect(find.text('Message $n').hitTestable(), findsOneWidget);
      expect(left(tester), 0);
    }
  });

  testWidgets('scrolled up, a new answer moves nothing', (tester) async {
    await open(tester, 12);
    await tester.drag(chat.first, const Offset(0, 300));
    await tester.pumpAndSettle();
    final seen = find.text('Message 6');
    final at = tester.getTopLeft(seen).dy;
    await answer(tester, 13);
    expect(tester.getTopLeft(seen).dy, at);
    // Back at the end, the next one is followed again.
    await tester.drag(chat.first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    await answer(tester, 14);
    expect(find.text('Message 14').hitTestable(), findsOneWidget);
  });

  testWidgets('his own message is shown, also from higher up', (tester) async {
    await open(tester, 12);
    await tester.drag(chat.first, const Offset(0, 300));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('live-ticket-reply')),
      'Message 13',
    );
    await tester.tap(find.byKey(const ValueKey('live-ticket-reply-send')));
    await tester.pumpAndSettle();
    expect(find.text('Message 13').hitTestable(), findsOneWidget);
    expect(left(tester), 0);
  });

  testWidgets('the keyboard keeps the newest message in sight', (tester) async {
    await open(tester, 12);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    expect(find.text('Message 12').hitTestable(), findsOneWidget);
  });

  testWidgets(
    'a short chat stands over the field; one long message is read from '
    'its beginning',
    (tester) async {
      await open(tester, 2);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('live-ticket-reply'))).dy -
            tester.getBottomLeft(find.text('Message 2')).dy,
        closeTo(60, 2),
      );
      await tester.pumpWidget(const SizedBox());
      await open(tester, 1, text: List.filled(400, 'word').join(' '));
      final p = tester
          .state<ScrollableState>(
            find
                .ancestor(
                  of: find.textContaining('word word'),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(p.maxScrollExtent, greaterThan(0));
      expect(p.pixels, 0);
    },
  );
}
