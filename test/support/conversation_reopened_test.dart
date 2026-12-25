// A closed conversation on the screen is still asked for, so one that support
// opens again is open on the page without a push.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_chat_fixture.dart';

void main() {
  late ChatDesk desk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    desk = ChatDesk();
  });

  for (final (status, origin) in [
    ('closed', 'person'),
    ('resolved', 'person'),
    ('closed', 'movera'),
  ]) {
    testWidgets('$status ($origin), then open again: the box comes by '
        'itself', (t) async {
      desk
        ..status = status
        ..origin = origin;
      await openChat(t, desk);
      expect(replyBox, findsNothing);
      desk.status = 'open';
      await quietRead(t);
      expect(replyBox, findsOneWidget);
      await sendReply(t, 'Thanks');
      expect(desk.sent.single['text'], 'Thanks');
    });
  }

  testWidgets('it is read every 20 s, slower without an answer, and not at '
      'all once he left', (t) async {
    desk.status = 'closed';
    await openChat(t, desk);
    var reads = desk.reads;
    int more() {
      final now = desk.reads - reads;
      reads = desk.reads;
      return now;
    }

    await quietRead(t);
    expect(more(), 1);
    desk.down = true;
    await quietRead(t);
    expect(more(), 1);
    await quietRead(t);
    expect(more(), 0, reason: 'the pause doubles');
    await quietRead(t);
    expect(more(), 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    expect(more(), 0);
  });

  testWidgets('his stars and his comment stay while it reads', (t) async {
    desk.status = 'closed';
    await openChat(t, desk);
    await t.tap(byName('live-ticket-star-4'));
    await t.enterText(byName('live-ticket-comment'), 'Half a com');
    await t.pump();
    final reads = desk.reads;
    await quietRead(t);
    await quietRead(t);
    expect(desk.reads, reads + 2);
    expect(wordsIn(t, byName('live-ticket-comment')), 'Half a com');
    await t.ensureVisible(byName('live-ticket-comment-send'));
    await t.tap(byName('live-ticket-comment-send'));
    await t.pumpAndSettle();
    expect(desk.sent.single, containsPair('stars', 4));
  });
}
