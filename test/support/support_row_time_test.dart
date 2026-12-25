// Every row of a support conversation says the date and the time of its last
// message, today too; the year only when it is another one.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/notifications/support_conversations.dart';
import 'package:movera/presentation/driver/support/support_inbox_page.dart';
import 'package:movera/presentation/driver/support/support_words.dart';

import '../design/design_pages_harness.dart';
import 'support_chat_fixture.dart';

final _now = DateTime(2026, 12, 25, 14, 30);

ServerTicket _ticket(
  String id,
  String status,
  DateTime? last, {
  String subject = 'Help',
  bool unread = false,
  DateTime? message,
}) => ServerTicket(
  id: id,
  subject: subject,
  category: 'help',
  status: status,
  unread: unread,
  lastMessageAt: last,
  lastMessage: message == null
      ? null
      : ServerTicketMessage(
          fromSupport: true,
          text: 'We are looking.',
          at: message,
        ),
);

Widget _list(List<ServerTicket> tickets) => SupportInboxPage(
  tickets: Future.value(tickets),
  topics: Future.value(const ['ride_dispute', 'payment']),
  onWrite: () {},
  onTopic: (_) {},
  onRetry: () {},
  onTicket: (_) {},
  clock: () => _now,
);

Widget _notices(List<ServerTicket> tickets) => Scaffold(
  body: ListView(
    children: [
      for (final row in SupportConversations.into(
        const <ServerNotification>[],
        tickets,
      ))
        NoticeTile(data: NoticeTileData.server(row), now: _now, onTap: () {}),
    ],
  ),
);

void main() {
  setUpAll(loadDesignFonts);
  tearDown(() => DriverAppTexts.language = 'en');

  Finder inRow(String id, String text) =>
      find.descendant(of: byName(id), matching: find.text(text));

  final tickets = [
    _ticket('today', 'pending', DateTime(2026, 12, 25, 8, 5), unread: true),
    _ticket('days', 'open', DateTime(2026, 12, 21, 21, 52)),
    _ticket('older', 'closed', DateTime(2025, 11, 3, 9, 0)),
    _ticket('unknown', 'open', null),
    // The message's own time when the server sends the message.
    _ticket(
      'message',
      'open',
      DateTime(2026, 12, 20, 1, 1),
      message: DateTime(2026, 12, 20, 18, 40),
    ),
  ];

  for (final (lang, today, days, older) in [
    ('en', '25 Dec · 08:05', '21 Dec · 21:52', '3 Nov 2025 · 09:00'),
    ('sv', '25 dec. · 08:05', '21 dec. · 21:52', '3 nov. 2025 · 09:00'),
    ('fr', '25 déc. · 08:05', '21 déc. · 21:52', '3 nov. 2025 · 09:00'),
  ]) {
    testWidgets('$lang: Support\'s own list', (t) async {
      DriverAppTexts.language = lang;
      await pumpDesignPage(t, _list(tickets));
      String status(String code) => liveTicketStatus(code);
      expect(
        inRow('live-ticket-today', '${status('pending')} · $today'),
        findsOneWidget,
      );
      expect(
        inRow('live-ticket-days', '${status('open')} · $days'),
        findsOneWidget,
      );
      expect(
        inRow('live-ticket-older', '${status('closed')} · $older'),
        findsOneWidget,
      );
      expect(inRow('live-ticket-unknown', status('open')), findsOneWidget);
      expect(
        find.descendant(
          of: byName('live-ticket-message'),
          matching: find.textContaining('18:40'),
        ),
        findsOneWidget,
      );
      expect(byName('live-ticket-unread-today'), findsOneWidget);
    });

    testWidgets('$lang: the row in Notifications', (t) async {
      DriverAppTexts.language = lang;
      await pumpDesignPage(t, _notices(tickets));
      for (final (id, time) in [
        ('today', today),
        ('days', days),
        ('older', older),
      ]) {
        expect(
          t
              .widget<Text>(
                find.byKey(ValueKey('notification-time-ticket-$id')),
              )
              .data,
          time,
        );
      }
    });

    testWidgets('$lang: 320 wide, 200 %: nothing is cut', (t) async {
      DriverAppTexts.language = lang;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (final page in [_list(tickets), _notices(tickets)]) {
        await pumpDesignPage(t, page);
        t.view.physicalSize = const Size(320, 568);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    });
  }

  testWidgets('another notice keeps its own time words', (t) async {
    final notice = ServerNotification(
      notificationId: 'n1',
      kind: 'payout_sent',
      title: 'Payout',
      body: 'On its way',
      at: _now.subtract(const Duration(minutes: 12)),
      read: true,
    );
    await pumpDesignPage(
      t,
      Scaffold(
        body: NoticeTile(
          data: NoticeTileData.server(notice),
          now: _now,
          onTap: () {},
        ),
      ),
    );
    expect(find.text(noticeTimeLabel(notice.at, _now)), findsOneWidget);
  });

  testWidgets('the pictures', (t) async {
    DriverAppTexts.language = 'fr';
    final some = [
      _ticket(
        'a',
        'pending',
        DateTime(2026, 12, 25, 8, 5),
        subject: 'Prix ou paiement • 21 déc. 21:38',
        unread: true,
        message: DateTime(2026, 12, 25, 8, 5),
      ),
      _ticket(
        'b',
        'closed',
        DateTime(2026, 12, 21, 21, 52),
        subject: 'Objet perdu • 20 déc. 18:10',
        message: DateTime(2026, 12, 21, 21, 52),
      ),
    ];
    await designShot(t, await pumpDesignPage(t, _list(some)), 'support-list');
    await designShot(
      t,
      await pumpDesignPage(t, _notices(some)),
      'support-notices',
    );
  });
}
