// The light look of the support chat (approved pictures chat-normal-1,
// owner 2026-12-25): who answers in the top bar, the server's whole list in
// its order, the day, the ticks, the X, and the list of messages. Pictures
// when DESIGN_SHOTS is set. Example names only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';
import 'package:movera/presentation/driver/support/support_inbox_page.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/presentation/driver/support/support_top_bar.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'support_chat_fixture.dart';

final _now = DateTime(2026, 12, 25, 21);

String _at(int day, int hour, int minute) =>
    DateTime(2026, 12, day, hour, minute).toUtc().toIso8601String();

const _words = {
  'en': (
    said: 'The rider left a bag in my car.',
    got: 'We have received your message. An agent will help you soon.',
    joined: 'has joined the conversation',
    hello: 'Hi, I will look at your trip.',
    thanks: 'Thank you',
  ),
  'sv': (
    said: 'Resenären glömde en väska i min bil.',
    got: 'Vi har fått ditt meddelande. En medarbetare hjälper dig snart.',
    joined: 'har gått med i konversationen',
    hello: 'Hej, jag tittar på din resa.',
    thanks: 'Tack',
  ),
  'fr': (
    said: 'Le passager a oublié un sac dans ma voiture.',
    got: 'Nous avons bien reçu votre message. Un agent vous aidera bientôt.',
    joined: 'a rejoint la conversation',
    hello: 'Bonjour, je regarde votre course.',
    thanks: 'Merci',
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

  void says(
    String text, {
    String? name,
    String? auto,
    int day = 25,
    int m = 0,
  }) => desk.messages.add({
    'from': 'support',
    'text': text,
    'supportName': ?name,
    'auto': ?auto,
    'at': _at(day, 20, m),
  });
  void writes(String text, {int day = 25, int m = 0}) => desk.messages.add({
    'from': 'driver',
    'text': text,
    'at': _at(day, 20, m),
  });
  void joins(String name, {int day = 25, int m = 0}) => says(
    '$name ${_words[DriverAppTexts.language]!.joined}',
    name: name,
    auto: 'support_joined',
    day: day,
    m: m,
  );

  final trip = SupportTrip(
    tripId: 'MV-48213',
    at: DateTime(2026, 12, 25, 18, 14),
    pickup: 'Ekdalsgatan 2, 151 71 Södertälje',
    dropoff: 'Centralstationen, Stockholm',
    money: '244 kr',
    whole: true,
  );

  Finder inBar(String text) => find.descendant(
    of: find.byType(SupportTopBar),
    matching: find.text(text),
  );
  Finder face(String name) =>
      find.descendant(of: find.byType(SupportTopBar), matching: byName(name));

  /// T17: Movera's round face shows the AI robot picture.
  void expectRobot(WidgetTester t, Finder face) {
    final robot = find.descendant(of: face, matching: find.byType(Image));
    expect(robot, findsOneWidget);
    expect(
      (t.widget<Image>(robot).image as AssetImage).assetName,
      'assets/images/support_robot.png',
    );
  }

  /// Picture files load late in tests: wait for them before a shot.
  Future<void> loadPictures(WidgetTester t) async {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate().toList()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pump();
  }

  Future<GlobalKey> show(
    WidgetTester t,
    Widget page, {
    Size size = const Size(402, 874),
    double text = 1,
  }) async {
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final key = await pumpDesignPage(t, page);
    t.view.physicalSize = size;
    await t.pumpAndSettle();
    return key;
  }

  Widget chat() => SupportConversation(
    key: UniqueKey(),
    ticketId: 'tkt_1',
    tickets: desk.tickets,
    clock: () => _now,
  );

  double top(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

  testWidgets('Movera answers until a person joins; then the bar has the '
      'first name and the letter, and the whole talk stays above; the same '
      'after opening it again, and when a second person joins', (t) async {
    writes('A bag');
    says('We have received it.', auto: 'person_wrote', m: 1);
    await show(t, chat());
    expect(inBar(tr.supportMovera), findsOneWidget);
    expect(face('support-movera-picture'), findsOneWidget);
    // T17 (boss choice A): Movera's face is the AI robot, never the car.
    expectRobot(t, face('support-movera-picture'));
    expectNoCarMascot(t);

    joins('Muhammad', m: 2);
    says('Hi, I look at it.', name: 'Muhammad', m: 3);
    await quietRead(t);
    void whole() {
      expect(top(t, 'A bag'), lessThan(top(t, 'We have received it.')));
      expect(
        top(t, 'We have received it.'),
        lessThan(top(t, 'Muhammad has joined the conversation')),
      );
      expect(
        top(t, 'Muhammad has joined the conversation'),
        lessThan(top(t, 'Hi, I look at it.')),
      );
    }

    for (var i = 0; i < 2; i++) {
      whole();
      expect(inBar('Muhammad'), findsOneWidget);
      expect(inBar('M'), findsOneWidget);
      expect(inBar(tr.supportMovera), findsOneWidget);
      expect(face('support-movera-picture'), findsNothing);
      await show(t, chat());
    }

    joins('Anna', m: 4);
    await quietRead(t);
    whole();
    expect(
      top(t, 'Hi, I look at it.'),
      lessThan(top(t, 'Anna has joined the conversation')),
    );
    expect(inBar('Anna'), findsOneWidget);
    expect(inBar('A'), findsOneWidget);
    expect(inBar('Muhammad'), findsNothing);
  });

  testWidgets('the day stands once over the messages of each day, with the '
      'year when it is another one', (t) async {
    writes('One', day: 24);
    says('Two', day: 24, m: 5);
    writes('Three', day: 25);
    await show(t, chat());
    expect(find.text('Thursday 24 December'), findsOneWidget);
    expect(find.text('Friday 25 December'), findsOneWidget);
    expect(top(t, 'Two'), lessThan(top(t, 'Friday 25 December')));
    expect(top(t, 'Friday 25 December'), lessThan(top(t, 'Three')));
    for (final (lang, day) in [
      ('en', 'Friday 25 December'),
      ('sv', 'Fredag 25 december'),
      ('fr', 'Vendredi 25 décembre'),
    ]) {
      DriverAppTexts.language = lang;
      expect(DriverDates.wholeDay(_now, _now), day);
      expect(DriverDates.wholeDay(_now, DateTime(2027)), '$day 2026');
    }
  });

  testWidgets('a send that fails: the words stay in the field, no bubble and '
      'no ticks; again it goes once', (t) async {
    await show(t, chat());
    desk.offline = true;
    await sendReply(t, 'A bag');
    expect(find.text(tr.supportReplyFailed), findsOneWidget);
    expect(wordsIn(t, replyBox), 'A bag');
    expect(byName('support-sent-ticks'), findsNothing);
    desk.offline = false;
    await t.tap(replySend);
    await t.pumpAndSettle();
    expect(desk.sent, hasLength(1));
    expect(find.text('A bag'), findsOneWidget);
    expect(wordsIn(t, replyBox), '');
  });

  testWidgets('his choice has no ticks before the server has it', (t) async {
    await show(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => openSupportWritePage(
            context,
            tickets: desk.tickets,
            topics: supportTopics,
            trip: trip,
            clock: () => _now,
          ),
          child: const Text('open'),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await chooseTopic(t, 'lost_item');
    expect(byName('support-sent-ticks'), findsNothing);
    writes('A bag');
    await t.enterText(byName('live-ticket-message'), 'A bag');
    await t.pump();
    await t.tap(byName('live-ticket-send'));
    await t.pumpAndSettle();
    expect(byName('support-sent-ticks'), findsNWidgets(2));
  });

  testWidgets('the arrow goes one page back, the X out of support to the page '
      'he came from', (t) async {
    await show(
      t,
      Builder(
        builder: (home) => TextButton(
          onPressed: () => Navigator.of(home).push<void>(
            MaterialPageRoute(
              builder: (_) => MoveraPage(
                title: 'Trip details',
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => LiveSupportInbox(
                          tickets: desk.tickets,
                          openTicketId: 'tkt_1',
                          clock: () => _now,
                        ),
                      ),
                    ),
                    child: const Text('help'),
                  ),
                ),
              ),
            ),
          ),
          child: const Text('home'),
        ),
      ),
    );
    await t.tap(find.text('home'));
    await t.pumpAndSettle();
    // The road of a push: the conversation over the list.
    await t.tap(find.text('help'));
    await t.pumpAndSettle();
    expect(find.byType(SupportConversation), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byType(SupportConversation), findsNothing);
    expect(find.byType(SupportInboxPage), findsOneWidget);

    await t.tap(byName('live-ticket-new'));
    await t.pumpAndSettle();
    expect(find.byType(SupportWritePage), findsOneWidget);
    await t.tap(byName('movera-page-close').last);
    await t.pumpAndSettle();
    expect(find.text('Trip details'), findsOneWidget);
    expect(find.byType(SupportInboxPage, skipOffstage: false), findsNothing);
  });

  testWidgets('a card with a long address and long words, 320 wide', (t) async {
    const word = 'Donaudampfschifffahrtselektrizitätenhauptbetriebswerkbau';
    writes(
      SupportTrip(
        tripId: 'MV-48213',
        at: trip.at,
        pickup: 'Drottning Kristinas Esplanad 1234 B, 170 67 Solna, Sverige',
        dropoff: '$word 7, Stockholm',
        money: '244 kr',
      ).under('$word $word'),
    );
    for (final text in [1.0, 1.5, 2.0]) {
      await show(t, chat(), size: const Size(320, 568), text: text);
      expect(t.takeException(), isNull);
      for (final box in find.byType(Text).evaluate()) {
        final rect = t.getRect(find.byWidget(box.widget).first);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
      }
      expect(replyBox.hitTestable(), findsOneWidget);
    }
  });

  test('the card says the start and the finish; the text to Movera stays', () {
    final whole = SupportTrip(
      tripId: trip.tripId,
      at: trip.at,
      pickup: trip.pickup,
      dropoff: trip.dropoff,
      money: trip.money,
      started: DateTime(2026, 12, 25, 18, 14),
      ended: DateTime(2026, 12, 25, 18, 39),
    );
    expect(whole.whenLine(_now), 'Today • 18:14–18:39 • MV-48213');
    expect(trip.whenLine(_now), 'Today • 18:14 • MV-48213');
    expect(whole.text, trip.text);
  });

  group('the list of messages', () {
    ServerTicket ticket(
      String id,
      ServerTicketMessage last, {
      String status = 'open',
      bool unread = false,
      String category = 'lost_item',
      List<ServerTicketMessage> messages = const [],
    }) => ServerTicket(
      id: id,
      subject: supportSubject(supportCategoryLabel(category), last.at!),
      category: category,
      status: status,
      unread: unread,
      lastMessage: last,
      messages: messages,
    );
    List<ServerTicket> some() {
      final w = _words[DriverAppTexts.language]!;
      return [
        ticket(
          'a',
          ServerTicketMessage(
            fromSupport: true,
            text: w.hello,
            supportName: 'Muhammad',
            at: DateTime(2026, 12, 25, 20, 42),
          ),
          status: 'pending',
          unread: true,
        ),
        ticket(
          'b',
          ServerTicketMessage(
            fromSupport: false,
            text: trip.under(w.said),
            at: DateTime(2026, 12, 24, 20, 41),
          ),
          category: 'payment',
        ),
        ticket(
          'c',
          ServerTicketMessage(
            fromSupport: true,
            text: w.got,
            auto: 'person_wrote',
            at: DateTime(2026, 12, 6, 9, 5),
          ),
          category: 'other',
          status: 'closed',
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
    Finder row(String id, String text) => find.descendant(
      of: byName('live-ticket-$id'),
      matching: find.text(text),
    );

    testWidgets('who answers, the topic, the last words with their name, the '
        'date and time, the state, the blue dot', (t) async {
      final key = await show(t, list());
      expect(row('a', 'Lost item'), findsOneWidget);
      expect(row('a', 'M'), findsOneWidget);
      expect(
        row('a', 'Muhammad: Hi, I will look at your trip.'),
        findsOneWidget,
      );
      expect(row('a', '25 Dec · 20:42'), findsOneWidget);
      expect(row('a', 'Pending'), findsOneWidget);
      expect(byName('live-ticket-unread-a'), findsOneWidget);
      // The trip's lines under his words are not in the row.
      expect(row('b', 'You: The rider left a bag in my car.'), findsOneWidget);
      expect(byName('live-ticket-unread-b'), findsNothing);
      expect(row('c', 'Closed'), findsOneWidget);
      expect(
        find.descendant(
          of: byName('live-ticket-c'),
          matching: byName('support-movera-picture'),
        ),
        findsOneWidget,
      );
      // T17 (boss choice A): the AI robot in the row, never the car.
      expectRobot(
        t,
        find.descendant(
          of: byName('live-ticket-c'),
          matching: byName('support-movera-picture'),
        ),
      );
      expectNoCarMascot(t);
      await loadPictures(t);
      // The topics keep their rows under the cards.
      expect(
        t.getTopLeft(byName('support-topic-ride_dispute')).dy,
        greaterThan(t.getBottomLeft(byName('live-ticket-c')).dy),
      );
      await designShot(t, key, 'light-list-en');
    });

    for (final lang in ['sv', 'fr', 'en']) {
      for (final text in [1.0, 1.5, 2.0]) {
        testWidgets('$lang, 320 wide, text $text', (t) async {
          DriverAppTexts.language = lang;
          final key = await show(
            t,
            list(),
            size: const Size(320, 568),
            text: text,
          );
          expect(t.takeException(), isNull);
          await designShot(t, key, 'light-list-$lang-320-$text');
        });
      }
    }
  });

  for (final lang in ['en', 'fr', 'sv']) {
    for (final (name, size, text) in [
      ('402', const Size(402, 874), 1.0),
      ('320', const Size(320, 568), 1.0),
      ('large', const Size(402, 874), 1.5),
    ]) {
      testWidgets('the pictures: $lang $name', (t) async {
        DriverAppTexts.language = lang;
        final w = _words[lang]!;
        writes(trip.under(w.said), m: 41);
        says(w.got, auto: 'person_wrote', m: 42);
        joins('Muhammad', m: 43);
        says(w.hello, name: 'Muhammad', m: 44);
        var key = await show(t, chat(), size: size, text: text);
        expect(t.takeException(), isNull);
        expect(replyBox.hitTestable(), findsOneWidget);
        await designShot(t, key, 'light-person-$lang-$name');
        writes(w.thanks, m: 45);
        desk.status = 'resolved';
        key = await show(t, chat(), size: size, text: text);
        expect(t.takeException(), isNull);
        expect(replyBox, findsNothing);
        expect(find.text(liveTicketStatus('closed')), findsOneWidget);
        expect(byName('live-ticket-star-5'), findsOneWidget);
        expect(byName('live-ticket-comment'), findsOneWidget);
        await designShot(t, key, 'light-closed-$lang-$name');
      });
    }
  }

  testWidgets('a message Movera started: its subject on the card', (t) async {
    desk.origin = 'movera';
    says('Please send a new photo of your licence.', m: 1);
    final key = await show(t, chat());
    expect(inBar(tr.supportMovera), findsOneWidget);
    expect(find.text('Help'), findsOneWidget);
    expect(find.byType(MoveraSenderLine), findsOneWidget);
    await loadPictures(t);
    await designShot(t, key, 'light-movera');
  });

  test('the colours of the pictures', () {
    expect(SupportLook.mine, const Color(0xFFE6F3FF));
    expect(SupportLook.grey, const Color(0xFFF4F5F8));
    expect(SupportLook.meta, const Color(0xFF6E7683));
    expect(SupportLook.tick, const Color(0xFF7DB9F0));
    expect(SupportLook.blue, const Color(0xFF0573E0));
  });
}
