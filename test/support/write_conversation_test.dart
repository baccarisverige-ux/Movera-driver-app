// "Write to Movera" is a conversation (owner 2026-12-25, approved film
// driver-support-3.mp4): Movera asks, he chooses, Movera asks what happened,
// and only then there is a field; after sending the same page goes on. The
// pictures when DESIGN_SHOTS is set. Example trips only.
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
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_topic_words.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'support_chat_fixture.dart' show chooseTopic;
import 'trip_picker_fixtures.dart';

Finder _key(String name) => find.byKey(ValueKey<String>(name));
final _field = _key('live-ticket-message');
final _dots = _key('support-typing');

void main() {
  setUpAll(loadDesignFonts);

  /// The automatic message is on in admin.
  var greets = false;
  final closed = <String>{};
  final sent = <Map<String, dynamic>>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    greets = false;
    closed.clear();
    sent.clear();
  });
  tearDown(() => DriverAppTexts.language = 'en');

  http.Response json(Object body, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json'},
  );

  Map<String, Object?> ticket = {};
  Future<http.Response> server(http.Request request) async {
    if (request.url.path.endsWith('/topics')) {
      return json({
        'country': 'SE',
        'topics': [
          for (final topic in supportTopics)
            if (!closed.contains(topic)) topic,
        ],
      });
    }
    if (request.method != 'POST') {
      return request.url.path.endsWith('/details')
          ? json({'code': 'unavailable', 'message': 'x'}, 503)
          : json(ticket);
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    if (closed.contains(body['category'])) {
      return json({
        'code': 'invalid_request',
        'message': 'x',
        'requestId': 'r',
        'retryable': false,
        'reason': 'topic_off',
      }, 400);
    }
    sent.add(body);
    ticket = {
      'ticketId': 'tkt_1',
      'category': body['category'],
      'subject': body['subject'],
      'tripId': body['tripId'],
      'status': 'open',
      'messages': <Object>[
        {'from': 'driver', 'text': body['text']},
        if (greets)
          {
            'from': 'support',
            'auto': 'person_wrote',
            'text':
                'We have received your message. An agent will help you soon.',
          },
      ],
    };
    return json(ticket, 201);
  }

  /// Opens the page; its clocks stand at 0.
  Future<GlobalKey> open(
    WidgetTester t, {
    String? topic,
    bool trip = true,
    Size size = const Size(402, 874),
    bool still = false,
    double text = 1,
  }) async {
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    if (still) {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    final key = await pumpDesignPage(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => openSupportWritePage(
            context,
            tickets: ServerSupportTickets(
              api: ApiClient(
                client: MockClient(server),
                baseUri: Uri.parse('https://api.test.movera.se'),
                tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
              ),
            ),
            topics: supportTopics,
            category: topic,
            clock: () => pickerNow,
            trip: trip
                ? SupportTrip(
                    tripId: 'MV-48213',
                    at: DateTime(2026, 12, 24, 21, 14),
                    pickup: 'Sergels torg 1, 111 57 Stockholm',
                    dropoff: 'Centralstationen, Stockholm',
                    money: '244 kr • Kontant',
                    category: 'electric',
                    whole: true,
                  )
                : null,
          ),
          child: const Text('open'),
        ),
      ),
    );
    t.view.physicalSize = size;
    await t.pump();
    await t.tap(find.text('open'));
    await t.pump();
    return key;
  }

  Future<void> after(WidgetTester t, double seconds) =>
      t.pump(Duration(milliseconds: (seconds * 1000).round()));

  double shown(WidgetTester t, Finder of) => t
      .widgetList<Opacity>(
        find.ancestor(of: of, matching: find.byType(Opacity)),
      )
      .fold(1, (all, one) => all * one.opacity);

  Future<void> picture(WidgetTester t, GlobalKey key, String name) async {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await t.pump();
    await designShot(t, key, 'help-$name');
  }

  testWidgets('the film: welcome, choices, his choice, dots, the question, '
      'the field, his message, the automatic answer', (t) async {
    greets = true;
    final key = await open(t);
    final welcome = find.text(tr.supportWelcome);
    final question = find.text(tr.supportTellUs);
    final lost = _key('live-ticket-choice-lost_item');
    await after(t, .3);
    expect(shown(t, welcome), 0);
    await after(t, .75);
    expect(shown(t, welcome), 1);
    expect(shown(t, lost), 0);
    await picture(t, key, '1-welcome');
    await after(t, 1.2);
    // One after the other, in the film's order.
    expect(
      [
        for (final chip in t.widgetList(
          find.byWidgetPredicate((w) {
            final key = w.key;
            return key is ValueKey<String> &&
                key.value.startsWith('live-ticket-choice-');
          }),
        ))
          (chip.key! as ValueKey<String>).value.split('-').last,
      ],
      [
        'ride_dispute',
        'lost_item',
        'payment',
        'safety',
        'account',
        'help',
        'other',
      ],
    );
    expect(shown(t, _key('live-ticket-choice-other')), 1);
    expect(_field, findsNothing);
    expect(question, findsNothing);
    expect(_key('support-trip-card'), findsOneWidget);
    await picture(t, key, '2-choices');

    final before = t.getRect(lost);
    await t.tap(lost);
    await t.pump();
    // It starts where he touched it.
    final chosen = _key('live-ticket-chosen');
    expect(t.getRect(chosen).left, moreOrLessEquals(before.left, epsilon: 1));
    expect(
      t
          .getRect(
            find.descendant(of: chosen, matching: find.text('Lost item')),
          )
          .center
          .dy,
      moreOrLessEquals(before.center.dy, epsilon: 1),
    );
    await after(t, .45);
    final moving = t.getRect(chosen).left;
    expect(moving, greaterThan(before.left + 20));
    expect(lost, findsNothing);
    await picture(t, key, '3-moving');
    await after(t, .35);
    expect(t.getRect(chosen).right, moreOrLessEquals(402 - 16, epsilon: 1));
    expect(_dots, findsNothing);
    await after(t, .6);
    expect(_dots, findsOneWidget);
    expect(shown(t, question), 0);
    expect(_field, findsNothing);
    await picture(t, key, '4-dots');
    await after(t, 1.05);
    expect(_dots, findsNothing);
    expect(shown(t, question), 1);
    expect(_field, findsNothing);
    await picture(t, key, '5-question');
    await after(t, .35);
    await t.pumpAndSettle();
    expect(_field.hitTestable(), findsOneWidget);
    expect(_key('support-trip-card'), findsOneWidget);
    await picture(t, key, '6-field');

    await t.enterText(_field, 'The rider left a bag in my car.');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
    await picture(t, key, '7-written');
    final at = t.getTopLeft(welcome);
    await t.tap(_key('live-ticket-send'));
    // The answer, and the page goes on from where it stands.
    for (var i = 0; i < 6; i++) {
      await t.pump();
    }
    expect(_key('live-ticket-reply'), findsOneWidget);
    expect(t.getTopLeft(welcome), at);
    expect(find.text(tr.supportMovera), findsOneWidget);
    final thanks = find.textContaining('We have received your message');
    expect(shown(t, thanks), 0);
    // Then it glides up for what comes.
    await after(t, .1);
    final gliding = t.getTopLeft(welcome).dy;
    expect(gliding, lessThan(at.dy));
    await after(t, .9);
    expect(t.getTopLeft(welcome).dy, lessThan(gliding));
    expect(shown(t, find.text('The rider left a bag in my car.')), 1);
    expect(_dots, findsOneWidget);
    await picture(t, key, '8-sent');
    await after(t, 1.4);
    expect(shown(t, thanks), 1);
    expect(_dots, findsNothing);
    await picture(t, key, '9-answer');
    expect(sent.single['category'], 'lost_item');
    expect(sent.single['tripId'], 'MV-48213');
  });

  testWidgets('the automatic message is off: no dots and no words of the '
      'app\'s own', (t) async {
    await open(t);
    await t.pumpAndSettle();
    await chooseTopic(t, 'help');
    await t.enterText(_field, 'Hello');
    await t.pump();
    await t.tap(_key('live-ticket-send'));
    for (var i = 0; i < 6; i++) {
      await t.pump();
    }
    for (var i = 0; i < 12; i++) {
      await after(t, .2);
      expect(_dots, findsNothing);
    }
    expect(
      t.widgetList<SupportBubble>(find.byType(SupportBubble)).map((b) {
        return b.text;
      }),
      [tr.supportWelcome, tr.supportTellUs, 'Hello'],
    );
    await t.pumpAndSettle();
  });

  testWidgets('a topic tapped on Support: his choice stands there, Movera '
      'asks what happened at once', (t) async {
    final key = await open(t, topic: 'lost_item');
    await after(t, .1);
    expect(_key('live-ticket-choice-lost_item'), findsNothing);
    expect(
      find.descendant(
        of: _key('live-ticket-chosen'),
        matching: find.text('Lost item'),
      ),
      findsOneWidget,
    );
    expect(shown(t, _key('live-ticket-chosen')), 1);
    expect(shown(t, find.text(tr.supportWelcome)), 1);
    expect(shown(t, find.text(tr.supportTellUs)), 0);
    await after(t, .7);
    expect(_dots, findsOneWidget);
    await picture(t, key, 'topic-1-dots');
    await t.pumpAndSettle();
    expect(_field.hitTestable(), findsOneWidget);
    await picture(t, key, 'topic-2-field');
  });

  testWidgets('less motion: the same order, nothing moves', (t) async {
    await open(t, still: true);
    final welcome = find.text(tr.supportWelcome);
    await after(t, .45);
    expect(shown(t, welcome), 0);
    await after(t, .1);
    expect(shown(t, welcome), 1);
    final at = t.getTopLeft(welcome);
    await after(t, .05);
    expect(t.getTopLeft(welcome), at);
    await after(t, 1.7);
    await t.tap(_key('live-ticket-choice-payment'));
    await t.pump();
    final chosen = _key('live-ticket-chosen');
    final home = t.getRect(chosen);
    expect(home.right, moreOrLessEquals(402 - 16, epsilon: 1));
    await after(t, .3);
    expect(t.getRect(chosen), home);
    expect(_field, findsNothing);
    await after(t, 2.5);
    await t.pump();
    expect(_field.hitTestable(), findsOneWidget);
    final field = t.getRect(_field);
    await after(t, .1);
    expect(t.getRect(_field), field);
    await t.pumpAndSettle();
  });

  testWidgets('two quick taps on two choices: the first counts', (t) async {
    await open(t);
    await t.pumpAndSettle();
    final payment = t.getCenter(_key('live-ticket-choice-payment'));
    await t.tap(_key('live-ticket-choice-help'));
    await t.tapAt(payment);
    await t.pumpAndSettle();
    expect(find.text(supportCategoryLabel('payment')), findsNothing);
    // His choice, and on the trip's card.
    expect(find.text(supportCategoryLabel('help')), findsNWidgets(2));
  });

  testWidgets('his topic was closed meanwhile: his words stay, the choices '
      'are there again without it, and he sends', (t) async {
    final key = await open(t);
    await t.pumpAndSettle();
    await chooseTopic(t, 'lost_item');
    await t.enterText(_field, 'A bag');
    closed.add('lost_item');
    await t.tap(_key('live-ticket-send'));
    await t.pumpAndSettle();
    expect(find.text(tr.supportTopicClosed), findsOneWidget);
    expect(find.text('A bag'), findsOneWidget);
    expect(_key('live-ticket-chosen'), findsNothing);
    expect(find.text(tr.supportTellUs), findsNothing);
    expect(_key('live-ticket-choice-lost_item'), findsNothing);
    await picture(t, key, 'closed');
    await chooseTopic(t, 'other');
    expect(find.text(tr.supportTopicClosed), findsNothing);
    await t.tap(_key('live-ticket-send'));
    await t.pumpAndSettle();
    expect(sent.single['category'], 'other');
    expect(_key('live-ticket-reply'), findsOneWidget);
  });

  testWidgets('closed by Movera while he looks at it: the chat says so', (
    t,
  ) async {
    await open(t);
    await t.pumpAndSettle();
    await chooseTopic(t, 'help');
    await t.enterText(_field, 'Hello');
    await t.pump();
    await t.tap(_key('live-ticket-send'));
    await t.pumpAndSettle();
    expect(find.text('Closed'), findsNothing);
    ticket['status'] = 'closed';
    await t.pump(const Duration(seconds: 21));
    await t.pumpAndSettle();
    expect(find.text('Closed'), findsOneWidget);
    expect(_key('live-ticket-closed'), findsOneWidget);
  });

  testWidgets('the send button is grey without words', (t) async {
    await open(t);
    await t.pumpAndSettle();
    await chooseTopic(t, 'help');
    Color? fill() => t
        .widget<IconButton>(_key('live-ticket-send'))
        .style!
        .backgroundColor!
        .resolve({});
    expect(fill(), SupportLook.sendOff);
    await t.enterText(_field, 'x');
    await t.pump();
    expect(fill(), SupportLook.send);
  });

  for (final lang in ['sv', 'fr', 'en']) {
    for (final (name, size, text) in [
      ('402', const Size(402, 874), 1.0),
      ('320', const Size(320, 568), 1.0),
      ('320-large', const Size(320, 568), 3.12),
    ]) {
      testWidgets('$lang $name: every step fits', (t) async {
        greets = true;
        DriverAppTexts.language = lang;
        final key = await open(t, size: size, text: text);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await picture(t, key, '$lang-$name-choices');
        await chooseTopic(t, 'payment');
        expect(t.takeException(), isNull);
        await picture(t, key, '$lang-$name-field');
        expect(_field.hitTestable(), findsOneWidget);
        await t.enterText(_field, 'Hej');
        await t.pumpAndSettle();
        await t.tap(_key('live-ticket-send'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_key('live-ticket-reply'), findsOneWidget);
      });
    }
  }
}
