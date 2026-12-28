import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';

/// Walk 2026-12-24 point 14 (REPORT-B, pictures 59 and 60): on the driver
/// web page with a mouse the menu's second page (Ride preferences,
/// Promotions, Driving logs, Settings) could not be reached: the pages took
/// no mouse drag and the dots were not buttons. Touch worked.
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    await loadDeferredScreens();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget menu() => const Scaffold(body: DriverSideMenu(isOnline: true));

  bool onSecondPage(WidgetTester t) {
    final pages = t.widget<PageView>(
      find.byKey(const ValueKey<String>('menu-pages')),
    );
    return (pages.controller?.page ?? 0).round() == 1;
  }

  testWidgets('a mouse drag to the left shows the second page', (t) async {
    await pumpDesignPage(t, menu());
    await t.drag(
      find.byKey(const ValueKey<String>('menu-pages')),
      const Offset(-300, 0),
      kind: PointerDeviceKind.mouse,
    );
    await t.pumpAndSettle();
    expect(onSecondPage(t), isTrue);
  });

  testWidgets('the second dot is a button to the second page', (t) async {
    await pumpDesignPage(t, menu());
    final handle = t.ensureSemantics();
    await t.tap(find.bySemanticsLabel('2 of 2'));
    await t.pumpAndSettle();
    expect(onSecondPage(t), isTrue);
    await t.tap(find.bySemanticsLabel('1 of 2'));
    await t.pumpAndSettle();
    expect(onSecondPage(t), isFalse);
    handle.dispose();
  });
}
