// Under each message stands the time, small and grey, and under his own two
// ticks (approved pictures chat-normal-1, 25 Dec); the name of who answers
// stands in the top bar.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'support_chat_fixture.dart';

String at(int hour, int minute) =>
    DateTime(2026, 12, 21, hour, minute).toUtc().toIso8601String();

void main() {
  setUpAll(loadDesignFonts);
  late ChatDesk desk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    desk = ChatDesk()..messages.clear();
  });
  tearDown(() => DriverAppTexts.language = 'en');

  void says(String text, {String? name, String? auto, String? time}) =>
      desk.messages.add({
        'from': 'support',
        'text': text,
        'supportName': ?name,
        'auto': ?auto,
        'at': ?time,
      });
  void writes(String text, {String? time}) =>
      desk.messages.add({'from': 'driver', 'text': text, 'at': ?time});

  Rect bubble(WidgetTester t, String text) => t.getRect(
    find
        .ancestor(of: find.text(text), matching: find.byType(DecoratedBox))
        .first,
  );

  for (final lang in ['sv', 'fr', 'en']) {
    testWidgets('$lang: the time under each message, the ticks under '
        'his own only', (t) async {
      DriverAppTexts.language = lang;
      writes('The price is wrong', time: at(21, 52));
      says('I am looking at it.', name: 'Muhammad', time: at(22, 10));
      says('We have received it.', auto: 'person_wrote', time: at(8, 5));
      await openChat(t, desk);

      final his = t.getRect(find.text('21:52'));
      final own = bubble(t, 'The price is wrong');
      expect(his.top, greaterThan(own.bottom));
      // The line under his bubble is the time and then the ticks: the ticks
      // are its right end, the time stands left of them (chat-normal-1).
      final ticks = byName('support-sent-ticks');
      expect(ticks, findsOneWidget);
      expect(t.getRect(ticks).right, closeTo(own.right, 6));
      expect(his.right, lessThan(t.getRect(ticks).left));

      final under = t.getRect(find.text('22:10'));
      final support = bubble(t, 'I am looking at it.');
      expect(under.top, greaterThan(support.bottom));
      expect(under.left, closeTo(support.left, 6));
      expect(t.widget<Text>(find.text('22:10')).style!.color, SupportLook.meta);
      expect(find.text('08:05'), findsOneWidget);
      expect(t.getCenter(ticks).dy, closeTo(his.center.dy, 3));
      // Who answers: the top bar only.
      expect(find.text('Muhammad'), findsOneWidget);
      expect(find.text(tr.supportMovera), findsOneWidget);
    });
  }

  testWidgets('no time from the server: nothing under the messages; an '
      'e-mail is never a name', (t) async {
    writes('Hello');
    says('Hi', name: 'Ada');
    says('Again', name: 'ada@example.test', time: at(9, 0));
    await openChat(t, desk);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(byName('support-sent-ticks'), findsNothing);
    expect(find.textContaining('@'), findsNothing);
    expect(
      t.getRect(find.text('Hi')).top - bubble(t, 'Hello').bottom,
      lessThan(25),
      reason: 'no empty line',
    );
  });

  testWidgets('a message Movera started keeps its line above, only the time '
      'below', (t) async {
    desk.origin = 'movera';
    says('New rules', time: at(10, 30));
    await openChat(t, desk);
    final line = t.getRect(byName('live-ticket-sender-movera'));
    final box = bubble(t, 'New rules');
    expect(line.top, greaterThan(box.top));
    expect(line.bottom, lessThan(box.bottom));
    expect(t.getRect(find.text('10:30')).top, greaterThan(box.bottom));
  });

  testWidgets('320 wide, 200 %, a long name: nothing is cut', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    writes('The price is wrong', time: at(21, 52));
    says('Hi', name: 'Maximiliana-Alexandra', time: at(22, 10));
    await openChat(t, desk, size: const Size(320, 568));
    expect(t.takeException(), isNull);
    final under = t.getRect(find.text('Maximiliana-Alexandra'));
    expect(under.left, greaterThanOrEqualTo(0));
    expect(under.right, lessThanOrEqualTo(320));
    expect(find.byType(SupportBubble), findsNWidgets(2));
  });

  testWidgets('the picture', (t) async {
    DriverAppTexts.language = 'fr';
    writes('Le prix n’est pas correct', time: at(21, 52));
    says('Bonjour, je regarde votre course.', name: 'Anna', time: at(21, 55));
    writes('Merci !', time: at(21, 56));
    says(
      'Bonjour, je continue avec vous. Le prix est corrigé.',
      name: 'Muhammad',
      time: at(22, 10),
    );
    final page = await pumpDesignPage(
      t,
      SupportConversation(ticketId: 'tkt_1', tickets: desk.tickets),
    );
    await t.pumpAndSettle();
    expect(find.text('22:10'), findsOneWidget);
    await designShot(t, page, 'support-message-time');
    expect(t.takeException(), isNull);
  });
}
