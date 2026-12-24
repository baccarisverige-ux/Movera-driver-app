// Build 94: on every iPhone the ride sheet was laid out 0 x 0, because the
// iPhone's PointerInterceptor loosens what the panel gives the sheet. The
// ride page with the iPhone's own wrapper: the sheet is whole, it opens by
// touch and by hand, and the dark and the shield follow it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../harness/iphone_interceptor.dart';
import '../widget/home_top_harness.dart' show topFrames, endTop;
import 'ride_sheet_harness.dart';

const _phone = Size(402, 874);

final Map<String, AcceptRide Function()> _rides = {
  'on the way to the pickup': () => sheetRide(justAccepted: false),
  'waiting': () => sheetRide(stage: ActiveRideStage.waitingForRider),
  'the trip is going': () => sheetRide(stage: ActiveRideStage.onTrip),
};

void main() {
  setUp(() {
    // Every test has the iPhone's wrapper (flutter_test_config.dart).
    expect(
      PointerInterceptorPlatform.instance,
      isA<IPhonePointerInterceptor>(),
    );
  });

  for (final MapEntry(key: name, value: ride) in _rides.entries) {
    testWidgets('$name: the sheet is whole, by touch and by hand', (
      tester,
    ) async {
      await pumpSheet(tester, (_) => ride(), top: 59);
      if (sheetAt(tester) > .1) {
        await tester.tapAt(const Offset(200, 250));
        await topFrames(tester, 12);
      }
      Rect sheet() => tester.getRect(byKey('active-ride-panel'));
      final panel = sheetPanel(tester);
      void whole() {
        expect(sheet().width, _phone.width);
        expect(sheet().left, 0);
        expect(sheet().height, closeTo(panel.maxHeight, .01));
      }

      // Small: only its head is in sight, and no dark.
      whole();
      expect(_phone.height - sheet().top, 130);
      expect(byKey('ride-sheet-dim'), findsNothing);
      await shoot(tester, 'iphone/$name-small');

      // A touch on its head opens it: the map goes dark, the shield is in
      // reach.
      await tester.tap(byKey('ride-sheet-head').hitTestable());
      await topFrames(tester, 12);
      whole();
      final open = sheet().top;
      expect(open, lessThan(_phone.height - 300));
      expect(byKey('ride-white-card').hitTestable(), findsOneWidget);
      expect(tester.getRect(byKey('ride-sheet-dim')), Offset.zero & _phone);
      await shoot(tester, 'iphone/$name-open');

      // By hand: down, and up again.
      Future<void> slide(double dy) async {
        final finger = await tester.startGesture(Offset(201, sheet().top + 60));
        for (var i = 0; i < 20; i++) {
          await finger.moveBy(Offset(0, dy / 20));
          await tester.pump(const Duration(milliseconds: 30));
        }
        await tester.pump(const Duration(milliseconds: 200));
        await finger.moveBy(Offset.zero);
        await finger.up();
        await topFrames(tester, 15);
      }

      await slide(290);
      expect(_phone.height - sheet().top, closeTo(130, 1));
      expect(byKey('ride-sheet-dim'), findsNothing);
      await slide(-200);
      expect(sheet().top, closeTo(open, 1));

      // A touch on the dark lowers it.
      await tester.tapAt(const Offset(200, 250));
      await topFrames(tester, 12);
      expect(_phone.height - sheet().top, closeTo(130, 1));
      whole();

      // The shield stands over the small sheet and opens the toolkit.
      final shield = byKey('active-ride-safety-button').hitTestable();
      expect(tester.getRect(shield).bottom, lessThanOrEqualTo(sheet().top));
      await tester.tap(shield);
      await topFrames(tester, 8);
      expect(find.byType(SafetyToolKits), findsOneWidget);

      expect(IPhoneSizes.smaller, isEmpty);
      expect(tester.takeException(), isNull);
      await endTop(tester);
    });
  }

  // A ride that comes back never opens its sheet by itself on the road, so
  // the small one is the driver's only way to it.
  for (final (name, ride) in [
    ('on the way to the pickup', () => sheetRide(restored: true)),
    (
      'waiting',
      () => sheetRide(stage: ActiveRideStage.waitingForRider, restored: true),
    ),
    (
      'the trip is going',
      () => sheetRide(stage: ActiveRideStage.onTrip, restored: true),
    ),
    (
      'on the way to a stop',
      () => sheetRide(stage: ActiveRideStage.onTrip, restored: true, stops: 1),
    ),
  ]) {
    testWidgets('after a restart, $name: the small sheet is there and opens by '
        'hand', (tester) async {
      await pumpSheet(tester, (_) => ride(), top: 59);
      await topFrames(tester, 25);
      expect(sheetAt(tester), closeTo(0, .002));
      expect(byKey('ride-sheet-dim'), findsNothing);
      final sheet = tester.getRect(byKey('active-ride-panel'));
      expect(sheet.width, _phone.width);
      expect(_phone.height - sheet.top, 130);
      final head = byKey('ride-sheet-head').hitTestable();
      expect(tester.getSize(head).width, greaterThan(200));
      await shoot(tester, 'iphone/restart-$name');

      final finger = await tester.startGesture(tester.getCenter(head));
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await finger.up();
      await topFrames(tester, 15);
      expect(sheetAt(tester), greaterThan(.3));
      expect(byKey('ride-white-card').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await endTop(tester);
    });
  }

  testWidgets('an offer over the ride: whole, and the sheet comes back', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      (_) => sheetRide(stage: ActiveRideStage.onTrip),
      top: 59,
      offers: true,
    );
    await topFrames(tester, 28);
    final card = tester.getRect(byKey('on-trip-radar-offer-button'));
    // Owner 24 Dec (wnext1): the sheet from edge to edge, its Accept bar
    // down through the phone's bottom edge.
    expect(card.width, _phone.width);
    expect(card.left, 0);
    expect(card.bottom, _phone.height);
    expect(byKey('active-ride-safety-above-offer').hitTestable(), findsOne);
    await shoot(tester, 'iphone/offer');
    await tester.tap(byKey('on-trip-radar-deny').hitTestable());
    await topFrames(tester, 20);
    expect(byKey('on-trip-radar-offer-button'), findsNothing);
    final sheet = tester.getSize(byKey('active-ride-panel'));
    expect(sheet.width, _phone.width);
    expect(sheet.height, closeTo(sheetPanel(tester).maxHeight, .01));
    expect(IPhoneSizes.smaller, isEmpty);
    expect(tester.takeException(), isNull);
    await endTop(tester);
  });
}
