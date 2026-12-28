import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/support_chat_fixture.dart' show chooseTopic;

/// Job 19, the write form of the live Support: "Try again" for the topics,
/// long topic names, and the drafts an older version kept on the phone.
class _Server {
  /// Null: the topic list answers 500.
  List<String>? topics = supportTopics;
  bool refuseWrites = false;

  /// A topic that was switched off.
  String? closed;
  int topicReads = 0;
  final sent = <Map<String, dynamic>>[];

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
          final on = topics;
          return on == null
              ? _json({'code': 'internal', 'message': 'x'}, 500)
              : _json({'country': 'SE', 'topics': on});
        }
        if (request.method == 'POST') {
          if (refuseWrites) {
            return _json({'code': 'internal', 'message': 'x'}, 500);
          }
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['category'] == closed) {
            return _json({
              'code': 'invalid_request',
              'message': 'x',
              'requestId': 'r',
              'retryable': false,
              'reason': 'topic_off',
            }, 400);
          }
          sent.add(body);
          return _json({
            'ticketId': 'tkt_1',
            'category': 'help',
            'subject': 'x',
            'status': 'open',
          }, 201);
        }
        return _json({'items': <Object>[], 'nextCursor': null});
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

Finder _key(String name) => find.byKey(ValueKey<String>(name));

void main() {
  late _Server server;
  setUp(() {
    server = _Server();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> openInbox(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: LiveSupportInbox(tickets: server.tickets),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openForm(WidgetTester tester) async {
    await tester.tap(_key('live-ticket-new'));
    await tester.pumpAndSettle();
    expect(_key('live-ticket-new').hitTestable(), findsNothing);
  }

  Future<void> send(WidgetTester tester) async {
    await tester.tap(_key('live-ticket-send'));
    await tester.pumpAndSettle();
  }

  /// Sent, the conversation is open; back leads to Support, not the form.
  Future<void> backToSupport(WidgetTester tester) async {
    expect(_key('live-ticket-reply'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_key('live-ticket-send'), findsNothing);
  }

  String text(WidgetTester tester, String key) =>
      // New design: the shared field (MoveraField) around the text field.
      tester
          .widget<EditableText>(
            find.descendant(of: _key(key), matching: find.byType(EditableText)),
          )
          .controller
          .text;

  testWidgets('the topics cannot be read: "Something else" and "Try again", '
      'which reads them again and keeps what he wrote', (tester) async {
    server.topics = null;
    await openInbox(tester);
    await openForm(tester);
    expect(_key('live-ticket-choice-other'), findsOneWidget);
    expect(_key('live-ticket-choice-payment'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);

    // Still failing: the button stays.
    await tester.tap(_key('live-ticket-topics-again'));
    await tester.pumpAndSettle();
    expect(server.topicReads, 2);
    expect(_key('live-ticket-topics-again'), findsOneWidget);

    // What he wrote stays: here the topic he chose is closed meanwhile.
    server.closed = 'other';
    await chooseTopic(tester, 'other');
    await tester.enterText(_key('live-ticket-message'), 'My message');
    await send(tester);
    server.topics = ['payment', 'other'];
    await tester.ensureVisible(_key('live-ticket-topics-again'));
    await tester.tap(_key('live-ticket-topics-again'));
    await tester.pumpAndSettle();
    expect(_key('live-ticket-topics-again'), findsNothing);
    expect(text(tester, 'live-ticket-message'), 'My message');
    expect(_key('live-ticket-choice-payment'), findsOneWidget);
  });

  testWidgets('control: no "Try again" when the topics were read', (
    tester,
  ) async {
    await openInbox(tester);
    await openForm(tester);
    expect(_key('live-ticket-topics-again'), findsNothing);
  });

  for (final language in ['en', 'fr', 'sv']) {
    testWidgets(
      '$language: the topic list fits a small phone with large text',
      (tester) async {
        final before = DriverAppTexts.language;
        DriverAppTexts.language = language;
        addTearDown(() => DriverAppTexts.language = before);
        await tester.binding.setSurfaceSize(const Size(360, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await openInbox(tester);
        await openForm(tester);
        expect(tester.takeException(), isNull);
        await chooseTopic(tester, 'account');
        expect(tester.takeException(), isNull);
      },
    );
  }

  group('drafts of an older version on the phone', () {
    Map<String, Object?> ticket(String subject, String text) => {
      'subject': subject,
      'preview': text,
      'category': 'Wallet & payments',
      'status': 'LOCAL DRAFT',
      'unread': false,
      'messages': [
        {'text': text, 'support': false},
      ],
    };

    void onPhone(Map<String, Object?> data) =>
        SharedPreferences.setMockInitialValues({
          LocalSupportRepository.key: jsonEncode({'schemaVersion': 1, ...data}),
        });

    Future<String> raw() async => (await SharedPreferences.getInstance())
        .getString(LocalSupportRepository.key)!;

    testWidgets(
      'a draft fills topic and message, its subject first; it is offered until '
      'the server took the message, and its words stay on the phone',
      (tester) async {
        onPhone({
          'tickets': [ticket('Old subject', 'Old message')],
        });
        final before = await raw();
        await openInbox(tester);
        server.refuseWrites = true;
        await openForm(tester);
        // The topic he chose then is his choice.
        expect(
          find.descendant(
            of: _key('live-ticket-chosen'),
            matching: find.text(supportCategoryLabel('payment')),
          ),
          findsOneWidget,
        );
        // driver-support-2: one field; nothing he wrote is lost.
        expect(text(tester, 'live-ticket-message'), 'Old subject\nOld message');
        await send(tester);
        expect(find.text(tr.supportSendFailed), findsOneWidget);
        expect(await raw(), before);

        // Closed without sending: offered again.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await openForm(tester);
        expect(text(tester, 'live-ticket-message'), 'Old subject\nOld message');
        server.refuseWrites = false;
        await send(tester);
        expect(server.sent.single['category'], 'payment');
        expect(
          server.sent.single['subject'],
          startsWith('${supportCategoryLabel('payment')} • '),
        );
        expect(server.sent.single['text'], 'Old subject\nOld message');

        await backToSupport(tester);
        await openForm(tester);
        await chooseTopic(tester, 'other');
        expect(text(tester, 'live-ticket-message'), '');
        expect(await raw(), contains('Old message'));
      },
    );

    testWidgets('the unfinished form first, then each saved ticket, newest '
        'first', (tester) async {
      onPhone({
        'draft': {
          'subject': '',
          'message': 'Half written',
          'category': 'Something else',
        },
        'tickets': [ticket('B', 'Newer'), ticket('A', 'Older')],
      });
      await openInbox(tester);
      await openForm(tester);
      expect(text(tester, 'live-ticket-message'), 'Half written');
      await send(tester);
      await backToSupport(tester);
      await openForm(tester);
      expect(text(tester, 'live-ticket-message'), 'B\nNewer');
      await send(tester);
      await backToSupport(tester);
      await openForm(tester);
      expect(text(tester, 'live-ticket-message'), 'A\nOlder');
      await send(tester);
      await backToSupport(tester);
      await openForm(tester);
      await chooseTopic(tester, 'other');
      expect(text(tester, 'live-ticket-message'), '');
    });

    testWidgets('he empties the form and closes it: he does not want it, it is '
        'not offered again, and its words stay on the phone', (tester) async {
      onPhone({
        'tickets': [ticket('B', 'Newer'), ticket('A', 'Older')],
      });
      await openInbox(tester);
      Future<void> close() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      await openForm(tester);
      await tester.enterText(_key('live-ticket-message'), 'Newer');
      await close();
      // Half emptied is not a no.
      await openForm(tester);
      expect(text(tester, 'live-ticket-message'), 'B\nNewer');
      await tester.enterText(_key('live-ticket-message'), ' ');
      await close();
      await openForm(tester);
      expect(text(tester, 'live-ticket-message'), 'A\nOlder');
      expect(await raw(), contains('Newer'));
    });

    testWidgets('a draft whose topic is closed: he picks a topic himself', (
      tester,
    ) async {
      server.topics = ['help', 'other'];
      onPhone({
        'tickets': [ticket('Old subject', 'Old message')],
      });
      await openInbox(tester);
      await openForm(tester);
      expect(_key('live-ticket-send'), findsNothing);
      await chooseTopic(tester, 'help');
      expect(text(tester, 'live-ticket-message'), 'Old subject\nOld message');
    });

    testWidgets('phone data that cannot be read: an empty form', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        LocalSupportRepository.key: '{broken',
      });
      await openInbox(tester);
      await openForm(tester);
      await chooseTopic(tester, 'other');
      expect(text(tester, 'live-ticket-message'), '');
      expect(await raw(), '{broken');
      expect(tester.takeException(), isNull);
    });
  });
}
