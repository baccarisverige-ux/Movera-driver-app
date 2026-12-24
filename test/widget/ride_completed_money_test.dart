import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';

/// Owner decision 2026-10-27: Ride completed showed three money lines (Trip
/// total, Movera commission, You get). REPLACED by RIDE COMPLETED wdone7
/// (owner, approved 11:58 UTC 24 Dec): ONLY Trip total (what the rider
/// pays); no 'Your share', no 'Movera's fee' here. Still no waiting, pickup
/// pay or bonus line. S5 J5d (contract v0.18.82 moneyBase.commission): the
/// commission is the server's number on the record and is never worked out
/// on the phone; it stays on the record, not on this screen.
WaybillRecord _record({
  String? riderFare = '184,00 kr',
  String? commission = '17,00 kr',
}) => WaybillRecord(
  tripId: 'trip-rc',
  statusLabel: WaybillRecord.completed,
  issuedAt: DateTime(2026, 10, 27, 14, 5),
  // Earnings 131,20 + pickup pay 6,80 + waiting 9,00 + bonus 20,00.
  fare: '167,00 kr',
  service: 'Comfort',
  riderName: 'Sara',
  pickup: 'Odengatan 1, Stockholm',
  dropoff: 'Solna centrum, Solna',
  source: WaybillRecord.localDemoSource,
  driverName: 'Ali',
  vehicle: 'Toyota',
  licensePlate: 'ABC 123',
  passengerCapacity: 4,
  waitingFee: '9,00 kr',
  driverBonus: '20 kr',
  riderFare: riderFare,
  commission: commission,
  // v0.18.87 commissionRow: the server also sends what Movera keeps now
  // (moveraKeepsNow); with no later change it equals the commission.
  moveraKeepsNow: commission,
);

Future<void> _pump(WidgetTester tester, WaybillRecord record) async {
  InMemoryWaybillRepository.instance
    ..reset()
    ..beginCurrent(record)
    ..completeCurrent();
  final session = DriverSessionController(initialOnline: true);
  addTearDown(session.dispose);
  session.beginTrip(record.tripId);
  tester.view.physicalSize = const Size(390, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: DriverRideCompleted(
        sessionController: session,
        waybillRepository: InMemoryWaybillRepository.instance,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) {
  final widget = tester.widget<Text>(find.byKey(ValueKey<String>(key)));
  return widget.data ?? widget.textSpan!.toPlainText();
}

void main() {
  tearDown(() {
    DriverAppTexts.language = 'en';
    InMemoryWaybillRepository.instance.reset();
  });

  testWidgets('wdone7: Trip total only, nothing else', (tester) async {
    await _pump(tester, _record());
    expect(find.text('Trip total'), findsOneWidget);
    expect(find.text("Movera's fee"), findsNothing);
    expect(find.text('Your share'), findsNothing);
    expect(_text(tester, 'ride-completed-total'), '184,00 kr');
    expect(
      find.byKey(const ValueKey('ride-completed-commission')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('ride-completed-fare')), findsNothing);
    expect(find.textContaining('17,00'), findsNothing);
    expect(find.textContaining('167,00'), findsNothing);
    // The server's numbers stay on the record as they came.
    final last = InMemoryWaybillRepository.instance.last!;
    expect(last.fare, '167,00 kr');
    expect(last.moveraKeepsNow, '17,00 kr');
    for (final gone in ['waiting', 'pickup', 'bonus', 'paid by Movera']) {
      expect(
        find.textContaining(gone, findRichText: true),
        findsNothing,
        reason: gone,
      );
    }
    expect(find.textContaining('9,00'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Swedish texts', (tester) async {
    DriverAppTexts.language = 'sv';
    await _pump(tester, _record());
    expect(find.text('Resans totalpris'), findsOneWidget);
    expect(find.text('Moveras avgift'), findsNothing);
    expect(find.text('Din andel'), findsNothing);
  });

  testWidgets(
    'S5 J5d: no server commission on the record → no commission row, never computed',
    (tester) async {
      await _pump(tester, _record(commission: null));
      expect(_text(tester, 'ride-completed-total'), '184,00 kr');
      expect(find.byKey(const ValueKey('ride-completed-fare')), findsNothing);
      expect(InMemoryWaybillRepository.instance.last!.commission, isNull);
      expect(
        find.byKey(const ValueKey('ride-completed-commission')),
        findsNothing,
      );
      expect(find.text("Movera's fee"), findsNothing);
      expect(find.textContaining('17,00'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'wdone7: an older save without the rider fare shows no amount, never '
    'the driver\'s share in its place',
    (tester) async {
      await _pump(tester, _record(riderFare: null));
      expect(find.byKey(const ValueKey('ride-completed-total')), findsNothing);
      expect(find.byKey(const ValueKey('ride-completed-fare')), findsNothing);
      expect(find.text('Trip total'), findsNothing);
      expect(find.textContaining('167,00'), findsNothing);
      expect(find.text('Completed'), findsOneWidget);
    },
  );
}
