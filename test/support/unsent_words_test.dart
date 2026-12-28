// Words he wrote to support and did not send are there again (the rider app
// keeps them too): per conversation, per topic and trip, until they are sent
// or he signs out.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_write_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_chat_fixture.dart';

final _message = byName('live-ticket-message');
final _send = byName('live-ticket-send');

void main() {
  late ChatDesk desk;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    desk = ChatDesk();
  });

  Future<void> leave(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  }

  /// The app was closed: only what is on the phone is left.
  Future<void> restart() async {
    final prefs = await SharedPreferences.getInstance();
    final kept = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
    SharedPreferences.setMockInitialValues(kept);
  }

  Future<bool> onPhone(String words) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getKeys().any((key) => '${prefs.get(key)}'.contains(words));
  }

  Future<void> openWrite(
    WidgetTester t, {
    String? topic = 'help',
    String? trip,
    LocalSupportRepository? phoneDrafts,
  }) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: SupportWritePage(
          key: UniqueKey(),
          tickets: desk.tickets,
          categories: supportTopics,
          initialCategory: topic,
          trip: trip == null ? null : SupportTrip(tripId: trip),
          phoneDrafts: phoneDrafts,
          onSent: (_, {required open, required opening}) {},
        ),
      ),
    );
    await t.pumpAndSettle();
    if (topic == null) await chooseTopic(t, 'other');
  }

  /// The page keeps its spinner until the conversation takes its place.
  Future<void> tapSend(WidgetTester t) async {
    await t.tap(_send);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  group('a conversation', () {
    testWidgets('left and opened again, also after a restart', (t) async {
      await openChat(t, desk);
      await t.enterText(replyBox, 'Half a sen');
      await leave(t);
      await openChat(t, desk);
      expect(wordsIn(t, replyBox), 'Half a sen');
      await leave(t);
      await restart();
      await openChat(t, desk);
      expect(wordsIn(t, replyBox), 'Half a sen');
    });

    testWidgets('another conversation does not get them', (t) async {
      await openChat(t, desk);
      await t.enterText(replyBox, 'Half a sen');
      await openChat(t, desk, id: 'tkt_2');
      expect(wordsIn(t, replyBox), isEmpty);
      await t.enterText(replyBox, 'The other one');
      await openChat(t, desk);
      expect(wordsIn(t, replyBox), 'Half a sen');
    });

    testWidgets('sent or emptied: gone', (t) async {
      await openChat(t, desk);
      await sendReply(t, 'All of it');
      expect(desk.sent, hasLength(1));
      await openChat(t, desk);
      expect(wordsIn(t, replyBox), isEmpty);
      await t.enterText(replyBox, 'Never mind');
      await t.enterText(replyBox, '');
      await openChat(t, desk);
      expect(wordsIn(t, replyBox), isEmpty);
      expect(await onPhone('Never mind'), isFalse);
      expect(await onPhone('All of it'), isFalse);
    });

    testWidgets('not sent: kept', (t) async {
      await openChat(t, desk);
      desk.offline = true;
      await sendReply(t, 'In the tunnel');
      await leave(t);
      desk.offline = false;
      await openChat(t, desk);
      expect(wordsIn(t, replyBox), 'In the tunnel');
    });

    testWidgets('Movera closed it meanwhile: his words are still shown', (
      t,
    ) async {
      desk.origin = 'movera';
      await openChat(t, desk);
      await t.enterText(replyBox, 'Half a sen');
      await leave(t);
      desk.status = 'closed';
      await openChat(t, desk);
      expect(find.text('Half a sen'), findsOneWidget);
    });
  });

  group('a new message', () {
    testWidgets('kept per topic and per trip, also after a restart', (t) async {
      await openWrite(t, topic: 'payment', trip: 'MV-1');
      await t.enterText(_message, 'The price');
      await leave(t);
      await restart();
      for (final (topic, trip) in [
        ('payment', 'MV-2'),
        ('payment', null),
        ('lost_item', 'MV-1'),
        (null, null),
      ]) {
        await openWrite(t, topic: topic, trip: trip);
        expect(wordsIn(t, _message), isEmpty, reason: '$topic $trip');
      }
      await openWrite(t, topic: 'payment', trip: 'MV-1');
      expect(wordsIn(t, _message), 'The price');
    });

    testWidgets('sent: gone', (t) async {
      await openWrite(t);
      await t.enterText(_message, 'All of it');
      await t.pump();
      await tapSend(t);
      expect(desk.sent.single['text'], 'All of it');
      expect(await onPhone('All of it'), isFalse);
      await openWrite(t);
      expect(wordsIn(t, _message), isEmpty);
    });

    testWidgets('an older phone draft he changed: offered again as it was '
        'saved, on every topic, and sent once', (t) async {
      final old = {
        LocalSupportRepository.key:
            '{"schemaVersion":1,"draft":'
            '{"subject":"Old","message":"draft"}}',
      };
      SharedPreferences.setMockInitialValues(old);
      await openWrite(t, phoneDrafts: LocalSupportRepository());
      expect(wordsIn(t, _message), 'Old\ndraft');
      await t.enterText(_message, 'Old draft, changed');
      await leave(t);
      await openWrite(
        t,
        topic: 'account',
        phoneDrafts: LocalSupportRepository(),
      );
      expect(wordsIn(t, _message), 'Old\ndraft');
      await t.enterText(_message, 'Old draft, changed');
      await tapSend(t);
      expect(desk.sent, hasLength(1));
      await openWrite(t, phoneDrafts: LocalSupportRepository());
      expect(wordsIn(t, _message), isEmpty);
    });

    testWidgets('words kept for this topic come before an older phone '
        'draft, which waits', (t) async {
      await openWrite(t);
      await t.enterText(_message, 'New words');
      await leave(t);
      await LocalSupportRepository().update('draft', {
        'subject': 'Old',
        'message': 'draft',
      });
      await openWrite(t, phoneDrafts: LocalSupportRepository());
      expect(wordsIn(t, _message), 'New words');
      await tapSend(t);
      await openWrite(t, phoneDrafts: LocalSupportRepository());
      expect(wordsIn(t, _message), 'Old\ndraft');
    });
  });

  testWidgets('signed out: gone, and a page still open does not put them '
      'back', (t) async {
    await openWrite(t);
    await t.enterText(_message, 'Secret one');
    await openChat(t, desk);
    await t.enterText(replyBox, 'Secret two');
    await t.pumpAndSettle();
    expect(await onPhone('Secret one'), isTrue);
    expect(await onPhone('Secret two'), isTrue);
    await t.runAsync(clearLocalUserData);
    expect(await onPhone('Secret'), isFalse);
    await t.enterText(replyBox, 'Secret three');
    await t.pumpAndSettle();
    expect(await onPhone('Secret'), isFalse);
    expect(t.takeException(), isNull);
    await openChat(t, desk);
    expect(wordsIn(t, replyBox), isEmpty);
  });

  testWidgets('what the phone has cannot be read: he writes as before', (
    t,
  ) async {
    await openChat(t, desk);
    await t.enterText(replyBox, 'x');
    await leave(t);
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      await prefs.setString(key, '{broken');
    }
    await openChat(t, desk);
    expect(wordsIn(t, replyBox), isEmpty);
    await sendReply(t, 'Hello again');
    expect(desk.sent.single['text'], 'Hello again');
  });
}
