import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/support/support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notice_fake_server.dart';

/// Job 4 step 6a (contract v0.18.202): the Meddelanden chip: support
/// replies and messages from Movera, one row per ticket, a tap opens the
/// ticket's chat as the push does.
void main() {
  late FakeNoticeServer server;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeNoticeServer();
    DriverAppTexts.language = 'en';
  });

  Finder chip(String name) => find.byKey(ValueKey('notifications-chip-$name'));
  Finder badge(String name) =>
      find.byKey(ValueKey('notifications-chip-badge-$name'));

  Future<void> openMessages(WidgetTester tester, {Widget? screen}) async {
    await hostScreen(
      tester,
      screen ?? ServerNotificationsScreen(account: server.session()),
    );
    await tester.ensureVisible(chip('messages'));
    await tester.pumpAndSettle();
    await tester.tap(chip('messages'));
    await tester.pumpAndSettle();
  }

  Map<String, Object?> reply(
    String id, {
    String? ticket,
    bool read = false,
    int minutesAgo = 0,
    String kind = 'support_reply',
  }) => FakeNoticeServer.row(
    id,
    kind: kind,
    group: 'messages',
    important: kind == 'movera_message',
    read: read,
    title: kind == 'movera_message' ? 'Movera' : 'Movera Support',
    body: 'text $id',
    at: DateTime.utc(2026, 12, 4, 21).subtract(Duration(minutes: minutesAgo)),
    data: ticket == null ? null : {'ticketId': ticket},
  );

  void counts(int messages) => server.counts = {
    'total': messages,
    'important': 0,
    'byGroup': {'trips': 0, 'money': 0, 'account': 0, 'messages': messages},
    'ungrouped': 0,
  };

  testWidgets('the chip badge shows byGroup.messages; none at zero', (
    tester,
  ) async {
    counts(2);
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    expect(
      find.descendant(of: badge('messages'), matching: find.text('2')),
      findsOneWidget,
    );
    for (final other in ['all', 'trips', 'money', 'account']) {
      expect(badge(other), findsNothing);
    }
    counts(0);
    await tester.fling(
      find.byType(Scrollable).last,
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(badge('messages'), findsNothing);
  });

  testWidgets('newest first; unread bold with a dot; chat icon for '
      'support, green M for Movera', (tester) async {
    server.rows.addAll([
      reply('s1', ticket: 'T-1', minutesAgo: 5),
      reply('m1', ticket: 'T-2', minutesAgo: 60, kind: 'movera_message'),
      reply('s0', ticket: 'T-3', minutesAgo: 600, read: true),
    ]);
    await openMessages(tester);
    final ys = [
      for (final id in ['s1', 'm1', 's0'])
        tester.getTopLeft(find.byKey(ValueKey('notification-$id'))).dy,
    ];
    expect(ys, [...ys]..sort());
    expect(
      find.byKey(const ValueKey('notification-unread-s1')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('notification-unread-s0')), findsNothing);
    expect(
      tester.widget<Text>(find.text('Movera Support').first).style!.fontWeight,
      FontWeight.w800,
    );
    final m = find.descendant(
      of: find.byKey(const ValueKey('notification-m1')),
      matching: find.text('M'),
    );
    expect(m, findsOneWidget);
    expect(tester.widget<Text>(m).style!.color, NoticeTile.green);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('notification-s1')),
        matching: find.byType(SvgPicture),
      ),
      findsOneWidget,
    );
  });

  testWidgets('notices of one ticket collapse into one row: the latest '
      'text, unread if any is', (tester) async {
    server.rows.addAll([
      reply('a3', ticket: 'T-1', minutesAgo: 1, read: true),
      reply('a2', ticket: 'T-1', minutesAgo: 2),
      reply('a1', ticket: 'T-1', minutesAgo: 3, read: true),
      reply('b1', ticket: 'T-2', minutesAgo: 4, read: true),
    ]);
    await openMessages(tester);
    expect(find.text('text a3'), findsOneWidget);
    expect(find.text('text a2'), findsNothing);
    expect(find.text('text a1'), findsNothing);
    expect(find.text('text b1'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('notification-unread-a3')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('notification-unread-b1')), findsNothing);
  });

  testWidgets('a tap opens that ticket\'s chat by the push\'s route; back '
      'reloads the list and the counts', (tester) async {
    server.rows.addAll([
      reply('a2', ticket: 'T-1'),
      reply('a1', ticket: 'T-1', minutesAgo: 5),
    ]);
    await openMessages(tester);
    final lists = server.lists().length;
    final countReads = server.count(
      'GET',
      '/api/v1/notifications/unread-counts',
    );
    await tester.tap(find.byKey(const ValueKey('notification-a2')));
    await tester.pumpAndSettle();
    final support = tester.widget<SupportScreen>(find.byType(SupportScreen));
    expect(support.openTicketId, 'T-1');
    // Every unread notice of the ticket is marked read.
    expect(server.count('POST', '/api/v1/notifications/a2/read'), 1);
    expect(server.count('POST', '/api/v1/notifications/a1/read'), 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ServerNotificationsScreen), findsOneWidget);
    expect(server.lists().length, greaterThan(lists));
    expect(
      server.count('GET', '/api/v1/notifications/unread-counts'),
      greaterThan(countReads),
    );
  });

  testWidgets('a row without a ticketId opens nothing and does not crash', (
    tester,
  ) async {
    server.rows.add(reply('x1'));
    await openMessages(tester);
    await tester.tap(find.byKey(const ValueKey('notification-x1')));
    await tester.pumpAndSettle();
    expect(find.byType(SupportScreen), findsNothing);
    expect(find.byType(ServerNotificationsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
