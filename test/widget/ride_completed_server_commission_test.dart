import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';

/// S5 J5d (contract v0.18.82 `moneyBase.commission`, B2.4 / S07 M5): the
/// Ride completed screen shows Movera's commission AS THE SERVER SENT IT
/// (`TripProjection.commission`, kept on the record) and never works it out
/// on the phone. Before: `paid − get − debt + tip`, which also took Movera's
/// own pay change to the driver out of the commission.
///
/// RIDE COMPLETED wdone7 (owner, approved 11:58 UTC 24 Dec): the screen
/// shows ONLY Trip total (what the rider pays); no 'Your share', no
/// 'Movera's fee'. So the server's commission is still never worked out on
/// the phone, and now never shown here either: it stays on the record
/// (waybill, history) exactly as the server sent it.
Money _sek(int minor) => Money(minorUnits: minor, currency: 'SEK');
Money _tnd(int minor) => Money(minorUnits: minor, currency: 'TND');

WaybillRecord _record({
  required Money riderFare,
  required Money driverTotal,
  required Money? commission,
  Money? moveraKeepsNow,
  List<EarningsLine> lines = const [],
}) => WaybillRecord(
  tripId: 'trip-j5d',
  statusLabel: WaybillRecord.completed,
  issuedAt: DateTime(2026, 11, 13, 14, 5),
  fare: driverTotal.formatted,
  service: 'Economy',
  riderName: 'Sara',
  pickup: 'Odengatan 1, Stockholm',
  dropoff: 'Solna centrum, Solna',
  source: WaybillRecord.localDemoSource,
  driverName: 'Ali',
  vehicle: 'Toyota',
  licensePlate: 'ABC 123',
  passengerCapacity: 4,
  riderFare: riderFare.formatted,
  earningsBreakdown: lines,
  commission: commission?.formatted,
  // v0.18.87 commissionRow: the server also sends what Movera keeps now
  // (moveraKeepsNow); with no later change it equals the commission.
  moveraKeepsNow: (moveraKeepsNow ?? commission)?.formatted,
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

/// wdone7: neither the driver's share nor Movera's fee is on the screen,
/// and the record keeps the server's numbers as they came.
void _noShareNoFee(
  WidgetTester tester, {
  required Money share,
  required Money keepsNow,
}) {
  expect(find.byKey(const ValueKey('ride-completed-commission')), findsNothing);
  expect(find.byKey(const ValueKey('ride-completed-fare')), findsNothing);
  expect(find.text("Movera's fee"), findsNothing);
  expect(find.text('Your share'), findsNothing);
  final digits = keepsNow.formatted.replaceAll(RegExp(r'[^0-9.,]'), '');
  expect(find.textContaining(digits), findsNothing, reason: 'fee shown');
  expect(
    find.textContaining(share.formatted.replaceAll(RegExp(r'[^0-9.,]'), '')),
    findsNothing,
    reason: 'share shown',
  );
  final last = InMemoryWaybillRepository.instance.last!;
  expect(last.fare, share.formatted);
  expect(last.moveraKeepsNow, keepsNow.formatted);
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

  testWidgets(
    'run P6 + Movera pay change: 95 kr trip, the row shows what Movera keeps now (14,73 kr = 95 − 80,27), not the stored commission 24,73 kr',
    (tester) async {
      // Earnings 69,22 + pickup pay 1,05 + Movera's +10,00 kr pay change.
      await _pump(
        tester,
        _record(
          riderFare: _sek(9500),
          driverTotal: _sek(8027),
          commission: _sek(2473),
          // Movera's own +10,00 kr pay change comes out of what it keeps:
          // the server's moveraKeepsNow is 95,00 − 80,27 = 14,73 kr.
          moveraKeepsNow: _sek(1473),
          lines: [
            EarningsLine('trip', _sek(6922)),
            EarningsLine('pickup_pay', _sek(105)),
            EarningsLine('adjustment', _sek(1000)),
          ],
        ),
      );
      expect(_text(tester, 'ride-completed-total'), '95,00 kr');
      _noShareNoFee(tester, share: _sek(8027), keepsNow: _sek(1473));
      expect(find.textContaining('24,73'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a big Movera bonus: the server\'s negative commission shows as +',
    (tester) async {
      await _pump(
        tester,
        _record(
          riderFare: _sek(10000),
          driverTotal: _sek(11000),
          commission: _sek(-1000),
        ),
      );
      expect(_text(tester, 'ride-completed-total'), '100,00 kr');
      _noShareNoFee(tester, share: _sek(11000), keepsNow: _sek(-1000));
    },
  );

  testWidgets('Tunisia (TND, 3 decimals): the server\'s 2.750 DT', (
    tester,
  ) async {
    await _pump(
      tester,
      _record(
        riderFare: _tnd(12500),
        driverTotal: _tnd(10250),
        commission: _tnd(2750),
        lines: [
          EarningsLine('trip', _tnd(9000)),
          EarningsLine('pickup_pay', _tnd(750)),
          EarningsLine('adjustment', _tnd(500)),
        ],
      ),
    );
    expect(_text(tester, 'ride-completed-total'), _tnd(12500).formatted);
    _noShareNoFee(tester, share: _tnd(10250), keepsNow: _tnd(2750));
  });
}
