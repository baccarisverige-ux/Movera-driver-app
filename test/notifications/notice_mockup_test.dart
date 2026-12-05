import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';

import 'notice_fake_server.dart';

/// Owner-approved mockup (Rules plan/screens-2026-12-04-driver-messages/
/// mockup-alla.png, mockup-meddelanden.png): big "Notiser" title, text tabs
/// with a green underline, Nytt / Tidigare, the time on the right with the
/// dot before it, monochrome marks, grey read titles, the device name.
void main() {
  late FakeNoticeServer server;
  final now = DateTime.now();

  setUp(() {
    server = FakeNoticeServer();
    DriverAppTexts.language = 'sv';
  });
  tearDown(() => DriverAppTexts.language = 'en');

  Future<void> open(WidgetTester tester) =>
      hostScreen(tester, ServerNotificationsScreen(account: server.session()));

  testWidgets('a big bold "Notiser" title, no app bar title', (tester) async {
    await open(tester);
    final title = tester.widget<Text>(
      find.byKey(const ValueKey('notifications-title')),
    );
    expect(title.data, 'Notiser');
    expect(title.style!.fontSize, greaterThanOrEqualTo(30));
    expect(title.style!.fontWeight, FontWeight.w800);
    expect(find.text(tr.notifications), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    // A way out (the mockup draws none; the app keeps a back arrow).
    expect(find.byKey(const ValueKey('notifications-back')), findsOneWidget);
  });

  testWidgets('text tabs: selected bold ink with a green underline, the '
      'others grey; the Meddelanden badge', (tester) async {
    server.counts = {
      'total': 2,
      'important': 0,
      'byGroup': {'trips': 0, 'money': 0, 'account': 0, 'messages': 2},
      'ungrouped': 0,
    };
    await open(tester);
    expect(find.byType(ChoiceChip), findsNothing);
    Text label(String name) => tester.widget<Text>(
      find
          .descendant(
            of: find.byKey(ValueKey('notifications-chip-$name')),
            matching: find.byType(Text),
          )
          .first,
    );
    expect(label('all').style!.fontWeight, FontWeight.w800);
    expect(label('all').style!.color, NoticeTile.ink);
    expect(label('trips').style!.color, NoticeTile.grey);
    final line = find.byKey(const ValueKey('notifications-tab-underline'));
    expect(line, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('notifications-chip-all')),
        matching: line,
      ),
      findsOneWidget,
    );
    expect(
      (tester.widget<Container>(line).decoration! as BoxDecoration).color,
      NoticeTile.green,
    );
    expect(
      find.byKey(const ValueKey('notifications-chip-badge-messages')),
      findsOneWidget,
    );
  });

  testWidgets('Nytt holds the unread rows, Tidigare the read ones', (
    tester,
  ) async {
    server.rows.addAll([
      FakeNoticeServer.row('u1', at: now.toUtc()),
      FakeNoticeServer.row(
        'r1',
        read: true,
        at: now.toUtc().subtract(const Duration(minutes: 5)),
      ),
    ]);
    await open(tester);
    final nytt = find.byKey(const ValueKey('notifications-section-new'));
    final tidigare = find.byKey(
      const ValueKey('notifications-section-earlier'),
    );
    expect(tester.widget<Text>(nytt).data, 'Nytt');
    expect(tester.widget<Text>(tidigare).data, 'Tidigare');
    double y(Finder f) => tester.getTopLeft(f).dy;
    expect(y(nytt), lessThan(y(find.byKey(const ValueKey('notification-u1')))));
    expect(
      y(find.byKey(const ValueKey('notification-u1'))),
      lessThan(y(tidigare)),
    );
    expect(
      y(tidigare),
      lessThan(y(find.byKey(const ValueKey('notification-r1')))),
    );
  });

  testWidgets('a row moves from Nytt to Tidigare when it is read (a tap), '
      'and only then', (tester) async {
    server.rows.addAll([
      FakeNoticeServer.row(
        'u1',
        kind: 'other',
        group: 'account',
        at: now.toUtc(),
      ),
      FakeNoticeServer.row(
        'u2',
        kind: 'other',
        group: 'account',
        at: now.toUtc().subtract(const Duration(minutes: 1)),
      ),
    ]);
    await open(tester);
    final tidigare = find.byKey(
      const ValueKey('notifications-section-earlier'),
    );
    expect(tidigare, findsNothing);
    // Opening the screen or switching tabs reads nothing.
    await tester.ensureVisible(
      find.byKey(const ValueKey('notifications-chip-account')),
    );
    await tester.tap(find.byKey(const ValueKey('notifications-chip-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notifications-chip-all')));
    await tester.pumpAndSettle();
    expect(tidigare, findsNothing);
    await tester.tap(find.byKey(const ValueKey('notification-u2')));
    await tester.pumpAndSettle();
    expect(tidigare, findsOneWidget);
    double y(Finder f) => tester.getTopLeft(f).dy;
    expect(
      y(find.byKey(const ValueKey('notification-u1'))),
      lessThan(y(tidigare)),
    );
    expect(
      y(tidigare),
      lessThan(y(find.byKey(const ValueKey('notification-u2')))),
    );
  });

  test('the time on the right: clock today, Igår, weekday, date', () {
    final at = DateTime(2026, 12, 4, 21, 44);
    expect(noticeClockLabel(DateTime(2026, 12, 4, 21, 42), at), '21:42');
    expect(noticeClockLabel(DateTime(2026, 12, 3, 9), at), 'Igår');
    expect(noticeClockLabel(DateTime(2026, 11, 30, 9), at), 'Mån');
    expect(noticeClockLabel(DateTime(2026, 11, 28, 9), at), '28 nov');
    // The boundary: a weekday up to 5 days back, then the date.
    expect(noticeClockLabel(DateTime(2026, 11, 29, 23, 59), at), 'Sön');
    expect(noticeClockLabel(DateTime(2026, 11, 28, 23, 59), at), '28 nov');
  });

  testWidgets('the dot before the time: red when important, green otherwise; '
      'monochrome mark on light grey; read titles grey', (tester) async {
    server.rows.addAll([
      FakeNoticeServer.row('i1', important: true, at: now.toUtc()),
      FakeNoticeServer.row('n1', at: now.toUtc()),
      FakeNoticeServer.row(
        'r1',
        read: true,
        title: 'Läst',
        at: now.toUtc().subtract(const Duration(minutes: 1)),
      ),
    ]);
    await open(tester);
    Color dot(String id) =>
        (tester
                    .widget<Container>(
                      find.byKey(ValueKey('notification-unread-$id')),
                    )
                    .decoration!
                as BoxDecoration)
            .color!;
    expect(dot('i1'), NoticeTile.dotImportant);
    expect(dot('n1'), NoticeTile.dotNormal);
    final time = find.byKey(const ValueKey('notification-time-i1'));
    expect(
      tester
          .getTopLeft(find.byKey(const ValueKey('notification-unread-i1')))
          .dx,
      lessThan(tester.getTopLeft(time).dx),
    );
    expect(tester.widget<Text>(time).data, DriverDates.time(now));
    final circle = tester.widget<Container>(
      find.byKey(const ValueKey('notification-mark-n1')),
    );
    expect((circle.decoration! as BoxDecoration).color, NoticeTile.markTint);
    expect(
      tester.widget<Text>(find.text('Läst')).style!.color,
      NoticeTile.grey,
    );
  });

  testWidgets('signed in elsewhere shows data.deviceName', (tester) async {
    server.rows.add(
      FakeNoticeServer.row(
        'd1',
        kind: 'signed_in_elsewhere',
        group: 'account',
        important: true,
        title: 'Inloggning från en annan enhet',
        body: 'Var det inte du? Tryck här.',
        at: now.toUtc(),
        data: {'deviceName': 'iPhone 15'},
      ),
    );
    expect(
      ServerNotification.fromJson(server.rows.single.cast()).deviceName,
      'iPhone 15',
    );
    await open(tester);
    expect(
      find.text('iPhone 15 · Var det inte du? Tryck här.'),
      findsOneWidget,
    );
  });
}
