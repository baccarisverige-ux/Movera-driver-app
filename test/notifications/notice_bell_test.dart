import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/presentation/driver/documents/onboarding_refresh.dart';
import 'package:movera/presentation/driver/home/notifications_bell.dart';

import 'notice_fake_server.dart';

/// Job 4 step 6c (contract v0.18.202): the Home bell shows `important` from
/// `GET /notifications/unread-counts`: nothing at 0, 1 to 10, "+10" above.
void main() {
  late FakeNoticeServer server;

  setUp(() {
    server = FakeNoticeServer();
    homeBadgesMissing = false;
  });

  void counts({int total = 0, int important = 0}) => server.counts = {
    'total': total,
    'important': important,
    'byGroup': {'trips': total, 'money': 0, 'account': 0, 'messages': 0},
    'ungrouped': 0,
  };

  test('the badge text: none at 0, the number for 1 to 10, +10 above', () {
    expect(bellBadgeText(0), isNull);
    for (var n = 1; n <= 10; n++) {
      expect(bellBadgeText(n), '$n');
    }
    expect(bellBadgeText(11), '+10');
    expect(bellBadgeText(250), '+10');
  });

  test('the count is `important` from the counts endpoint, one call', () async {
    counts(total: 40, important: 3);
    final session = server.session();
    await session.refreshUnread();
    expect(session.unreadNotifications.value, 3);
    expect(server.seen.map((r) => r.url.path), [
      '/api/v1/notifications/unread-counts',
    ]);
  });

  test('a failed read keeps the last value', () async {
    counts(important: 4);
    final session = server.session();
    await session.refreshUnread();
    server.failCounts = true;
    await session.refreshUnread();
    expect(session.unreadNotifications.value, 4);
  });

  test('Home\'s badges (resume, back from the list) read the counts', () async {
    counts(total: 9, important: 2);
    server.override['GET /api/v1/driver/home-badges'] = (_) =>
        FakeNoticeServer.json(200, {
          'profile': {
            'driverId': 'd1',
            'accountStatus': 'active',
            'firstName': 'A',
            'version': 1,
          },
          'notifications': {
            'items': [for (var i = 0; i < 9; i++) FakeNoticeServer.row('n$i')],
          },
          'reminders': {'items': <Object>[]},
          'onboardingSettings': null,
        });
    final session = server.session();
    await refreshHomeBadges(session);
    expect(session.unreadNotifications.value, 2);
  });

  Future<void> showBell(WidgetTester tester, int value) async {
    final session = server.session()..unreadNotifications.value = value;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: NotificationsBell(session: session, onTap: () {}),
          ),
        ),
      ),
    );
  }

  final count = find.byKey(const ValueKey('home-notifications-count'));

  testWidgets('the bell: no badge at 0, 7, then +10; the icon is the same', (
    tester,
  ) async {
    await showBell(tester, 0);
    expect(count, findsNothing);
    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('home-notifications-bell')),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.icon, Icons.notifications_none_rounded);
    await showBell(tester, 7);
    expect(
      find.descendant(of: count, matching: find.text('7')),
      findsOneWidget,
    );
    await showBell(tester, 12);
    expect(
      find.descendant(of: count, matching: find.text('+10')),
      findsOneWidget,
    );
  });

  testWidgets('a push while the app is open refreshes the bell', (
    tester,
  ) async {
    counts(important: 5);
    await showBell(tester, 1);
    ForegroundNotices.instance.received(const {'kind': 'support_reply'});
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: count, matching: find.text('5')),
      findsOneWidget,
    );
  });
}
