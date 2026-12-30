import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/widgets/movera_page.dart';

import 'notice_fake_server.dart';

/// Approved picture wnot1 (2026-12-24): the pages' header with the "Notiser"
/// title, white chips with the selected one black, Nytt / Tidigare bands,
/// how long ago on the right, the red dot on the grey icon, grey read
/// titles, the device name.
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

  testWidgets('the header: "Notiser" centred, Back and X', (tester) async {
    await open(tester);
    final title = find.text('Notiser');
    expect(title, findsOneWidget);
    expect(tester.widget<Text>(title).style!.fontWeight, FontWeight.w500);
    expect(tester.getCenter(title).dx, closeTo(200, 1));
    expect(find.text(tr.notifications), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    // Two ways out.
    expect(find.byKey(const ValueKey('movera-page-close')), findsOneWidget);
    await tester.tap(find.byTooltip(tr.back));
    await tester.pumpAndSettle();
    expect(find.byType(ServerNotificationsScreen), findsNothing);
  });

  testWidgets('chips: the selected one black with white words, the others '
      'white; the Meddelanden badge', (tester) async {
    server.counts = {
      'total': 2,
      'important': 0,
      'byGroup': {'trips': 0, 'money': 0, 'account': 0, 'messages': 2},
      'ungrouped': 0,
    };
    await open(tester);
    expect(find.byType(ChoiceChip), findsNothing);
    Finder chip(String name) =>
        find.byKey(ValueKey('notifications-chip-$name'));
    Text label(String name) => tester.widget<Text>(
      find.descendant(of: chip(name), matching: find.byType(Text)).first,
    );
    Color fill(String name) =>
        (tester
                    .widget<Container>(
                      find
                          .descendant(
                            of: chip(name),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration)
            .color!;
    expect(label('all').style!.fontWeight, FontWeight.w600);
    expect(label('all').style!.color, Colors.white);
    expect(fill('all'), NoticeTile.ink);
    expect(label('trips').style!.color, NoticeTile.ink);
    expect(fill('trips'), Colors.white);
    // 44 pt to touch, the pill is 32.
    expect(tester.getSize(chip('trips')).height, greaterThanOrEqualTo(44));
    expect(
      find.byKey(const ValueKey('notifications-chip-badge-messages')),
      findsOneWidget,
    );
    await tester.tap(chip('trips'));
    await tester.pumpAndSettle();
    expect(fill('trips'), NoticeTile.ink);
    expect(fill('all'), Colors.white);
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
    await tester.ensureVisible(
      find.byKey(const ValueKey('notifications-chip-all')),
    );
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

  testWidgets('the red dot on the icon of an unread row only; the grey icon; '
      'how long ago on the right; read titles grey', (tester) async {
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
    expect(dot('i1'), NoticeTile.dot);
    expect(dot('n1'), NoticeTile.dot);
    expect(find.byKey(const ValueKey('notification-unread-r1')), findsNothing);
    final time = find.byKey(const ValueKey('notification-time-i1'));
    final mark = find.byKey(const ValueKey('notification-mark-i1'));
    expect(
      find.descendant(
        of: mark,
        matching: find.byKey(const ValueKey('notification-unread-i1')),
      ),
      findsOneWidget,
    );
    expect(tester.getTopRight(time).dx, closeTo(400 - 15.64, .1));
    expect(tester.widget<Text>(time).data, tr.justNow);
    expect(
      tester
          .widget<MoveraPageIcon>(
            find.descendant(of: mark, matching: find.byType(MoveraPageIcon)),
          )
          .color,
      // Null: the mode's icon grey (dark mode G1), today's in light.
      isNull,
    );
    expect(MoveraTokens.light.icon, MoveraPageColors.icon);
    expect(
      tester.widget<Text>(find.text('Läst')).style!.color,
      NoticeTile.readTitle,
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
