// The device run's HISTORY step (integration_test/staging/trip_money.dart
// `_history`) could not open the menu after Rate → Done: online and
// waiting, the island said "Finding trips" and tucked the menu button until
// it was touched. Test Lab run 44951732597. The menu now stays in place.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/staging/driver_steps.dart';
import '../widget/home_suite/_helpers.dart';
import 'island_money_finder.dart';

/// pumpUntil's timeout is wall-clock time: under a loaded full-suite run a
/// few pumps of Home took the whole 2 s it had, so the menu's animation had
/// no time to finish (flaky in the full run, green alone). The wait still
/// ends as soon as the menu shows; only a real failure waits this long.
const _budget = Duration(seconds: 30);

void main() {
  registerCommonSetUp();

  testWidgets('Finding trips: the menu stays in place and takes the tap', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await wakeIsland(tester);
    final menu = find.byTooltip('Menu').hitTestable();
    expect(menu, findsOneWidget);

    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 2200));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('Finding trips'), findsOneWidget);

    // Owner 2026-12-23: the menu is a button of its own beside the island,
    // which is not touched for it.
    expect(menu, findsOneWidget);
    expect(await homeMenuTappable(tester, menu, timeout: _budget), isTrue);
    expect(find.text('Finding trips'), findsOneWidget);

    await tester.tap(byKey('last-trip-launcher'));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('Finding trips'), findsNothing);
    expect(menu, findsOneWidget);
    // The touch only closed the waiting face: the island did not move on.
    expect(moneyShown('•••• kr'), findsOneWidget);

    await tester.tap(menu);
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(byKey('driver-side-menu'), findsOneWidget);
    expectNoException(tester);
  });

  testWidgets('Menu already tappable: the island is not touched', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await wakeIsland(tester);
    final menu = find.byTooltip('Menu').hitTestable();
    expect(await homeMenuTappable(tester, menu, timeout: _budget), isTrue);
    expect(moneyShown('•••• kr'), findsOneWidget);
    expectNoException(tester);
  });
}
