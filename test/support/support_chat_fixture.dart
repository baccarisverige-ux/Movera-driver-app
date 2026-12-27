import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// One support conversation on the server.
class ChatDesk {
  String status = 'open';
  String origin = 'person';
  final messages = <Map<String, Object?>>[
    {'from': 'driver', 'text': 'Hello'},
  ];
  final sent = <Map<String, dynamic>>[];
  int reads = 0;

  /// Contract 0.18.323 `SupportTicket.aiState`; null: a person's chat.
  String? aiState;

  /// What came to POST /support/tickets/{id}/solved, with its key.
  final answers = <(Map<String, dynamic>, String?)>[];

  /// The answer call: held until completed, or refused.
  Completer<void>? holdAnswer;

  /// `supportAi` of the topics (contract `aiFirst.beforeWriting`).
  Object? hint;
  bool topicsDown = false;

  /// The answer's 409 with this reason in place of taking it.
  String? answerRefused;
  bool answersDown = false;

  /// What the server does with an answer it took.
  void Function(Map<String, dynamic> body)? onAnswer;

  /// Every request fails: no connection, or the server is away.
  bool offline = false;
  bool down = false;

  /// Only reading the conversation fails.
  bool readsDown = false;

  /// The next read is held until completed; its answer is of the moment it
  /// was asked.
  Completer<void>? holdRead;

  Map<String, Object?> ticket(String id) => {
    'ticketId': id,
    'category': 'help',
    'subject': 'Help',
    'status': status,
    'origin': origin,
    'aiState': ?aiState,
    'messages': messages,
  };

  Future<http.Response> call(http.Request request) async {
    if (offline) throw http.ClientException('no route');
    final parts = request.url.pathSegments;
    if (request.method == 'GET') {
      if (parts.last == 'topics') {
        if (topicsDown) return _json({'code': 'unavailable'}, 503);
        return _json({
          'country': 'SE',
          'topics': supportTopics,
          'supportAi': ?hint,
        });
      }
      reads++;
      if (down || (readsDown && holdRead == null)) {
        return _json({'code': 'unavailable', 'message': 'x'}, 503);
      }
      final answer = _json(ticket(parts.last));
      final hold = holdRead;
      holdRead = null;
      await hold?.future;
      return answer;
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    if (down) return _json({'code': 'unavailable', 'message': 'x'}, 503);
    if (parts.last == 'solved') {
      answers.add((body, request.headers['Idempotency-Key']));
      final hold = holdAnswer;
      holdAnswer = null;
      await hold?.future;
      if (answersDown) {
        return _json({'code': 'unavailable', 'message': 'x'}, 503);
      }
      final open = body.containsKey('solved') ? 'asked' : 'offered';
      if (aiState != open || answerRefused != null) {
        return _json({
          'code': 'invalid_transition',
          'message': 'x',
          'requestId': 'r',
          'retryable': false,
          'reason': answerRefused ?? 'ticket_not_asked',
        }, 409);
      }
      onAnswer?.call(body);
      return _json(ticket(parts[parts.length - 2]));
    }
    if (parts.last == 'tickets') {
      sent.add(body);
      return _json(ticket('tkt_new'), 201);
    }
    if (parts.last == 'messages' &&
        (status == 'closed' || status == 'resolved')) {
      return _json({
        'code': 'conflict',
        'message': 'x',
        'requestId': 'r',
        'retryable': false,
        'reason': status == 'closed' ? 'ticket_closed' : 'ticket_solved',
      }, 409);
    }
    sent.add(body);
    if (parts.last == 'messages') {
      messages.add({'from': 'driver', 'text': body['text']});
    }
    return _json(ticket(parts[parts.length - 2]), 201);
  }

  late final tickets = ServerSupportTickets(
    api: ApiClient(
      client: MockClient(call),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

Finder byName(String name) => find.byKey(ValueKey<String>(name));
final replyBox = byName('live-ticket-reply');
final replySend = byName('live-ticket-reply-send');

String wordsIn(WidgetTester t, Finder box) =>
    t.widget<TextField>(box).controller!.text;

/// His choice on "Write to Movera"; then the field comes.
Future<void> chooseTopic(WidgetTester t, String topic) async {
  final choice = byName('live-ticket-choice-$topic');
  await t.ensureVisible(choice);
  await t.pumpAndSettle();
  await t.tap(choice);
  await t.pumpAndSettle();
}

Future<void> openChat(
  WidgetTester t,
  ChatDesk desk, {
  String id = 'tkt_1',
  Size size = const Size(390, 844),
}) async {
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SupportConversation(
        key: UniqueKey(),
        ticketId: id,
        tickets: desk.tickets,
      ),
    ),
  );
  await t.pumpAndSettle();
}

/// The next quiet read.
Future<void> quietRead(WidgetTester t) async {
  await t.pump(const Duration(seconds: 21));
  await t.pumpAndSettle();
}

Future<void> sendReply(WidgetTester t, String words) async {
  await t.enterText(replyBox, words);
  await t.pump();
  await t.tap(replySend);
  await t.pumpAndSettle();
}
