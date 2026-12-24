import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';

/// Job 19, driver part, the new faults N3, N6, N11, N12 of
/// support-investigation-apps.md (2026-12-22).
class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async =>
      throw StateError('no location in this test');
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// A stand-in for movera-server's tickets. Like the server it knows a
/// repeated write only by its Idempotency-Key.
class _Desk {
  final tickets = <String, Map<String, Object?>>{};
  final _done = <String, http.Response>{};

  /// The next write is carried out, but its answer never reaches the phone.
  bool loseNextAnswer = false;

  /// The key of every write, in order.
  final keys = <String>[];

  /// Every read answers 500.
  bool readsFail = false;

  /// Holds the answer (as it is now) of the next reads until completed.
  Completer<void>? holdReads;

  /// Holds the next write until completed.
  Completer<void>? hold;

  Map<String, Object?> add(String text, {String status = 'open'}) {
    final id = 'tkt_${tickets.length + 1}';
    return tickets[id] = {
      'ticketId': id,
      'category': 'help',
      'subject': 'Hello',
      'status': status,
      'messages': <Object>[
        {'from': 'driver', 'text': text},
      ],
    };
  }

  void answer(String id, String text) {
    tickets[id]!['status'] = 'pending';
    (tickets[id]!['messages']! as List).add({
      'from': 'support',
      'text': text,
      'supportName': 'Ada',
    });
  }

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<http.Response> call(http.Request request) async {
    final parts = request.url.pathSegments;
    if (request.url.path.endsWith('/support/topics')) {
      return _json({'country': 'SE', 'topics': supportTopics});
    }
    if (!parts.contains('tickets')) return http.Response('', 503);
    if (request.method == 'GET') {
      if (readsFail) return http.Response('', 500);
      final now = parts.last == 'tickets'
          ? _json({'items': tickets.values.toList(), 'nextCursor': null})
          : _json(tickets[parts.last]!);
      await holdReads?.future;
      return now;
    }
    await hold?.future;
    final key = request.headers['Idempotency-Key']!;
    keys.add(key);
    final answer = _done[key] ??= () {
      final text = (jsonDecode(request.body) as Map)['text'] as String;
      if (parts.last == 'tickets') return _json(add(text), 201);
      final ticket = tickets[parts[parts.length - 2]]!;
      (ticket['messages']! as List).add({'from': 'driver', 'text': text});
      return _json(ticket, 201);
    }();
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw http.ClientException('connection lost after the server took it');
    }
    return answer;
  }
}

void main() {
  late _Desk desk;
  late ApiClient api;
  setUp(() {
    desk = _Desk();
    api = ApiClient(
      client: MockClient((request) => desk(request)),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
  });
  tearDown(() => LiveDriverServices.instance = null);

  Finder key(String name) => find.byKey(ValueKey<String>(name));

  Future<void> openInbox(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LiveSupportInbox(tickets: ServerSupportTickets(api: api)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester) async {
    await tester.enterText(key('live-ticket-subject'), 'Hello');
    await tester.enterText(key('live-ticket-message'), 'My message');
    await tester.pump();
  }

  testWidgets('N3 (D4): the answer to a new ticket is lost, he taps Send '
      'again: one ticket, not two', (tester) async {
    await openInbox(tester);
    await tester.tap(key('live-ticket-new'));
    await tester.pumpAndSettle();
    await chooseTopic(tester, tr.supportTopicHelp);
    await fill(tester);
    desk.loseNextAnswer = true;
    await tester.tap(key('live-ticket-send'));
    await tester.pumpAndSettle();
    expect(find.text(tr.supportSendFailed), findsOneWidget);
    await tester.tap(key('live-ticket-send'));
    await tester.pumpAndSettle();
    expect(desk.tickets, hasLength(1));
  });

  testWidgets('N3 (D6): the answer to a reply is lost, he taps Send again: '
      'the message is on the ticket once', (tester) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    await tester.enterText(key('live-ticket-reply'), 'My reply');
    desk.loseNextAnswer = true;
    await tester.tap(key('live-ticket-reply-send'));
    await tester.pumpAndSettle();
    expect(find.text(tr.supportReplyFailed), findsOneWidget);
    await tester.tap(key('live-ticket-reply-send'));
    await tester.pumpAndSettle();
    final messages = desk.tickets['tkt_1']!['messages']! as List;
    expect(
      messages.where((m) => (m as Map)['text'] == 'My reply'),
      hasLength(1),
    );
  });

  testWidgets('N3 (D7): the answer to a comment is lost, he taps Send again: '
      'the same key goes out', (tester) async {
    desk.add('First', status: 'resolved');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    await tester.enterText(key('live-ticket-comment'), 'Thanks');
    // Job 14: Send turns on with the next frame (off with no text).
    await tester.pump();
    desk.loseNextAnswer = true;
    await tester.tap(key('live-ticket-comment-send'));
    await tester.pumpAndSettle();
    await tester.tap(key('live-ticket-comment-send'));
    await tester.pumpAndSettle();
    expect(desk.keys, hasLength(2));
    expect(desk.keys.toSet(), hasLength(1));
  });

  testWidgets('N3: another text after a failed send is another message, and '
      'the same words sent twice on purpose are two messages', (tester) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    Future<void> send(String text) async {
      await tester.enterText(key('live-ticket-reply'), text);
      await tester.tap(key('live-ticket-reply-send'));
      await tester.pumpAndSettle();
    }

    desk.loseNextAnswer = true;
    await send('One');
    await send('Two');
    await send('Two');
    // The server refuses one key with two bodies (409 conflict).
    expect(desk.keys.toSet(), hasLength(3));
  });

  testWidgets('N6: the answer comes while the ticket is open (push, then two '
      'minutes): it shows without leaving', (tester) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    desk.answer('tkt_1', 'The answer');
    ForegroundNotices.instance.received(const {
      'kind': 'support_reply',
      'deepLink': 'movera-driver://support/tkt_1',
    });
    for (var s = 0; s < 120; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('The answer'), findsOneWidget);
  });

  testWidgets('N6: back from the ticket, the list shows its new status', (
    tester,
  ) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    desk.answer('tkt_1', 'The answer');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(liveTicketStatus('pending')), findsOneWidget);
  });

  testWidgets('N6: a push while he writes: the answer shows, his text and the '
      'keyboard stay', (tester) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    await tester.enterText(key('live-ticket-reply'), 'Half a repl');
    desk.answer('tkt_1', 'The answer');
    ForegroundNotices.instance.received(const {'kind': 'support_reply'});
    // Every frame: the box is never taken away.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(key('live-ticket-reply'), findsOneWidget);
    }
    expect(find.text('The answer'), findsOneWidget);
    expect(find.text('Half a repl'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('N6: a push whose read fails leaves the ticket on the screen', (
    tester,
  ) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    desk.readsFail = true;
    ForegroundNotices.instance.received(const {'kind': 'support_reply'});
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('N6: an older read that comes late does not take his sent reply '
      'away', (tester) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    final late = desk.holdReads = Completer<void>();
    ForegroundNotices.instance.received(const {'kind': 'support_reply'});
    await tester.pump();
    desk.holdReads = null;
    await tester.enterText(key('live-ticket-reply'), 'My reply');
    await tester.tap(key('live-ticket-reply-send'));
    await tester.pumpAndSettle();
    expect(find.text('My reply'), findsOneWidget);
    late.complete();
    await tester.pumpAndSettle();
    expect(find.text('My reply'), findsOneWidget);
  });

  testWidgets('N6: two pushes close together: the newer read is shown', (
    tester,
  ) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    final first = desk.holdReads = Completer<void>();
    ForegroundNotices.instance.received(const {'kind': 'support_reply'});
    await tester.pump();
    desk.answer('tkt_1', 'The answer');
    final second = desk.holdReads = Completer<void>();
    ForegroundNotices.instance.received(const {'kind': 'support_reply'});
    await tester.pump();
    first.complete();
    await tester.pumpAndSettle();
    second.complete();
    await tester.pumpAndSettle();
    expect(find.text('The answer'), findsOneWidget);
  });

  testWidgets('N6: he comes back to the app (push in the background): the open '
      'ticket is read again', (tester) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    desk.answer('tkt_1', 'The answer');
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('The answer'), findsOneWidget);
  });

  testWidgets('N11: after "Get help with the trip" is sent, the driver is '
      'told so', (tester) async {
    final live = LiveDriverServices.instance = LiveDriverServices(
      client: MockClient((request) => desk(request)),
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      api: api,
      location: _NoGps(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => unawaited(openTripHelp(context, 'trp_1')),
              child: const Text('help'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('help'));
    await tester.pumpAndSettle();
    await fill(tester);
    await tester.tap(key('live-ticket-send'));
    await tester.pumpAndSettle();
    final sent = desk.tickets.length;
    final told = find
        .text('Sent to Movera. You will find the answer in Support.')
        .evaluate()
        .length;
    await tester.pumpWidget(const SizedBox());
    await live.dispose();
    expect(sent, 1, reason: 'the ticket itself was sent');
    expect(told, 1, reason: 'the sheet closed without a word');
  });

  testWidgets('N12 (D6): he leaves the ticket while his reply is being sent: '
      'no error', (tester) async {
    desk.add('First');
    await openInbox(tester);
    await tester.tap(key('live-ticket-tkt_1'));
    await tester.pumpAndSettle();
    await tester.enterText(key('live-ticket-reply'), 'My reply');
    desk.hold = Completer<void>();
    await tester.tap(key('live-ticket-reply-send'));
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    desk.hold!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('N12 (D4): he closes the write sheet while it is being sent and '
      'the send fails: no error', (tester) async {
    await openInbox(tester);
    await tester.tap(key('live-ticket-new'));
    await tester.pumpAndSettle();
    await fill(tester);
    desk
      ..hold = Completer<void>()
      ..loseNextAnswer = true;
    await tester.tap(key('live-ticket-send'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(key('live-ticket-send'), findsNothing);
    desk.hold!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('N12 (D4): the answer comes while the write sheet he closed is '
      'still sliding away: the Support page stays', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => unawaited(
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      LiveSupportInbox(tickets: ServerSupportTickets(api: api)),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(key('live-ticket-new'));
    await tester.pumpAndSettle();
    await fill(tester);
    desk.hold = Completer<void>();
    await tester.tap(key('live-ticket-send'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(key('live-ticket-send'), findsOneWidget, reason: 'still sliding');
    desk.hold!.complete();
    await tester.pumpAndSettle();
    expect(key('live-support-inbox'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Owner 24 Dec 12:38: the first topic ("Problem with a ride") is not sent
/// without a ride; this message is about [topic], chosen in the list.
Future<void> chooseTopic(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const ValueKey('live-ticket-category')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}
