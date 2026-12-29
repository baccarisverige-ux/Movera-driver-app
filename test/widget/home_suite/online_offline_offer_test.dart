// Split from test/widget_test.dart (step 54, Rule 25: no file over 1500 lines).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import '_helpers.dart';
import '../../harness/island_money_finder.dart';

void main() {
  registerCommonSetUp();

  testWidgets('Online state survives Scheduled Rides navigation and return', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));

    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    expect(find.text('ON'), findsOneWidget);

    await openPanel(tester);
    await openQuickPage(tester, 'home-quick-scheduled');

    expect(find.byType(ScheduledRidesScreen), findsOneWidget);
    expectNoException(tester);

    Navigator.of(tester.element(find.byType(ScheduledRidesScreen))).pop();
    await advanceAnimation(tester, const Duration(milliseconds: 420));

    expect(find.byType(DriverHome), findsOneWidget);
    // Still online, sheet open.
    // T18 (owner 27 Dec): sheet up the button reads "OFF" + a stop hand.
    expect(find.text('OFF'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-go-hand')), findsOneWidget);
    expectNoException(tester);
  });

  // T18 (owner 27 Dec): no hold any more. Sheet down a hold does nothing;
  // sheet up one tap on "OFF" goes offline, no question.
  testWidgets('T18: sheet down a hold stays online; sheet up one tap goes '
      'offline, no question', (WidgetTester tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    expect(find.text('ON'), findsOneWidget);

    final button = find.byKey(
      const ValueKey<String>('trip-radar-touch-target'),
    );
    final hold = await tester.startGesture(tester.getCenter(button));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await hold.up();
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('ON'), findsOneWidget);

    await openPanel(tester);
    await holdRadarOff(tester);
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('Go offline?'), findsNothing);
    expect(find.text('Go'), findsOneWidget);
    // Offline, a long press on the button asks nothing.
    await tester.longPress(find.text('Go'));
    await advanceAnimation(tester, const Duration(milliseconds: 320));
    expect(find.text('Go offline?'), findsNothing);
    expectNoException(tester);
  });

  // Owner correction 2026-11-28 (replaces 2026-11-26 tap-goes-offline):
  // sheet down, a tap on the scanning radar does nothing.
  testWidgets('2026-11-28: a tap on the scanning radar stays online', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    expect(find.text('ON'), findsOneWidget);
    await tester.tap(find.text('ON'));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('Go offline?'), findsNothing);
    expect(find.text('Go'), findsNothing);
    expect(find.text('ON'), findsOneWidget);
    expectNoException(tester);
  });

  testWidgets('2026-11-26: holding the island while online goes offline', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await wakeIsland(tester);
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    for (
      var i = 0;
      i < 20 && find.text('Finding trips').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('Finding trips'), findsOneWidget);
    final island = find.byKey(const ValueKey<String>('last-trip-launcher'));
    await tester.longPress(island);
    // T18: the thin ring empties back (1.6 s), then "Go".
    await advanceAnimation(tester, const Duration(milliseconds: 1700));
    expect(find.text('Go offline?'), findsNothing);
    expect(find.byType(DriverRideHistory), findsNothing);
    expect(find.text('Go'), findsOneWidget);
    expectNoException(tester);
  });

  testWidgets('Going offline cancels pending direct-offer state', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));

    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    expect(find.text('ON'), findsOneWidget);

    await openPanel(tester);
    await holdRadarOff(tester);

    expect(find.text('Go'), findsOneWidget);

    // Advance beyond the first direct-offer timer. Nothing may appear offline.
    await tester.pump(const Duration(milliseconds: 4200));
    expect(moneyShown('79,60 kr'), findsNothing);
    expect(find.text('Kungsgatan 42'), findsNothing);
    expect(find.text('Go'), findsOneWidget);
    expectNoException(tester);
  });

  testWidgets('Direct offer timeout returns Home to scanning state', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));

    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 3800));

    expect(moneyShown('79,60 kr'), findsOneWidget);
    // The Exclusive offer's Accept bar is up.
    expect(
      find.byKey(const ValueKey<String>('home-radar-exclusive')),
      findsOneWidget,
    );

    // Advance in small frames so the async route-preview continuation can
    // install and then fire the 15 s timeout timer.
    for (var i = 0; i < 40; i++) {
      if (moneyShown('79,60 kr').evaluate().isEmpty) break;
      await tester.pump(const Duration(milliseconds: 500));
    }

    expect(moneyShown('79,60 kr'), findsNothing);
    expect(find.text('Kungsgatan 42'), findsNothing);
    // The radar is itself again, or the demo's Radar trips follow at once
    // and it stands ready behind their sheet.
    expect(
      find.byKey(const ValueKey<String>('home-radar-exclusive')),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key == const ValueKey<String>('home-go-light') ||
            w.key == const ValueKey<String>('radar-accept'),
      ),
      findsWidgets,
    );
    expectNoException(tester);
  });

  testWidgets(
    'Top island screen cycles money faces and resets when radar starts',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpHome(tester, const Size(375, 812));
      await wakeIsland(tester);

      final launcher = find.byKey(const ValueKey<String>('last-trip-launcher'));
      expect(launcher, findsOneWidget);
      Future<void> tap() async {
        tester.widget<InkWell>(launcher).onTap!.call();
        await advanceAnimation(tester, const Duration(milliseconds: 520));
      }

      // Hidden → last trip → today → hidden (New Year design 1: no Ride
      // history face any more). No trip yet:
      // no last fare and 0,00 kr today (driver-u125: sample figures before).
      expect(moneyShown('•••• kr'), findsOneWidget);
      await tap();
      expect(find.text('LAST TRIP'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      await tap();
      expect(find.text('TODAY'), findsOneWidget);
      expect(moneyShown('0,00 kr'), findsOneWidget);
      await tap();
      expect(find.text('Ride history'), findsNothing);
      expect(moneyShown('•••• kr'), findsOneWidget);
      expect(moneyShown('0,00 kr'), findsNothing);
      expectNoException(tester);

      // Going online hides the money again.
      await tap();
      await tap();
      expect(moneyShown('0,00 kr'), findsOneWidget);
      await tester.tap(find.text('Go'));
      await tester.pump(const Duration(milliseconds: 1550));
      expect(find.text('ON'), findsOneWidget);
      // Let the screen finish its switch back to the hidden total.
      await tester.pump(const Duration(milliseconds: 500));
      expect(moneyShown('0,00 kr'), findsNothing);
      expectNoException(tester);
    },
  );
}
