import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/documents/documents.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Job 4 step 5d: a demo build opens the same notifications screen as a
/// live build, filled with the demo's notices; the old demo screen is gone.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openFromMenu(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: DriverRuntimeScope(
          session: controller,
          homeBuilder: () => const SizedBox(),
          child: const Scaffold(body: DriverSideMenu()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.notifications));
    await tester.pumpAndSettle();
  }

  testWidgets('demo builds open the same screen, filled with demo data', (
    tester,
  ) async {
    final feed = DriverNotificationFeed.instance
      ..reset()
      ..arrivals = const [];
    final now = feed.now;
    feed
      ..add(DriverNotices.highDemand(now))
      ..add(
        DriverNotices.documentExpiring(
          now,
          documentId: 'DOC-INS-418',
          title: () => 'Insurance letter',
          shortTitle: () => 'Insurance',
          when: () => 'in 7 days',
        ),
      );
    expect(feed.unread, 5);
    await openFromMenu(tester);
    expect(find.byType(ServerNotificationsScreen), findsOneWidget);
    expect(feed.unread, 0);
    expect(find.text(tr.noticeBonusProgressTitle), findsOneWidget);
    expect(find.text(tr.noticePayoutSentTitle), findsOneWidget);
    expect(find.text('Insurance letter expires in 7 days'), findsOneWidget);
    expect(find.byType(DemandAreaMap), findsOneWidget);
    // New since the list opened: still marked while it is open.
    expect(
      find.byKey(const ValueKey('notification-unread-demo-bonus')),
      findsOneWidget,
    );

    // Pengar: the payout and the bonus only.
    await tester.tap(find.byKey(const ValueKey('notifications-chip-money')));
    await tester.pumpAndSettle();
    expect(find.text(tr.noticePayoutSentTitle), findsOneWidget);
    expect(find.text('Insurance letter expires in 7 days'), findsNothing);

    // Konto: Upload new opens Documents.
    await tester.tap(find.byKey(const ValueKey('notifications-chip-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload new'));
    await tester.pumpAndSettle();
    expect(find.byType(DriverDocuments), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('the old demo screen is retired', () {
    expect(
      File(
        'lib/presentation/driver/notifications/driver_notifications_screen.dart',
      ).existsSync(),
      isFalse,
    );
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        expect(
          entity.readAsStringSync().contains('DriverNotificationsScreen('),
          isFalse,
          reason: entity.path,
        );
      }
    }
  });
}
