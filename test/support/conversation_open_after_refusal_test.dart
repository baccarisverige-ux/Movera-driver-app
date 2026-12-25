// A message was refused because the conversation was closed. When the server
// says it is open again, he can write on the same page.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_chat_fixture.dart';

void main() {
  late ChatDesk desk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    desk = ChatDesk();
  });

  /// The app comes back to the front: the page is read again.
  Future<void> comeBack(WidgetTester t) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
  }

  for (final (status, origin) in [
    ('closed', 'person'),
    ('resolved', 'person'),
    ('closed', 'movera'),
  ]) {
    testWidgets('$status ($origin), refused, then open: the box is there with '
        'his words and they are sent', (t) async {
      desk.origin = origin;
      await openChat(t, desk);
      desk.status = status;
      await sendReply(t, 'One more thing');
      expect(replyBox, findsNothing);
      expect(desk.sent, isEmpty);
      desk.status = 'open';
      await comeBack(t);
      expect(replyBox, findsOneWidget);
      expect(wordsIn(t, replyBox), 'One more thing');
      await t.tap(replySend);
      await t.pumpAndSettle();
      expect(desk.sent.single['text'], 'One more thing');
      expect(find.text('One more thing'), findsOneWidget);
    });
  }

  testWidgets('a read asked before the refusal that says open changes '
      'nothing', (t) async {
    await openChat(t, desk);
    final held = desk.holdRead = Completer<void>();
    ForegroundNotices.instance.received(const {'kind': 'support_reply'});
    await t.pump();
    // The read after the refusal gets no answer.
    desk
      ..readsDown = true
      ..status = 'closed';
    await sendReply(t, 'One more thing');
    expect(replyBox, findsNothing);
    held.complete();
    await t.pumpAndSettle();
    expect(replyBox, findsNothing);
  });

  testWidgets('still closed: the way to a new message stays', (t) async {
    await openChat(t, desk);
    desk.status = 'closed';
    await sendReply(t, 'One more thing');
    expect(byName('live-ticket-new-again'), findsOneWidget);
    await comeBack(t);
    expect(byName('live-ticket-new-again'), findsOneWidget);
    expect(replyBox, findsNothing);
  });
}
