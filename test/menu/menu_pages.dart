import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The new main menu (wmenu5) has two pages: Profile, Wallet, Ride
/// history, Notifications, Scheduled rides on the first; Car types,
/// Campaigns, Driving logs, Settings on the second. One swipe to the left.
Future<void> showMenuSecondPage(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const ValueKey<String>('menu-pages')),
    const Offset(-300, 0),
  );
  await tester.pumpAndSettle();
}
