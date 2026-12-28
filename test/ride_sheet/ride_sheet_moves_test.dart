// Decision 319, A.1 to A.5: the sheet's three places, its own sliding and
// the moments it opens by itself, on the real ride screen.
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';

import '../widget/home_top_harness.dart' show topFrames, endTop;
import 'ride_sheet_harness.dart';

AcceptRide _still() => sheetRide(justAccepted: false);

/// A slow finger: no flick when it lets go.
Future<void> _slide(WidgetTester tester, double dy, {double x = 201}) async {
  final finger = await tester.startGesture(Offset(x, sheetTop(tester) + 110));
  for (var i = 0; i < 20; i++) {
    await finger.moveBy(Offset(0, dy / 20));
    await tester.pump(const Duration(milliseconds: 30));
  }
  await tester.pump(const Duration(milliseconds: 200));
  await finger.moveBy(Offset.zero);
  await finger.up();
}

void main() {
  testWidgets('three places: small 130, open 483, pulled 556', (tester) async {
    await pumpSheet(tester, (_) => _still());
    expect(874 - sheetTop(tester), 130);
    expect(byKey('ride-sheet-foot'), findsNothing);
    expect(byKey('ride-sheet-search').hitTestable(), findsOneWidget);
    expect(find.text('Anna'), findsOneWidget);
    await openSheet(tester);
    expect(874 - sheetTop(tester), closeTo(483, 1));
    expect(byKey('ride-sheet-menu').hitTestable(), findsOneWidget);
    expect(byKey('ride-sheet-search'), findsNothing);
    final foot = tester.getRect(byKey('ride-sheet-foot'));
    expect(foot.top, 774);
    // The white card is cut by the lower part, the waybill is behind it.
    final card = tester.getRect(byKey('ride-white-card'));
    expect(card.bottom - foot.top, closeTo(8, 1));
    expect(byKey('current-waybill-shortcut').hitTestable(), findsNothing);
    await pullSheet(tester);
    expect(874 - sheetTop(tester), closeTo(556, 1));
    expect(byKey('current-waybill-shortcut').hitTestable(), findsOneWidget);
    expect(tester.getRect(byKey('ride-sheet-foot')), foot);
    await endTop(tester);
  });

  testWidgets('it follows the finger; the lower part never moves; soft back at '
      'both ends', (tester) async {
    await pumpSheet(tester, (_) => _still());
    await openSheet(tester);
    final open = sheetTop(tester);
    final foot = tester.getRect(byKey('ride-sheet-foot'));

    // Past the highest place, and softly back to it.
    var finger = await tester.startGesture(Offset(201, open + 110));
    await finger.moveBy(const Offset(0, -10));
    await tester.pump();
    expect(sheetTop(tester), closeTo(open - 10, .5));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 30));
    }
    final highest = 874 - 556.0;
    expect(sheetTop(tester), lessThan(highest - 10));
    expect(tester.getRect(byKey('ride-sheet-foot')), foot);
    await tester.pump(const Duration(milliseconds: 200));
    await finger.moveBy(Offset.zero);
    await finger.up();
    await topFrames(tester, 15);
    expect(sheetTop(tester), closeTo(highest, 1));

    // Back to open, then a little too low: it comes back.
    await _slide(tester, 80);
    await topFrames(tester, 15);
    expect(sheetTop(tester), closeTo(open, 1));
    await _slide(tester, 40);
    await topFrames(tester, 15);
    expect(sheetTop(tester), closeTo(open, 1));

    // Far down: it closes.
    await _slide(tester, 290);
    await topFrames(tester, 15);
    expect(874 - sheetTop(tester), closeTo(130, 1));
    await endTop(tester);
  });

  testWidgets('a small vibration when he opens it by hand', (tester) async {
    final felt = watchVibration(tester);
    await pumpSheet(tester, (_) => _still());
    await _slide(tester, -120);
    await topFrames(tester, 12);
    expect(sheetAt(tester), greaterThan(.5));
    expect(felt, ['lightImpact']);
    await endTop(tester);
  });

  testWidgets('a touch on the dark map lowers it; the menu opens', (
    tester,
  ) async {
    await pumpSheet(tester, (_) => _still());
    expect(byKey('ride-sheet-dim'), findsNothing);
    await openSheet(tester);
    await tester.tap(byKey('ride-sheet-menu'));
    await topFrames(tester, 5);
    expect(find.byType(DriverSideMenu), findsOneWidget);
    await tester.tap(byKey('movera-page-close'));
    await topFrames(tester, 5);
    expect(find.byType(DriverSideMenu), findsNothing);
    await tester.tapAt(const Offset(200, 250));
    await topFrames(tester, 10);
    expect(sheetAt(tester), closeTo(0, .002));
    await endTop(tester);
  });

  // Double check of build 101, no 5: the X stopped at the open menu.
  testWidgets('the X of a page opened from the menu closes the menu too; '
      'its Back shows the menu', (tester) async {
    await pumpSheet(tester, (_) => _still());
    await openSheet(tester);
    Future<void> openHistory() async {
      await tester.tap(byKey('ride-sheet-menu'));
      await topFrames(tester, 5);
      await tester.tap(find.text('Ride history'));
      await topFrames(tester, 8);
      expect(find.byType(DriverRideHistory), findsOneWidget);
    }

    await openHistory();
    await tester.tap(find.byTooltip('Back').hitTestable().last);
    await topFrames(tester, 8);
    expect(find.byType(DriverRideHistory), findsNothing);
    expect(find.byType(DriverSideMenu).hitTestable(), findsOneWidget);
    await tester.tap(find.text('Ride history'));
    await topFrames(tester, 8);
    await tester.tap(byKey('movera-page-close').hitTestable().last);
    await topFrames(tester, 8);
    expect(find.byType(DriverRideHistory), findsNothing);
    expect(find.byType(DriverSideMenu), findsNothing);
    expect(byKey('ride-sheet-menu').hitTestable(), findsOneWidget);
    await endTop(tester);
  });

  group('opens by itself', () {
    testWidgets('1.5 seconds after the accept, without a vibration', (
      tester,
    ) async {
      final felt = watchVibration(tester);
      await pumpSheet(tester, (_) => sheetRide());
      await topFrames(tester, 11);
      expect(sheetAt(tester), closeTo(0, .002));
      await topFrames(tester, 12);
      expect(874 - sheetTop(tester), closeTo(483, 1));
      expect(felt, isEmpty);
      await endTop(tester);
    });

    testWidgets('not when he took it himself before', (tester) async {
      await pumpSheet(tester, (_) => sheetRide());
      await openSheet(tester);
      sheetPanel(tester).controller!.close();
      await topFrames(tester, 40);
      expect(sheetAt(tester), closeTo(0, .002));
      await endTop(tester);
    });

    testWidgets('not for a ride that comes back after a restart', (
      tester,
    ) async {
      await pumpSheet(tester, (_) => sheetRide(restored: true));
      await topFrames(tester, 40);
      expect(sheetAt(tester), closeTo(0, .002));
      await endTop(tester);
    });

    for (final (name, stage, stops, there) in [
      ('pickup', ActiveRideStage.headingToPickup, 0, 59.3399),
      ('stop', ActiveRideStage.onTrip, 1, 59.3449),
      ('drop-off', ActiveRideStage.onTrip, 0, 59.3499),
    ]) {
      testWidgets('at the $name, once', (tester) async {
        final car = RideCar(carStart);
        await pumpSheet(
          tester,
          (_) => sheetRide(
            stage: stage,
            stops: stops,
            car: car,
            justAccepted: false,
          ),
        );
        await topFrames(tester, 20);
        expect(sheetAt(tester), closeTo(0, .002));
        car.drive(GeoPoint(there, 18.0686));
        await topFrames(tester, 12);
        // The controller waits before it takes a far jump.
        await tester.pump(const Duration(seconds: 6));
        car.drive(GeoPoint(there, 18.0686));
        await topFrames(tester, 12);
        expect(sheetAt(tester), greaterThan(.5));
        if (name == 'drop-off') {
          expect(find.text('Arrived'), findsOneWidget);
        }
        // Lowered by hand at the same place: it stays down.
        sheetPanel(tester).controller!.close();
        await topFrames(tester, 8);
        car.drive(GeoPoint(there + .00002, 18.0686));
        await topFrames(tester, 12);
        expect(sheetAt(tester), closeTo(0, .002));
        await endTop(tester);
      });
    }
  });

  testWidgets('held Start trip: the check mark, then the sheet closes', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      (_) => sheetRide(stage: ActiveRideStage.waitingForRider),
    );
    await openSheet(tester);
    await holdFor(tester, byKey('active-ride-primary-action'));
    await topFrames(tester, 2);
    expect(
      find.descendant(
        of: byKey('ride-step-done'),
        matching: find.text('Trip started'),
      ),
      findsOneWidget,
    );
    expect(byKey('active-ride-panel-onTrip'), findsOneWidget);
    expect(sheetAt(tester), greaterThan(.5));
    await shoot(tester, 'films/hold-3-started');
    await topFrames(tester, 14);
    expect(sheetAt(tester), closeTo(0, .002));
    await openSheet(tester);
    expect(byKey('ride-step-done'), findsNothing);
    expect(find.text('Finish trip'), findsOneWidget);
    await endTop(tester);
  });

  testWidgets('the sheet moves a little under a held finger: still held', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      (_) => sheetRide(stage: ActiveRideStage.waitingForRider),
    );
    await openSheet(tester);
    final open = sheetAt(tester);
    final finger = await tester.startGesture(
      tester.getCenter(byKey('active-ride-primary-action')),
    );
    await topFrames(tester, 5);
    // Its content was measured again: a few points down and back.
    sheetPanel(tester).controller!.panelPosition = open - .08;
    await topFrames(tester, 2);
    sheetPanel(tester).controller!.panelPosition = open;
    await topFrames(tester, 12);
    expect(byKey('ride-step-done'), findsOneWidget);
    await finger.up();
    await topFrames(tester, 12);
    await endTop(tester);
  });

  testWidgets('reduced motion: it is there at once', (tester) async {
    await pumpSheet(tester, (_) => _still(), stillMotion: true);
    await tester.tap(byKey('ride-sheet-head'));
    await tester.pump();
    await tester.pump();
    expect(874 - sheetTop(tester), closeTo(483, 1));
    await endTop(tester);
  });

  testWidgets('a mouse wheel or a sideways finger does not move it', (
    tester,
  ) async {
    await pumpSheet(tester, (_) => _still());
    await openSheet(tester);
    final before = sheetTop(tester);
    final pointer = TestPointer(9, PointerDeviceKind.mouse)
      ..hover(Offset(201, before + 200));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 60)));
    await tester.dragFrom(Offset(150, before + 200), const Offset(120, 4));
    await topFrames(tester, 5);
    expect(sheetTop(tester), closeTo(before, .5));
    await endTop(tester);
  });
}
