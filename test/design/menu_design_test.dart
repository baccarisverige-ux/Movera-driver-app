import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/presentation/driver/support/support_chat_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../menu/menu_pages.dart';
import 'design_pages_harness.dart';

/// The main menu in the new design (approved picture wmenu5): the support
/// card, then two pages of rows with dots; every row opens what it opened.
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    // The parts download for real outside the fake clock (as on a phone).
    await loadDeferredScreens();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget menu() => const Scaffold(body: DriverSideMenu(isOnline: true));

  testWidgets('the picture (393 x 852, en), both pages', (t) async {
    final key = await pumpDesignPage(t, menu());
    expect(find.text('Menu'), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-support-card')), findsOneWidget);
    for (final row in [
      'Wallet',
      'Ride history',
      'Notifications',
      'Scheduled rides',
    ]) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    expect(find.byKey(const ValueKey('menu-live-status')), findsOneWidget);
    // T16: the robot is a picture file; wait for it before the shot.
    await t.runAsync(() async {
      final robot = find.byKey(const ValueKey('support-card-robot'));
      await precacheImage(t.widget<Image>(robot).image, t.element(robot));
    });
    await t.pump();
    await designShot(t, key, 'wmenu5-built-1');

    await showMenuSecondPage(t);
    for (final row in ['Ride preferences', 'Driving logs', 'Settings']) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    await designShot(t, key, 'wmenu5-built-2');
  });

  // Each row opens the same page as before (DriverSideMenuV1).
  for (final (label, secondPage, screen) in [
    ('Wallet', false, 'WalletScreen'),
    ('Ride history', false, 'DriverRideHistory'),
    ('Scheduled rides', false, 'ScheduledRidesScreen'),
    ('Ride preferences', true, 'Preferences'),
    ('Driving logs', true, 'DrivingLogs'),
    ('Settings', true, 'Settings'),
  ]) {
    testWidgets('"$label" opens $screen', (t) async {
      await pumpDesignPage(t, menu());
      if (secondPage) await showMenuSecondPage(t);
      await t.tap(find.text(label));
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == screen),
        findsWidgets,
        reason: label,
      );
    });
  }

  // T16 (owner approved, APPROVED-driver-menu-ai.png): the AI robot in
  // place of the car, a lighter card; words and tap unchanged.
  testWidgets('the support card shows the AI robot on #F8F8FB', (t) async {
    await pumpDesignPage(t, menu());
    final card = find.byKey(const ValueKey('menu-support-card'));
    final robot = find.descendant(
      of: card,
      matching: find.byKey(const ValueKey('support-card-robot')),
    );
    expect(robot, findsOneWidget);
    final image = t.widget<Image>(robot).image as AssetImage;
    expect(image.assetName, 'assets/images/support_robot.png');
    expect(t.getSize(robot), const Size(50, 50));
    expect(
      find.descendant(of: card, matching: find.byType(ClipOval)),
      findsOneWidget,
    );
    final fill = t
        .widget<Material>(
          find.descendant(of: card, matching: find.byType(Material)).first,
        )
        .color;
    expect(fill, const Color(0xFFF8F8FB));
    expect(SupportChatCard.background, const Color(0xFFF8F8FB));
    expect(
      find.descendant(
        of: card,
        matching: find.text('Chat with Movera Support'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the support card opens Support', (t) async {
    await pumpDesignPage(t, menu());
    await t.tap(find.byKey(const ValueKey('menu-support-card')));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'SupportScreen',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the X closes the menu', (t) async {
    await pumpDesignPage(
      t,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => menu())),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('driver-side-menu')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('movera-page-close')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('driver-side-menu')), findsNothing);
  });
}
