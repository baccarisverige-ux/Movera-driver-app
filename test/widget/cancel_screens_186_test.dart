import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

/// v0.18.186 (contract.json#cancelScreens; owner 2026-11-29 mockup-v1
/// "Everything now"): the driver's cancel before pickup in the new look:
/// reasons with their detail line and a "Behåll resan" button, no
/// "Räknas inte" (every give-back counts, L-c), the confirm says why, that
/// it counts, and that the ride goes to another driver. Fails on main.
Future<void> _settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() {
    DriverOfferRules.current = const DriverOfferRules(autoOffline: false);
    ExclusiveAnswers.instance.reset();
  });
  tearDown(() => DriverOfferRules.current = const DriverOfferRules());

  testWidgets('before pickup: new reasons sheet and confirm', (tester) async {
    WaybillStore.reset();
    addTearDown(() {
      WaybillStore.reset();
      tester.binding.setSurfaceSize(null);
    });
    await tester.binding.setSurfaceSize(const Size(393, 852));
    await tester.pumpWidget(
      const MaterialApp(
        home: AcceptRide(fare: '111,02 kr', category: 'Comfort'),
      ),
    );
    await _settle(tester, 20);
    tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .open();
    await _settle(tester, 17);
    final more = find.byKey(const ValueKey('current-trip-more'));
    await tester.ensureVisible(more);
    await _settle(tester, 2);
    await tester.tap(more);
    await _settle(tester, 6);
    await tester.tap(find.byKey(const ValueKey('active-ride-cancel-option')));
    await _settle(tester, 6);

    expect(find.byKey(const ValueKey('trip-cancel-keep')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('cancel-reason-not-counted')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(
        const ValueKey('trip-cancel-reason-vehicle_issue_before_start'),
      ),
    );
    await _settle(tester, 6);
    expect(find.text('Cancel this ride?'), findsOneWidget);
    // Decision 319: the reason in a card of its own, with "Change".
    expect(find.text('Reason'), findsOneWidget);
    expect(find.text('Vehicle problem'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    expect(find.textContaining('Every cancel counts'), findsOneWidget);
    expect(
      find.textContaining('The ride is sent to another driver.'),
      findsOneWidget,
    );
    // The blue pill keeps the ride.
    await tester.tap(find.byKey(const ValueKey('keep-trip-cancellation')));
    await _settle(tester, 6);
    expect(find.text('Cancel this ride?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
