// Guard, green on main: the notice of booked ride 2 is opened also while the
// notice of booked ride 1 and its page are open. Booked rides lists every
// ride, so the one of the notice is never hidden by another one's page.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

import 'notice_fake_server.dart';

void main() {
  setUp(() => DriverAppTexts.language = 'en');
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('the notice of ride 2 tapped with ride 1 open', (tester) async {
    final server = FakeNoticeServer();
    for (final id in ['n1', 'n2']) {
      server.rows.add(FakeNoticeServer.row(id, kind: 'reservation_offered'));
    }
    List<Object?> read() => [
      for (final row in server.rows)
        if (row['read'] == true) row['notificationId'],
    ];
    final session = server.session();
    await hostScreen(
      tester,
      ServerNotificationsScreen(account: session, openNotificationId: 'n1'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ScheduledRidesScreen), findsOneWidget);
    expect(read(), ['n1']);

    // As the app root does for a tapped phone notice.
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(
            MaterialPageRoute<void>(
              builder: (_) => ServerNotificationsScreen(
                account: session,
                openNotificationId: 'n2',
              ),
            ),
          ),
    );
    await tester.pumpAndSettle();
    expect(read(), ['n1', 'n2']);
    final top = tester.element(find.byType(ScheduledRidesScreen));
    expect(ModalRoute.of(top)!.isCurrent, isTrue);
    expect(
      find.byType(ScheduledRidesScreen, skipOffstage: false),
      findsNWidgets(2),
    );
  });
}
