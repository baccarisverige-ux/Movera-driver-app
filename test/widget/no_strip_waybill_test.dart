// Join clash (no-strip x ride waybill, decision 319): the waybill over an
// ordinary page kept the top free for a black strip (DriverPageTop.hasStrip
// was true on every page). No page has the strip any more (owner 24 Dec 01:34),
// so over an ordinary page the waybill is a white page from the very edge,
// padding for the time itself, with dark status text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:movera/widgets/navigation_transition.dart';

import 'home_top_harness.dart';

final _record = WaybillRecord(
  tripId: 'trip-ns',
  statusLabel: WaybillRecord.currentTrip,
  issuedAt: DateTime(2026, 11, 14, 22, 55),
  fare: '263,95 kr',
  service: 'Movera',
  riderName: 'Rider',
  pickup: 'Street 1',
  dropoff: 'Street 2',
  source: WaybillRecord.moveraRadarSource,
  driverName: 'Driver',
  vehicle: 'Car',
  licensePlate: 'ABC 123',
  passengerCapacity: 4,
);

class _Page extends StatelessWidget {
  const _Page();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Trip details')),
    body: Builder(
      builder: (context) => TextButton(
        key: const ValueKey('open'),
        onPressed: () => showMoveraWaybillSheet(context, _record),
        child: const Text('Waybill'),
      ),
    ),
  );
}

void main() {
  testWidgets('the waybill over an ordinary page starts at the very edge', (
    tester,
  ) async {
    final (nav, _) = await pumpTop(tester);
    nav.currentState!.push(RightToLeftTransition(const _Page())).ignore();
    await topFrames(tester, 10);
    await tester.tap(find.byKey(const ValueKey('open')));
    await topFrames(tester, 10);
    final waybill = find.byKey(const ValueKey('waybill-trip-ns'));
    expect(waybill, findsOneWidget);
    expect(
      tester.getTopLeft(waybill).dy,
      0,
      reason: 'no room kept for a strip',
    );
    expect(statusIcons(), Brightness.dark);
    await endTop(tester);
  });
}
