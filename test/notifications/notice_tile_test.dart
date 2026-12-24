import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/widgets/movera_page.dart';

/// Job 4 step 5b: one tile for the server's notices and the demo's.
void main() {
  final now = DateTime(2026, 12, 4, 21, 44);
  final at = now.subtract(const Duration(hours: 3));

  Future<void> show(WidgetTester tester, NoticeTileData data) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NoticeTile(data: data, now: now, onTap: () {}),
          ),
        ),
      );

  testWidgets('a server notice shows exactly like a demo notice with the '
      'same content', (tester) async {
    final demo = NoticeTileData.demo(
      DriverNotice(
        id: 'x',
        kind: DriverNoticeKind.payoutSent,
        title: 'Utbetalning skickad',
        body: '2 450,00 kr är på väg',
        at: at,
      ),
      fresh: true,
    );
    final server = NoticeTileData.server(
      ServerNotification(
        notificationId: 'x',
        kind: 'payout_sent',
        title: 'Utbetalning skickad',
        body: '2 450,00 kr är på väg',
        at: at,
        read: false,
        group: NoticeGroup.money,
      ),
    );
    expect(server, demo);

    await show(tester, demo);
    final demoTexts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .toList();
    final demoIcon = tester.widget<SvgPicture>(find.byType(SvgPicture));
    await show(tester, server);
    expect(
      tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList(),
      demoTexts,
    );
    expect(
      tester.widget<SvgPicture>(find.byType(SvgPicture)).bytesLoader,
      demoIcon.bytesLoader,
    );
    expect(find.text(noticeTimeLabel(at, now)), findsOneWidget);
  });

  test('the icon is picked by group first, then by kind', () {
    expect(
      noticeMark(group: NoticeGroup.money, kind: 'other').icon,
      MoveraIcon.wallet,
    );
    expect(
      noticeMark(group: NoticeGroup.trips, kind: 'reservation_new').icon,
      MoveraIcon.calendar,
    );
    // A cancelled ride shows an X.
    expect(
      noticeMark(group: NoticeGroup.trips, kind: 'reservation_cancelled').icon,
      MoveraIcon.closeCircle,
    );
    expect(
      noticeMark(group: NoticeGroup.messages, kind: 'support_reply').icon,
      MoveraIcon.letter,
    );
    expect(
      noticeMark(group: NoticeGroup.messages, kind: 'movera_message').icon,
      MoveraIcon.letter,
    );
    expect(
      noticeMark(group: NoticeGroup.account, kind: 'signed_in_elsewhere').icon,
      MoveraIcon.shieldWarning,
    );
    // No group (an older row): by kind as before.
    expect(noticeMark(kind: 'fleet_invitation').icon, MoveraIcon.buildings2);
    expect(noticeMark(kind: 'unknown').icon, MoveraIcon.bell);
  });

  testWidgets('unread is bold with a dot; the dot is red', (tester) async {
    ServerNotification row({bool read = false, bool important = false}) =>
        ServerNotification(
          notificationId: 'n1',
          kind: 'reservation_new',
          title: 'Ny bokning',
          body: 'b',
          at: at,
          read: read,
          important: important,
          group: NoticeGroup.trips,
        );
    await show(tester, NoticeTileData.server(row()));
    expect(
      tester.widget<Text>(find.text('Ny bokning')).style!.fontWeight,
      FontWeight.w600,
    );
    final dot = find.byKey(const ValueKey('notification-unread-n1'));
    expect(dot, findsOneWidget);
    expect(
      (tester.widget<Container>(dot).decoration! as BoxDecoration).color,
      NoticeTile.dot,
    );
    await show(tester, NoticeTileData.server(row(important: true)));
    expect(
      (tester.widget<Container>(dot).decoration! as BoxDecoration).color,
      NoticeTile.dot,
    );
    await show(tester, NoticeTileData.server(row(read: true)));
    expect(dot, findsNothing);
    expect(
      tester.widget<Text>(find.text('Ny bokning')).style!.fontWeight,
      FontWeight.w500,
    );
  });

  test('noticeTimeLabel: now, minutes, hours, yesterday, days', () {
    expect(noticeTimeLabel(now, now), 'Just now');
    expect(
      noticeTimeLabel(now.subtract(const Duration(minutes: 5)), now),
      '5 min ago',
    );
    expect(noticeTimeLabel(DateTime(2026, 12, 1, 9), now), '3 days ago');
  });
}
