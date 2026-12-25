// "Anna has joined the conversation" (contract 0.18.305
// supportDesk.joinedLine, picture admin-support-chat-5): the server's whole
// sentence as a small grey line in the middle, the name darker; no bubble.
// The app knows it by its mark, never by the words.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_conversation.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'support_chat_fixture.dart';

String _at(int hour, int minute) =>
    DateTime(2026, 12, 21, hour, minute).toUtc().toIso8601String();

void main() {
  setUpAll(loadDesignFonts);
  late ChatDesk desk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    desk = ChatDesk();
  });
  tearDown(() => DriverAppTexts.language = 'en');

  void joins(String text, {String? name, String auto = 'support_joined'}) =>
      desk.messages.add({
        'from': 'support',
        'auto': auto,
        'text': text,
        'supportName': ?name,
        'at': _at(21, 54),
      });

  /// The parts of the line [text]: words -> colour and weight.
  Map<String, TextStyle?> parts(WidgetTester t, String text) {
    final out = <String, TextStyle?>{};
    t
        .widget<Text>(find.text(text, findRichText: false))
        .textSpan!
        .visitChildren((span) {
          if (span case TextSpan(:final text?, :final style)) out[text] = style;
          return true;
        });
    return out;
  }

  for (final (lang, sentence, rest) in [
    ('en', 'Anna has joined the conversation', ' has joined the conversation'),
    (
      'sv',
      'Anna har gått med i konversationen',
      ' har gått med i konversationen',
    ),
    ('fr', 'Anna a rejoint la conversation', ' a rejoint la conversation'),
  ]) {
    testWidgets('$lang: in the middle, no bubble, no time, the name darker', (
      t,
    ) async {
      DriverAppTexts.language = lang;
      joins(sentence, name: 'Anna');
      await openChat(t, desk);
      final line = find.text(sentence);
      expect(line, findsOneWidget);
      expect(find.byType(SupportBubble), findsOneWidget, reason: 'his own');
      expect(t.getCenter(line).dx, closeTo(195, 1));
      expect(find.textContaining('21:54'), findsNothing);
      final style = parts(t, sentence);
      expect(style['Anna']!.color, MoveraPageColors.ink);
      expect(style['Anna']!.fontWeight, FontWeight.w600);
      expect(style.keys, contains(rest));
      expect(t.widget<Text>(line).style!.color, MoveraPageColors.label);
    });
  }

  testWidgets('without a name the sentence shows as it is, all grey', (
    t,
  ) async {
    joins('Movera Support has joined the conversation');
    await openChat(t, desk);
    expect(
      find.text('Movera Support has joined the conversation'),
      findsOneWidget,
    );
    expect(find.byType(SupportBubble), findsOneWidget);
  });

  testWidgets('a name that is not in the sentence changes nothing', (t) async {
    joins('Somebody has joined', name: 'Anna');
    await openChat(t, desk);
    expect(find.text('Somebody has joined'), findsOneWidget);
    expect(find.byType(SupportBubble), findsOneWidget);
  });

  testWidgets('an unknown mark, or the same words without the mark, is an '
      'ordinary message', (t) async {
    joins('Anna has joined the conversation', name: 'Anna', auto: 'new_mark');
    desk.messages.add({
      'from': 'support',
      'text': 'Bo has joined the conversation',
      'supportName': 'Bo',
    });
    await openChat(t, desk);
    expect(find.byType(SupportBubble), findsNWidgets(3));
    expect(find.text('Anna · 21:54'), findsOneWidget);
  });

  testWidgets('each new staff member has a line, in the order of the server', (
    t,
  ) async {
    joins('Anna has joined the conversation', name: 'Anna');
    desk.messages.add({'from': 'support', 'text': 'Hi', 'supportName': 'Anna'});
    joins('Muhammad has joined the conversation', name: 'Muhammad');
    await openChat(t, desk);
    double top(String text) => t.getTopLeft(find.text(text)).dy;
    expect(top('Hello'), lessThan(top('Anna has joined the conversation')));
    expect(top('Anna has joined the conversation'), lessThan(top('Hi')));
    expect(top('Hi'), lessThan(top('Muhammad has joined the conversation')));
  });

  testWidgets('standing first it is not taken for his first message', (
    t,
  ) async {
    desk.messages.clear();
    joins('Anna has joined the conversation', name: 'Anna');
    desk.messages.add({
      'from': 'driver',
      'text': 'I found a bag',
      'at': _at(22, 0),
    });
    await openChat(t, desk);
    expect(find.text('Anna has joined the conversation'), findsOneWidget);
    expect(find.text('I found a bag'), findsOneWidget);
    expect(find.byType(SupportBubble), findsOneWidget);
  });

  testWidgets('320 wide, 200 %: nothing is cut', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    const sentence = 'Maximiliana-Alexandra har gått med i konversationen';
    joins(sentence, name: 'Maximiliana-Alexandra');
    await openChat(t, desk, size: const Size(320, 568));
    expect(t.takeException(), isNull);
    final line = t.getRect(find.text(sentence));
    expect(line.left, greaterThanOrEqualTo(0));
    expect(line.right, lessThanOrEqualTo(320));
  });

  testWidgets('the picture', (t) async {
    DriverAppTexts.language = 'fr';
    desk.messages.clear();
    void says(String from, String text, int minute, [String? name]) =>
        desk.messages.add({
          'from': from,
          'text': text,
          'supportName': ?name,
          'at': _at(21, minute),
        });
    says('driver', 'Le prix n’est pas correct', 52);
    joins('Anna a rejoint la conversation', name: 'Anna');
    says('support', 'Bonjour, je regarde votre course.', 55, 'Anna');
    says('driver', 'Merci !', 56);
    joins('Muhammad a rejoint la conversation', name: 'Muhammad');
    says('support', 'Bonjour, je continue avec vous.', 58, 'Muhammad');
    final page = await pumpDesignPage(
      t,
      SupportConversation(ticketId: 'tkt_1', tickets: desk.tickets),
    );
    await t.pumpAndSettle();
    expect(find.byType(SupportBubble), findsNWidgets(4));
    expect(find.text(tr.support), findsOneWidget);
    await designShot(t, page, 'support-joined');
  });
}
