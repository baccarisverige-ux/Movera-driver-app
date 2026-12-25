import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/support/support_inbox.dart';
import 'package:movera/presentation/driver/support/support_words.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notice_fake_server.dart';

/// Approved picture wnot2 (owner 24 Dec): the support conversation stands in
/// Notifications from the moment he sends it, one row, read; support's
/// answer makes the same row new; a tap opens the conversation.
void main() {
  late FakeNoticeServer server;
  final now = DateTime.now().toUtc();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeNoticeServer();
    DriverAppTexts.language = 'en';
  });

  Finder row(String id) => find.byKey(ValueKey('notification-ticket-$id'));
  Finder dot(String id) =>
      find.byKey(ValueKey('notification-unread-ticket-$id'));
  Finder inRow(String id, String text) =>
      find.descendant(of: row(id), matching: find.text(text));
  Future<void> chip(WidgetTester tester, String name) async {
    final chip = find.byKey(ValueKey('notifications-chip-$name'));
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) => hostScreen(
    tester,
    ServerNotificationsScreen(
      account: server.session(),
      tickets: server.support(),
    ),
  );

  Map<String, Object?> words(String from, String text) => {
    'messageId': 'm1',
    'from': from,
    'text': text,
    'at': now.toIso8601String(),
  };

  Map<String, Object?> reply(
    String id,
    String ticket, {
    bool read = false,
    Duration ago = Duration.zero,
  }) => FakeNoticeServer.row(
    id,
    kind: 'support_reply',
    group: 'messages',
    read: read,
    title: 'Reply from Movera Support',
    body: 'You have a reply to your request.',
    at: now.subtract(ago),
    data: {'ticketId': ticket},
  );

  testWidgets('sent: one read row with his subject and his own words, under '
      'All and Messages only', (tester) async {
    server.tickets = [
      FakeNoticeServer.ticket(
        'T1',
        at: now,
        last: words('driver', 'The rider changed\nthe address in the car.'),
      ),
    ];
    await open(tester);
    for (final name in ['all', 'messages']) {
      await chip(tester, name);
      expect(row('T1'), findsOneWidget);
      expect(inRow('T1', 'Wrong drop-off address'), findsOneWidget);
      expect(
        inRow('T1', 'You: The rider changed the address in the car.'),
        findsOneWidget,
      );
      final local = now.toLocal();
      expect(inRow('T1', supportRowTime(local, local)), findsOneWidget);
      expect(dot('T1'), findsNothing);
      expect(find.text('Earlier'), findsOneWidget);
      expect(find.text('New'), findsNothing);
    }
    for (final name in ['trips', 'money', 'account']) {
      await chip(tester, name);
      expect(row('T1'), findsNothing);
    }
  });

  testWidgets('his words alone: the trip under them is on the card of the '
      'conversation', (tester) async {
    server.tickets = [
      FakeNoticeServer.ticket(
        'T1',
        at: now,
        last: words(
          'driver',
          SupportTrip(
            tripId: 'trp_01JFX2257077000',
            at: DateTime(2026, 12, 24, 21, 14),
            pickup: 'Storgatan, Södertälje',
            dropoff: 'Centralstationen, Stockholm',
            money: '299,00 kr',
          ).under('I found a bag'),
        ),
      ),
    ];
    await open(tester);
    expect(inRow('T1', 'You: I found a bag'), findsOneWidget);
  });

  testWidgets('answered: the same row is new, never beside its notices; a '
      'tap opens the conversation and reads it', (tester) async {
    server
      ..tickets = [
        FakeNoticeServer.ticket(
          'T1',
          unread: true,
          at: now,
          last: words('support', 'Hi! We are checking it now.'),
        ),
        FakeNoticeServer.ticket(
          'T0',
          subject: 'Missing payout',
          at: now.subtract(const Duration(days: 3)),
          last: words('driver', 'Thanks'),
        ),
      ]
      ..rows.addAll([
        reply('n2', 'T1'),
        reply('n1', 'T1', ago: const Duration(minutes: 3)),
      ])
      ..counts = {
        'total': 2,
        'important': 0,
        'byGroup': {'trips': 0, 'money': 0, 'account': 0, 'messages': 2},
        'ungrouped': 0,
      };
    await open(tester);
    await chip(tester, 'messages');
    expect(row('T1'), findsOneWidget);
    expect(dot('T1'), findsOneWidget);
    expect(dot('T0'), findsNothing);
    expect(
      inRow('T1', 'Movera Support: Hi! We are checking it now.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('notification-n1')), findsNothing);
    expect(find.byKey(const ValueKey('notification-n2')), findsNothing);
    expect(
      tester.getTopLeft(row('T1')).dy,
      lessThan(tester.getTopLeft(row('T0')).dy),
    );

    await tester.tap(row('T1'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SupportScreen>(find.byType(SupportScreen)).openTicketId,
      'T1',
    );
    // The notices are read at the server; the row itself is no notice.
    for (final id in ['n1', 'n2']) {
      expect(server.count('POST', '/api/v1/notifications/$id/read'), 1);
    }
    expect(server.seen.where((r) => r.url.path.contains('ticket-')), isEmpty);
    server.tickets!.first['unread'] = false;
    final reads = server.count('GET', '/api/v1/support/tickets');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(dot('T1'), findsNothing);
    expect(server.count('GET', '/api/v1/support/tickets'), reads + 1);
  });

  testWidgets('a server without the last words: nothing invented', (
    tester,
  ) async {
    server
      ..tickets = [
        FakeNoticeServer.ticket('sent', at: now),
        FakeNoticeServer.ticket('answered', unread: true, at: now),
        FakeNoticeServer.ticket(
          'wrote-back',
          at: now,
          category: 'payment',
          subject: 'Payout',
        ),
      ]
      ..rows.addAll([
        reply('n1', 'answered'),
        reply('n2', 'wrote-back', read: true, ago: const Duration(hours: 1)),
      ]);
    await open(tester);
    // All has no notice of support: who answered.
    expect(inRow('answered', 'Movera Support'), findsOneWidget);
    await chip(tester, 'messages');
    expect(inRow('sent', 'Problem with a ride'), findsOneWidget);
    expect(
      inRow('answered', 'You have a reply to your request.'),
      findsOneWidget,
    );
    expect(dot('answered'), findsOneWidget);
    // He wrote after support did: not support's old notice.
    expect(inRow('wrote-back', 'Payment or pay'), findsOneWidget);
  });

  testWidgets("support's answer comes while the list is open", (tester) async {
    server.tickets = [FakeNoticeServer.ticket('T1', at: now)];
    await open(tester);
    await chip(tester, 'messages');
    expect(dot('T1'), findsNothing);
    server
      ..tickets = [FakeNoticeServer.ticket('T1', unread: true, at: now)]
      ..rows.add(reply('n1', 'T1'));
    ForegroundNotices.instance.received({'kind': 'support_reply'});
    await tester.pumpAndSettle();
    expect(row('T1'), findsOneWidget);
    expect(dot('T1'), findsOneWidget);
  });

  testWidgets('the conversations cannot be read: the notices as before, and '
      'what was known stays', (tester) async {
    server
      ..tickets = null
      ..rows.add(reply('n1', 'T1'));
    await open(tester);
    await chip(tester, 'messages');
    expect(find.byKey(const ValueKey('notification-n1')), findsOneWidget);

    server.tickets = [FakeNoticeServer.ticket('T1', at: now)];
    ForegroundNotices.instance.received({});
    await tester.pumpAndSettle();
    expect(row('T1'), findsOneWidget);
    server.tickets = null;
    ForegroundNotices.instance.received({});
    await tester.pumpAndSettle();
    expect(row('T1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a message from Movera stays under Messages; an old read '
      'conversation waits for its page', (tester) async {
    server
      ..pageSize = 20
      ..tickets = [
        FakeNoticeServer.ticket('M', origin: 'movera', at: now),
        FakeNoticeServer.ticket(
          'old',
          at: now.subtract(const Duration(days: 40)),
        ),
      ]
      ..rows.addAll([
        for (var i = 0; i < 25; i++)
          FakeNoticeServer.row('t$i', at: now.subtract(Duration(days: i))),
      ]);
    await open(tester);
    expect(row('M'), findsNothing);
    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(row('old'), 400, scrollable: list);
    // It is the last: every notice is newer.
    expect(server.lists().where((u) => '$u'.contains('cursor')), hasLength(1));
    await chip(tester, 'messages');
    expect(row('M'), findsOneWidget);
  });

  for (final (width, scale, language) in const [
    (320.0, 1.0, 'sv'),
    (320.0, 2.0, 'fr'),
    (402.0, 3.12, 'fr'),
  ]) {
    testWidgets('$language $width at $scale: a long message is cut, nothing '
        'overflows', (tester) async {
      DriverAppTexts.language = language;
      addTearDown(() => DriverAppTexts.language = 'en');
      server.tickets = [
        FakeNoticeServer.ticket(
          'T1',
          unread: true,
          subject: 'Fel adress vid avlämningen',
          at: now,
          last: words('support', 'We are checking it now. ' * 40),
        ),
      ];
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await hostScreen(
        tester,
        ServerNotificationsScreen(
          account: server.session(),
          tickets: server.support(),
        ),
        size: Size(width, 800),
      );
      expect(row('T1'), findsOneWidget);
      expect(tester.getSize(row('T1')).height, lessThan(600));
      expect(tester.takeException(), isNull);
    });
  }
}
