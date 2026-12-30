// The AI answers first in the support chat (owner 2026-12-25 "AI always
// first"; contract 0.18.323, contract.json#supportDesk.aiFirst; pictures
// chat-2-1..8 and support-ai-5.mp4). Without the AI, or with a state the app
// does not know, the chat is the one of driver 106. Pictures when
// DESIGN_SHOTS is set. Example names only.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/support/support_ai.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';
import 'package:movera/presentation/driver/support/support_inbox_page.dart';
import 'package:movera/presentation/driver/support/support_top_bar.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'support_chat_fixture.dart';

const _ai =
    'Orbit'; // owner 2026-12-29, choice a (contract 0.18.345 aiFirst.words.name)
final _now = DateTime(2026, 12, 25, 21);

const _words = {
  'en': (
    said: 'The rider left a bag in my car.',
    ask: 'Thank you for telling us. Is the bag still in your car?',
    yes: 'Yes, it is on the back seat.',
    full: 'Keep the bag. The ride ended at 18:39.',
    question: 'Is your problem solved?',
    person: 'Do you want to talk to an agent?',
    no: 'No',
    over: 'I understand. I am passing you to an agent.',
    joined: 'Muhammad has joined the conversation',
    hello: 'Hi, I will look at your trip.',
    danger:
        'Call 112 now\nIf someone is hurt or in danger, call emergency '
        'services.',
  ),
  'sv': (
    said: 'Resenären glömde en väska i min bil.',
    ask: 'Tack för att du berättar. Är väskan kvar i din bil?',
    yes: 'Ja, den ligger i baksätet.',
    full: 'Behåll väskan. Resan slutade 18:39.',
    question: 'Är ditt problem löst?',
    person: 'Vill du prata med en medarbetare?',
    no: 'Nej',
    over: 'Jag förstår. Jag lämnar över till en medarbetare.',
    joined: 'Muhammad har gått med i konversationen',
    hello: 'Hej, jag tittar på din resa.',
    danger:
        'Ring 112 nu\nOm någon är skadad eller i fara, ring '
        'räddningstjänsten.',
  ),
  'fr': (
    said: 'Le passager a oublié un sac dans ma voiture.',
    ask: 'Merci de nous le dire. Le sac est-il encore dans votre voiture ?',
    yes: 'Oui, il est sur la banquette arrière.',
    full: 'Gardez le sac. La course a fini à 18:39.',
    question: 'Votre problème est-il résolu ?',
    person: 'Voulez-vous parler à un agent ?',
    no: 'Non',
    over: 'Je comprends. Je vous mets en relation avec un agent.',
    joined: 'Muhammad a rejoint la conversation',
    hello: 'Bonjour, je regarde votre course.',
    danger:
        "Appelez le 112 maintenant\nSi quelqu'un est blessé ou en danger, "
        'appelez les secours.',
  ),
};

void main() {
  setUpAll(loadDesignFonts);
  late ChatDesk desk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    desk = ChatDesk()..messages.clear();
  });
  tearDown(() => DriverAppTexts.language = 'en');

  final yes = byName('live-ticket-answer-yes');
  final no = byName('live-ticket-answer-no');
  final dots = byName('support-typing');
  final robot = find.descendant(
    of: find.byType(SupportTopBar),
    matching: find.byType(SupportRobot),
  );

  void says(String text, {String? name, String? auto, int m = 0}) =>
      desk.messages.add({
        'from': 'support',
        'text': text,
        'supportName': ?name,
        'auto': ?auto,
        'at': DateTime(2026, 12, 25, 20, m).toUtc().toIso8601String(),
      });
  void ai(String text, {int m = 0}) => says(text, name: _ai, auto: 'ai', m: m);
  void writes(String text, {int m = 0}) => desk.messages.add({
    'from': 'driver',
    'text': text,
    'at': DateTime(2026, 12, 25, 20, m).toUtc().toIso8601String(),
  });

  Finder inBar(String text) => find.descendant(
    of: find.byType(SupportTopBar),
    matching: find.text(text),
  );
  double top(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

  /// The dots never rest, so no pumpAndSettle while the AI writes.
  Future<void> rest(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(Duration(milliseconds: ms ~/ 4));
    }
  }

  Widget chat() => SupportConversation(
    key: UniqueKey(),
    ticketId: 'tkt_1',
    tickets: desk.tickets,
    clock: () => _now,
  );

  Future<GlobalKey> show(
    WidgetTester t,
    Widget page, {
    Size size = const Size(402, 874),
    double text = 1,
    bool still = false,
  }) async {
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    if (still) {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    final key = await pumpDesignPage(t, page);
    t.view.physicalSize = size;
    await rest(t);
    return key;
  }

  /// "asked": the AI's question about the bag, his answer, the full answer.
  void talk({bool asked = true}) {
    final w = _words[DriverAppTexts.language]!;
    writes(w.said, m: 41);
    ai(w.ask, m: 41);
    writes(w.yes, m: 42);
    if (asked) ai('${w.full}\n\n${w.question}', m: 42);
    desk.aiState = asked ? 'asked' : 'thinking';
  }

  testWidgets('while it writes: robot and name in the bar, "is writing", '
      'three dots; read again every 3 s until the answer is there, then '
      'every 20 s', (t) async {
    talk(asked: false);
    await show(t, chat());
    expect(robot, findsOneWidget);
    expect(inBar(_ai), findsOneWidget);
    expect(inBar(tr.supportAiWriting), findsOneWidget);
    expect(inBar(tr.supportAiAgent), findsNothing);
    expect(dots, findsOneWidget);
    expect(yes, findsNothing);
    expect(replyBox.hitTestable(), findsOneWidget);

    var reads = desk.reads;
    await t.pump(const Duration(seconds: 3));
    await rest(t);
    expect(desk.reads, reads + 1);

    final w = _words['en']!;
    ai('${w.full}\n\n${w.question}', m: 43);
    desk.aiState = 'asked';
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(find.text(w.full), findsOneWidget);
    expect(dots, findsNothing);
    expect(inBar(tr.supportAiAgent), findsOneWidget);
    expect(inBar(tr.supportAiWriting), findsNothing);

    reads = desk.reads;
    await t.pump(const Duration(seconds: 15));
    expect(desk.reads, reads);
    await t.pump(const Duration(seconds: 6));
    expect(desk.reads, reads + 1);
  });

  testWidgets('the first message: the AI has written nothing yet, its name '
      'stands there all the same', (t) async {
    writes('A bag');
    desk.aiState = 'thinking';
    await show(t, chat());
    expect(robot, findsOneWidget);
    expect(inBar(tr.supportAiName), findsOneWidget);
  });

  testWidgets('the server does not answer while it writes: slower and '
      'slower', (t) async {
    talk(asked: false);
    await show(t, chat());
    desk.readsDown = true;
    final reads = desk.reads;
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 6));
    await t.pump(const Duration(seconds: 6));
    expect(desk.reads, reads + 2);
    await t.pump(const Duration(seconds: 6));
    expect(desk.reads, reads + 3);
  });

  testWidgets('the full answer: the question in a bubble of its own, the time '
      'under it once, Yes and No under it', (t) async {
    talk();
    await show(t, chat());
    final w = _words['en']!;
    expect(find.byType(SupportBubble), findsNWidgets(5));
    expect(top(t, w.question), greaterThan(top(t, w.full)));
    expect(find.text('20:42'), findsNWidgets(2));
    expect(t.getTopLeft(yes).dy, greaterThan(top(t, w.question)));
    expect(
      find.descendant(of: yes, matching: find.text(tr.supportYes)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: no, matching: find.text(tr.supportNo)),
      findsOneWidget,
    );
    expect(t.getSize(yes).height, greaterThanOrEqualTo(44));
  });

  testWidgets('it only asks something: no Yes and No', (t) async {
    talk(asked: false);
    desk
      ..messages.removeLast()
      ..aiState = 'talking';
    await show(t, chat());
    expect(robot, findsOneWidget);
    expect(yes, findsNothing);
    expect(no, findsNothing);
    expect(dots, findsNothing);
  });

  testWidgets('No, pressed twice: sent once; his No, the hand-over and the '
      'whole talk stand there, the buttons and the robot are gone; then a '
      'person joins', (t) async {
    final w = _words['en']!;
    talk();
    desk.onAnswer = (_) {
      writes(w.no, m: 43);
      says(w.over, name: _ai, auto: 'ai_handed', m: 43);
      desk.aiState = 'handed';
    };
    await show(t, chat());
    final hold = desk.holdAnswer = Completer<void>();
    await t.tap(no);
    await t.tap(no);
    await t.pump();
    await t.tap(no);
    await t.tap(yes);
    hold.complete();
    await t.pumpAndSettle();
    expect(desk.answers, hasLength(1));
    expect(desk.answers.single.$1, {'solved': false});
    expect(desk.answers.single.$2, isNotEmpty);
    expect(yes, findsNothing);
    expect(robot, findsNothing);
    expect(inBar(tr.supportMovera), findsOneWidget);

    says(w.joined, name: 'Muhammad', auto: 'support_joined', m: 44);
    says(w.hello, name: 'Muhammad', m: 44);
    await quietRead(t);
    expect(inBar('Muhammad'), findsOneWidget);
    final order = [
      for (final text in [
        w.said,
        w.ask,
        w.yes,
        w.full,
        w.question,
        w.no,
        w.over,
        w.joined,
        w.hello,
      ])
        t.getTopLeft(find.text(text, skipOffstage: false)).dy,
    ];
    expect(order, [...order]..sort());
  });

  testWidgets('Yes: closed, with the stars', (t) async {
    talk();
    desk.onAnswer = (_) {
      writes('Yes', m: 43);
      desk
        ..aiState = 'solved'
        ..status = 'resolved';
    };
    await show(t, chat());
    await t.tap(yes);
    await t.pumpAndSettle();
    expect(desk.answers.single.$1, {'solved': true});
    expect(byName('live-ticket-closed'), findsOneWidget);
    expect(replyBox, findsNothing);
    expect(yes, findsNothing);
    expect(robot, findsNothing);
  });

  testWidgets('danger: the emergency line stands first in its own bubble; the '
      'question about a person is answered with { person }; the same answer '
      'to a later question has its own key', (t) async {
    final w = _words['en']!;
    void offers(int m) {
      ai('${w.danger}\n\n${w.ask}\n\n${w.person}', m: m);
      desk.aiState = 'offered';
    }

    writes('He hit me', m: 40);
    offers(41);
    desk.onAnswer = (_) {
      writes('No', m: 42);
      offers(43);
    };
    await show(t, chat());
    expect(find.text(w.danger), findsOneWidget);
    expect(top(t, w.danger), lessThan(top(t, w.ask)));
    expect(top(t, w.ask), lessThan(top(t, w.person)));
    await t.tap(no);
    await t.pumpAndSettle();
    await t.tap(no);
    await t.pumpAndSettle();
    expect(
      [for (final (body, _) in desk.answers) body],
      [
        {'person': false},
        {'person': false},
      ],
    );
    expect(desk.answers.first.$2, isNot(desk.answers.last.$2));
  });

  testWidgets('an answer that fails: the buttons stay and it says so; again '
      'it goes with the same key', (t) async {
    talk();
    desk
      ..answersDown = true
      ..onAnswer = (_) => desk.aiState = 'handed';
    await show(t, chat());
    await t.tap(no);
    await t.pumpAndSettle();
    expect(find.text(tr.supportReplyFailed), findsOneWidget);
    expect(yes.hitTestable(), findsOneWidget);
    expect(no.hitTestable(), findsOneWidget);
    desk.answersDown = false;
    await t.tap(no);
    await t.pumpAndSettle();
    expect(desk.answers, hasLength(2));
    expect(desk.answers.first.$2, desk.answers.last.$2);
    expect(find.text(tr.supportReplyFailed), findsNothing);
    expect(no, findsNothing);
  });

  testWidgets('the answer was taken but its reply was lost: the next read '
      'shows it, and nothing says it failed', (t) async {
    talk();
    desk.answersDown = true;
    await show(t, chat());
    await t.tap(no);
    await t.pumpAndSettle();
    expect(find.text(tr.supportReplyFailed), findsOneWidget);
    writes('No', m: 43);
    desk.aiState = 'handed';
    await quietRead(t);
    expect(find.text(tr.supportReplyFailed), findsNothing);
    expect(no, findsNothing);
  });

  testWidgets('the question is no longer open (409): read again, no error', (
    t,
  ) async {
    talk();
    await show(t, chat());
    desk.aiState = 'handed';
    await t.tap(yes);
    await t.pumpAndSettle();
    expect(find.text(tr.supportReplyFailed), findsNothing);
    expect(yes, findsNothing);
    expect(robot, findsNothing);
  });

  testWidgets('another 409: not taken, so it says so and the buttons stay', (
    t,
  ) async {
    talk();
    desk.answerRefused = 'something_else';
    await show(t, chat());
    await t.tap(yes);
    await t.pumpAndSettle();
    expect(find.text(tr.supportReplyFailed), findsOneWidget);
    expect(yes, findsOneWidget);
    expect(no, findsOneWidget);
  });

  testWidgets('danger and no answer of the AI: the emergency line is a message '
      'of its own, in the server\'s words, and names nobody', (t) async {
    final w = _words['en']!;
    writes('He hit me', m: 40);
    says(w.danger, auto: 'emergency', m: 41);
    says(w.over, name: _ai, auto: 'ai_handed', m: 41);
    desk.aiState = 'handed';
    await show(t, chat());
    expect(find.text(w.danger), findsOneWidget);
    expect(top(t, w.danger), lessThan(top(t, w.over)));
    expect(robot, findsNothing);
    expect(inBar(tr.supportMovera), findsOneWidget);
  });

  testWidgets('a kind of message the app does not know: the words stand there '
      'as an ordinary message', (t) async {
    says('First.\n\nSecond.', name: 'Muhammad', auto: 'from_mars', m: 41);
    await show(t, chat());
    expect(find.text('First.\n\nSecond.'), findsOneWidget);
    expect(robot, findsNothing);
  });

  testWidgets('opened again after a second person joined: the whole talk, the '
      'AI\'s too, in the server\'s order', (t) async {
    final w = _words['en']!;
    talk();
    writes(w.no, m: 43);
    says(w.over, name: _ai, auto: 'ai_handed', m: 43);
    says(w.joined, name: 'Muhammad', auto: 'support_joined', m: 44);
    says(w.hello, name: 'Muhammad', m: 44);
    says(
      'Sara has joined the conversation',
      name: 'Sara',
      auto: 'support_joined',
      m: 45,
    );
    says('I take it from here.', name: 'Sara', m: 45);
    desk.aiState = 'handed';
    for (var opened = 0; opened < 2; opened++) {
      await show(t, chat());
      await t.pumpAndSettle();
      expect(inBar('Sara'), findsOneWidget);
      expect(robot, findsNothing);
      final order = [
        for (final text in [
          w.said,
          w.ask,
          w.yes,
          w.full,
          w.question,
          w.no,
          w.over,
          w.joined,
          w.hello,
          'Sara has joined the conversation',
          'I take it from here.',
        ])
          t.getTopLeft(find.text(text, skipOffstage: false)).dy,
      ];
      expect(order, [...order]..sort());
    }
  });

  testWidgets('he writes in place of pressing: sent as a message, and the AI '
      'writes', (t) async {
    talk();
    await show(t, chat());
    await t.enterText(replyBox, 'Where do I leave it?');
    await t.pump();
    desk.aiState = 'thinking';
    await t.tap(replySend);
    await rest(t);
    expect(desk.answers, isEmpty);
    expect(desk.sent.single['text'], 'Where do I leave it?');
    expect(dots, findsOneWidget);
    expect(yes, findsNothing);
    final reads = desk.reads;
    await t.pump(const Duration(seconds: 3));
    expect(desk.reads, reads + 1);
  });

  for (final state in [null, 'handed', 'solved', 'waiting_for_mars']) {
    testWidgets('aiState $state: the chat of 106', (t) async {
      writes('A bag');
      says('We have received it.', auto: 'person_wrote', m: 1);
      desk.aiState = state;
      await show(t, chat());
      expect(find.byType(SupportRobot), findsNothing);
      expect(dots, findsNothing);
      expect(yes, findsNothing);
      expect(inBar(tr.supportMovera), findsOneWidget);
      expect(inBar(tr.supportAiAgent), findsNothing);
      final reads = desk.reads;
      await t.pump(const Duration(seconds: 15));
      expect(desk.reads, reads);
      await t.pump(const Duration(seconds: 6));
      expect(desk.reads, reads + 1);
    });
  }

  testWidgets('the AI breaks in the middle: no state any more, an ordinary '
      'chat; what it wrote stays and it is no person', (t) async {
    talk();
    desk.aiState = null;
    await show(t, chat());
    expect(find.text(_words['en']!.full), findsOneWidget);
    expect(robot, findsNothing);
    expect(yes, findsNothing);
    expect(inBar(tr.supportMovera), findsOneWidget);
    expect(inBar(_ai), findsNothing);
  });

  testWidgets('from the writing page: he sends, then the robot and the dots '
      'come, and no other automatic answer', (t) async {
    await show(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => openSupportWritePage(
            context,
            tickets: desk.tickets,
            topics: supportTopics,
            clock: () => _now,
          ),
          child: const Text('open'),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byType(SupportRobot), findsNothing);
    await chooseTopic(t, 'other');
    writes('A question');
    desk.aiState = 'thinking';
    await t.enterText(byName('live-ticket-message'), 'A question');
    await t.pump();
    await t.tap(byName('live-ticket-send'));
    await rest(t, 3000);
    expect(robot, findsOneWidget);
    expect(dots, findsOneWidget);
    expect(find.text(tr.supportWelcome), findsOneWidget);
    expect(find.text('A question'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('told before his first message that the AI answers: the robot '
      'from the start; after it only the ticket counts', (t) async {
    await show(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => openSupportWritePage(
            context,
            tickets: desk.tickets,
            topics: supportTopics,
            ai: _ai,
            clock: () => _now,
          ),
          child: const Text('open'),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(robot, findsOneWidget);
    expect(inBar(_ai), findsOneWidget);
    expect(inBar(tr.supportAiAgent), findsOneWidget);
    await chooseTopic(t, 'other');
    writes('A question');
    await t.enterText(byName('live-ticket-message'), 'A question');
    await t.pump();
    await t.tap(byName('live-ticket-send'));
    await t.pumpAndSettle();
    expect(robot, findsNothing);
    expect(inBar(tr.supportMovera), findsOneWidget);
  });

  group('told with the topics, before he writes', () {
    const yesHint = {'answersFirst': true, 'name': _ai};

    Future<GlobalKey> opens(WidgetTester t) async {
      final page = await show(
        t,
        LiveSupportInbox(tickets: desk.tickets, clock: () => _now),
      );
      await t.pumpAndSettle();
      await t.tap(byName('live-ticket-new'));
      await t.pumpAndSettle();
      return page;
    }

    Future<void> sends(WidgetTester t) async {
      await chooseTopic(t, 'other');
      writes('A question');
      await t.enterText(byName('live-ticket-message'), 'A question');
      await t.pump();
      await t.tap(byName('live-ticket-send'));
      await rest(t, 3000);
    }

    testWidgets('yes: the robot from the start, and it stays when the ticket '
        'says that the AI writes', (t) async {
      desk.hint = yesHint;
      final page = await opens(t);
      await designShot(t, page, 'ai-start-en');
      expect(robot, findsOneWidget);
      expect(inBar(_ai), findsOneWidget);
      expect(inBar(tr.supportAiAgent), findsOneWidget);
      desk.aiState = 'thinking';
      await sends(t);
      expect(robot, findsOneWidget);
      expect(inBar(tr.supportAiWriting), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('yes, but the ticket has no state: an ordinary chat, the bar '
        'as high as before, nothing says why', (t) async {
      desk.hint = yesHint;
      await opens(t);
      expect(robot, findsOneWidget);
      final high = t.getSize(find.byType(SupportTopBar)).height;
      await sends(t);
      await t.pumpAndSettle();
      expect(robot, findsNothing);
      expect(dots, findsNothing);
      expect(inBar(_ai), findsNothing);
      expect(inBar(tr.supportMovera), findsOneWidget);
      expect(find.text('A question'), findsOneWidget);
      expect(find.text(tr.supportReplyFailed), findsNothing);
      expect(t.getSize(find.byType(SupportTopBar)).height, high);
    });

    for (final (what, hint) in <(String, Object?)>[
      ('absent', null),
      ('no', {'answersFirst': false, 'name': _ai}),
      ('not a yes', {'answersFirst': 'true', 'name': _ai}),
      ('no name', {'answersFirst': true}),
      ('an empty name', {'answersFirst': true, 'name': ' '}),
      ('a name that is no text', {'answersFirst': true, 'name': 7}),
      ('a word', 'yes'),
      ('a list', [true]),
    ]) {
      testWidgets('$what: the page of today, with its topics', (t) async {
        desk.hint = hint;
        expect(await t.runAsync(desk.tickets.topics), supportTopics);
        final page = await opens(t);
        if (hint == null) await designShot(t, page, 'ai-start-off-en');
        expect(robot, findsNothing);
        expect(inBar(tr.supportMovera), findsOneWidget);
        expect(inBar(tr.supportAiAgent), findsNothing);
        expect(byName('live-ticket-choice-other'), findsOneWidget);
      });
    }

    testWidgets('the topics could not be read: the page of today; read again '
        'it says yes, and the robot comes', (t) async {
      desk
        ..hint = yesHint
        ..topicsDown = true;
      await opens(t);
      expect(robot, findsNothing);
      desk.topicsDown = false;
      await t.tap(byName('live-ticket-topics-again'));
      await t.pumpAndSettle();
      expect(robot, findsOneWidget);
    });

    testWidgets('help with one trip reads it too', (t) async {
      desk.hint = yesHint;
      await show(
        t,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => openSupportTripHelp(
              context,
              tickets: desk.tickets,
              trip: const SupportTrip(tripId: 'trp_1'),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(robot, findsOneWidget);
    });
  });

  testWidgets('less motion: nothing moves, all is there', (t) async {
    talk(asked: false);
    await show(t, chat(), still: true);
    expect(dots, findsOneWidget);
    expect(robot, findsOneWidget);
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  group('the list', () {
    ServerTicket row(
      String id,
      Map<String, Object?> last, {
      String? state,
      String status = 'open',
    }) => ServerTicket.fromJson({
      'ticketId': id,
      'category': 'lost_item',
      'subject': supportSubject(supportCategoryLabel('lost_item'), _now),
      'status': status,
      'aiState': ?state,
      'unread': state == 'asked',
      'lastMessage': {
        ...last,
        'at': DateTime(2026, 12, 25, 20, 42).toUtc().toIso8601String(),
      },
    });
    List<ServerTicket> some() {
      final w = _words[DriverAppTexts.language]!;
      return [
        row('asked', {
          'from': 'support',
          'auto': 'ai',
          'supportName': _ai,
          'text': '${w.full}\n\n${w.question}',
        }, state: 'asked'),
        row(
          'solved',
          {'from': 'driver', 'text': tr.supportYes},
          state: 'solved',
          status: 'resolved',
        ),
        row(
          'person',
          {'from': 'support', 'supportName': 'Muhammad', 'text': w.hello},
          state: 'handed',
          status: 'pending',
        ),
      ];
    }

    Widget list() => SupportInboxPage(
      tickets: Future.value(some()),
      topics: Future.value(supportTopics),
      onWrite: () {},
      onTopic: (_) {},
      onRetry: () {},
      onTicket: (_) {},
      clock: () => _now,
    );

    testWidgets('the robot where the AI answers, its question as the last '
        'words; a person keeps the letter', (t) async {
      await show(t, list());
      Finder inRow(String id, Finder what) =>
          find.descendant(of: byName('live-ticket-$id'), matching: what);
      expect(inRow('asked', find.byType(SupportRobot)), findsOneWidget);
      expect(inRow('solved', find.byType(SupportRobot)), findsOneWidget);
      expect(inRow('person', find.byType(SupportRobot)), findsNothing);
      expect(inRow('person', find.text('M')), findsOneWidget);
      expect(
        inRow('asked', find.text('$_ai: ${_words['en']!.question}')),
        findsOneWidget,
      );
    });

    for (final lang in ['en', 'fr']) {
      testWidgets('the picture: $lang', (t) async {
        DriverAppTexts.language = lang;
        final key = await show(t, list());
        await designShot(t, key, 'ai-list-$lang');
      });
    }
  });

  test('opened and read, the ticket keeps its AI state', () {
    expect(
      ServerTicket.fromJson({
        'ticketId': 'a',
        'aiState': 'asked',
      }).asRead().aiHas,
      isTrue,
    );
  });

  // Every step in every language, also narrow and with large text.
  for (final lang in ['en', 'sv', 'fr']) {
    for (final (name, size, text) in [
      ('402', const Size(402, 874), 1.0),
      ('320', const Size(320, 568), 1.0),
      ('large', const Size(402, 874), 1.5),
      ('320-large', const Size(320, 568), 1.5),
    ]) {
      testWidgets('$lang $name: every step fits', (t) async {
        DriverAppTexts.language = lang;
        final w = _words[lang]!;
        Future<void> step(String step) async {
          final key = await show(t, chat(), size: size, text: text);
          expect(t.takeException(), isNull);
          for (final box in find.byType(Text).evaluate()) {
            final rect = t.getRect(find.byWidget(box.widget).first);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(size.width));
          }
          await designShot(t, key, 'ai-$step-$lang-$name');
        }

        talk(asked: false);
        await step('writing');
        desk.messages.clear();
        talk();
        await step('answer');
        expect(no.hitTestable(), findsOneWidget);
        writes(w.no, m: 43);
        says(w.over, name: _ai, auto: 'ai_handed', m: 43);
        says(w.joined, name: 'Muhammad', auto: 'support_joined', m: 44);
        says(w.hello, name: 'Muhammad', m: 44);
        desk.aiState = 'handed';
        await step('person');
        desk.messages.clear();
        writes(w.said, m: 41);
        ai('${w.danger}\n\n${w.ask}\n\n${w.person}', m: 41);
        desk.aiState = 'offered';
        await step('danger');
      });
    }
  }
}
