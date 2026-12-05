import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

import 'notice_fake_server.dart';

/// Job 4 step 5c (contract v0.18.202): the chips Alla / Resor / Pengar /
/// Konto / Meddelanden, one list per chip, paging with the cursor.
void main() {
  late FakeNoticeServer server;

  setUp(() {
    server = FakeNoticeServer();
    DriverAppTexts.language = 'en';
  });
  tearDown(() => DriverAppTexts.language = 'en');

  Finder chip(String name) => find.byKey(ValueKey('notifications-chip-$name'));

  Future<void> tapChip(WidgetTester tester, String name) async {
    await tester.ensureVisible(chip(name));
    await tester.pumpAndSettle();
    await tester.tap(chip(name));
  }

  Finder list([String tab = 'all']) => find
      .descendant(
        of: find.byKey(PageStorageKey<String>('notifications-list-$tab')),
        matching: find.byType(Scrollable),
      )
      .first;

  const chipNames = ['all', 'trips', 'money', 'account', 'messages'];

  for (final code in ['sv', 'en', 'fr']) {
    testWidgets('five chips in order, labels from the contract table ($code)', (
      tester,
    ) async {
      DriverAppTexts.language = code;
      await hostScreen(
        tester,
        ServerNotificationsScreen(account: server.session()),
      );
      final xs = [
        for (final name in chipNames) tester.getTopLeft(chip(name)).dx,
      ];
      expect(xs, [...xs]..sort());
      expect(
        find.descendant(of: chip('all'), matching: find.text(tr.filterAll)),
        findsOneWidget,
      );
      for (final group in NoticeGroup.values) {
        expect(
          find.descendant(
            of: chip(group.name),
            matching: find.text(noticeGroupLabels[group.name]![code]!),
          ),
          findsOneWidget,
        );
      }
      expect(
        NoticeGroup.trips.label,
        {'sv': 'Resor', 'en': 'Trips', 'fr': 'Courses'}[code],
      );
    });
  }

  testWidgets('Alla requests excludeGroup=messages; each chip its own group', (
    tester,
  ) async {
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    expect(server.lists().last.queryParametersAll['excludeGroup'], [
      'messages',
    ]);
    expect(server.lists().last.queryParameters.containsKey('group'), isFalse);
    for (final group in NoticeGroup.values) {
      await tapChip(tester, group.name);
      await tester.pumpAndSettle();
      expect(server.lists().last.queryParametersAll['group'], [group.name]);
      expect(
        server.lists().last.queryParameters.containsKey('excludeGroup'),
        isFalse,
      );
    }
  });

  testWidgets('switching chips shows the cached list at once, then '
      'refreshes; coming back keeps the scroll position', (tester) async {
    for (var i = 0; i < 30; i++) {
      server.rows.add(
        FakeNoticeServer.row(
          't$i',
          at: DateTime.utc(2026, 12, 4, 10).subtract(Duration(minutes: i)),
        ),
      );
    }
    server.rows.add(
      FakeNoticeServer.row('m1', kind: 'payout_sent', group: 'money'),
    );
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    await tester.drag(list(), const Offset(0, -600));
    await tester.pumpAndSettle();
    final scrolled = tester.state<ScrollableState>(list()).position.pixels;
    expect(scrolled, greaterThan(0));

    await tapChip(tester, 'money');
    await tester.pumpAndSettle();
    expect(find.text('Title m1'), findsOneWidget);

    final before = server.lists().length;
    await tapChip(tester, 'all');
    await tester.pump();
    // Cached at once, before the refresh answered.
    expect(find.byKey(const ValueKey('notification-t10')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(server.lists().length, before + 1);
    expect(tester.state<ScrollableState>(list()).position.pixels, scrolled);
  });

  testWidgets('each chip has its own empty state; Pengar\'s says today', (
    tester,
  ) async {
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    final texts = <String, String>{
      'all': tr.notifNone,
      'trips': tr.notifEmptyTrips,
      'money': tr.notifEmptyMoney,
      'account': tr.notifEmptyAccount,
      'messages': tr.notifEmptyMessages,
    };
    for (final name in chipNames) {
      await tapChip(tester, name);
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('notifications-empty-$name')), findsOneWidget);
      expect(find.text(texts[name]!), findsOneWidget, reason: name);
    }
    expect(tr.notifEmptyMoney.toLowerCase(), contains('today'));
    expect(texts.values.toSet(), hasLength(5));
  });

  testWidgets('paging uses the cursor with no duplicates; a failed page '
      'shows a retry row', (tester) async {
    server.pageSize = 10;
    for (var i = 0; i < 25; i++) {
      server.rows.add(
        FakeNoticeServer.row(
          'p$i',
          at: DateTime.utc(2026, 12, 4, 10).subtract(Duration(minutes: i)),
        ),
      );
    }
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    server.failNextPage = true;
    await tester.fling(list(), const Offset(0, -3000), 3000);
    await tester.pumpAndSettle();
    final retry = find.byKey(const ValueKey('notifications-page-retry'));
    await tester.scrollUntilVisible(retry, 300, scrollable: list());
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    for (var round = 0; round < 4; round++) {
      await tester.fling(list(), const Offset(0, -3000), 3000);
      await tester.pumpAndSettle();
    }
    final cursors = [
      for (final u in server.lists()) u.queryParameters['cursor'],
    ];
    expect(cursors.where((c) => c == '10').length, 2); // failed + retried
    expect(cursors, contains('20'));
    // Every row once, top to bottom.
    await tester.drag(list(), const Offset(0, 20000));
    await tester.pumpAndSettle();
    final shown = <String>[];
    for (var step = 0; step < 40; step++) {
      for (final e
          in find
              .byWidgetPredicate(
                (w) =>
                    w is InkWell &&
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith(
                      'notification-p',
                    ),
              )
              .evaluate()) {
        final id = ((e.widget.key! as ValueKey<String>).value);
        if (!shown.contains(id)) shown.add(id);
      }
      await tester.drag(list(), const Offset(0, -150));
      await tester.pumpAndSettle();
    }
    expect(shown, [for (var i = 0; i < 25; i++) 'notification-p$i']);
    expect(find.byKey(const ValueKey('notification-p24')).evaluate().length, 1);
    expect(retry, findsNothing);
  });

  testWidgets('pull to refresh and app resume reload the list and the counts', (
    tester,
  ) async {
    server.rows.add(FakeNoticeServer.row('n1'));
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    final lists = server.lists().length;
    final counts = server.count('GET', '/api/v1/notifications/unread-counts');
    expect(counts, greaterThan(0));
    await tester.fling(list(), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(server.lists().length, lists + 1);
    expect(
      server.count('GET', '/api/v1/notifications/unread-counts'),
      counts + 1,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(server.lists().length, lists + 2);
    expect(
      server.count('GET', '/api/v1/notifications/unread-counts'),
      counts + 2,
    );
  });

  testWidgets('a tap marks the row read on screen first, then on the server', (
    tester,
  ) async {
    server.rows.add(
      FakeNoticeServer.row('n1', kind: 'other', group: 'account'),
    );
    server.override['POST /api/v1/notifications/n1/read'] = (_) async {
      await Future<void>(() {});
      return FakeNoticeServer.json(200, server.rows.first);
    };
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    expect(
      find.byKey(const ValueKey('notification-unread-n1')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('notification-n1')));
    await tester.pump();
    expect(find.byKey(const ValueKey('notification-unread-n1')), findsNothing);
    await tester.pumpAndSettle();
    expect(server.count('POST', '/api/v1/notifications/n1/read'), 1);
  });

  for (final name in ['all', 'trips']) {
    testWidgets('the tap routes by kind work from the $name chip', (
      tester,
    ) async {
      server.rows.add(FakeNoticeServer.row('r1', kind: 'reservation_new'));
      await hostScreen(
        tester,
        ServerNotificationsScreen(account: server.session()),
      );
      await tapChip(tester, name);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('notification-r1')));
      await tester.pumpAndSettle();
      expect(find.byType(ScheduledRidesScreen), findsOneWidget);
    });
  }

  testWidgets('a fleet row opens My fleet from the Konto chip', (tester) async {
    server.rows.add(
      FakeNoticeServer.row('f1', kind: 'fleet_invitation', group: 'account'),
    );
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: server.session()),
    );
    await tapChip(tester, 'account');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notification-f1')));
    await tester.pumpAndSettle();
    expect(find.byType(MyFleetScreen), findsOneWidget);
  });

  for (final code in ['sv', 'fr']) {
    testWidgets('at 320 pt and large text the chips scroll sideways ($code)', (
      tester,
    ) async {
      DriverAppTexts.language = code;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await hostScreen(
        tester,
        ServerNotificationsScreen(account: server.session()),
        size: const Size(320, 700),
      );
      expect(tester.takeException(), isNull);
      final row = find.byKey(const ValueKey('notifications-chips'));
      expect(
        tester.widget<SingleChildScrollView>(row).scrollDirection,
        Axis.horizontal,
      );
      await tester.ensureVisible(chip('messages'));
      await tester.pumpAndSettle();
      await tapChip(tester, 'messages');
      await tester.pumpAndSettle();
      expect(server.lists().last.queryParametersAll['group'], ['messages']);
      expect(tester.takeException(), isNull);
    });
  }
}
