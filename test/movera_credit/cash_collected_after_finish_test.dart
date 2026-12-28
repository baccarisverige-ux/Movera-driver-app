import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';

import '_credit_harness.dart';

/// "Cash collected" after the ride (double check of build 101, no 2,
/// 2026-12-25): it showed the whole fare. The right number is the cash the
/// driver took: the fare less the rider's wallet part and Movera's credit,
/// as the collect page says. Not known = no row.
const _row = ValueKey<String>('ride-completed-cash-collected');

Finder _inRow(String text) =>
    find.descendant(of: find.byKey(_row), matching: find.text(text));

void main() {
  tearDown(InMemoryWaybillRepository.instance.reset);

  for (final (name, credit, wallet, cash, shown) in [
    ('Movera credit 50', 5000, 0, 20000, '200,00 kr'),
    ('the rider\'s wallet 50', 0, 5000, 20000, '200,00 kr'),
    ('neither', 0, 0, 25000, '250,00 kr'),
  ]) {
    testWidgets('fare 250, $name: the collect page and Ride completed say '
        'the same', (tester) async {
      final h = CreditHarness();
      h.trip = {
        ...h.trip,
        'cashToCollect': sek(cash),
        'moveraCredit': sek(credit),
        if (wallet > 0) 'walletApplied': sek(wallet),
      };
      h.preview = () => jsonAnswer(
        200,
        creditPreview(
          id: 'cpv_1',
          total: 25000,
          credit: credit,
          wallet: wallet,
          driverTotal: 25000,
        ),
      );
      await h.openCashSheet(tester);
      expect(CreditHarness.inCase(shown), findsOneWidget);
      await CreditHarness.finish(tester);
      expect(find.byType(DriverRideCompleted), findsOneWidget);
      expect(_inRow(shown), findsOneWidget);
      if (cash != 25000) expect(_inRow('250,00 kr'), findsNothing);
      await CreditHarness.close(tester);
      await h.dispose();
    });
  }

  Future<void> page(
    WidgetTester tester, {
    String? cashCollected,
    int? detailsCash,
  }) async {
    final record = WaybillRecord(
      tripId: 'trp_1',
      statusLabel: WaybillRecord.completed,
      issuedAt: DateTime(2026, 12, 24, 8, 34),
      fare: '195,20 kr',
      service: 'Comfort',
      riderName: 'Passenger',
      pickup: 'A',
      dropoff: 'B',
      source: WaybillRecord.assignedByMoveraSource,
      driverName: 'Test',
      vehicle: 'Car',
      licensePlate: 'ABC 123',
      passengerCapacity: 4,
      riderFare: '250,00 kr',
      paidByCash: true,
      paymentMethod: 'cash',
    );
    InMemoryWaybillRepository.instance
      ..reset()
      ..beginCurrent(record)
      ..completeCurrent();
    await tester.pumpWidget(
      MaterialApp(
        home: DriverRideCompleted(
          tripId: 'trp_1',
          paidByCash: true,
          paymentMethod: 'cash',
          cashCollected: cashCollected,
          loadDetails: (_) async => detailsCash == null
              ? const TripDetailsUseLegacy()
              : TripDetailsLoaded(
                  DriverTripDetails.tryParse({
                    'tripId': 'trp_1',
                    'status': 'completed',
                    'createdAt': '2026-12-24T07:10:00Z',
                    'pickedUp': true,
                    'summary': {
                      'earnings': sek(19520),
                      'cashCollected': sek(detailsCash),
                    },
                    'pickup': {'address': 'A'},
                    'dropoff': {'address': 'B'},
                    'paymentMethod': 'cash',
                  })!,
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('not known: no row, never the fare', (tester) async {
    await page(tester);
    expect(find.byKey(_row), findsNothing);
    await page(tester, cashCollected: '—');
    expect(find.byKey(_row), findsNothing);
  });

  testWidgets('not known on the phone: the server\'s trip details', (
    tester,
  ) async {
    await page(tester, detailsCash: 20000);
    expect(_inRow('200,00 kr'), findsOneWidget);
  });

  test('history: cash the phone does not know is not his share', () {
    TripHistoryRecord record(String? cash) => TripHistoryRecord(
      tripId: 't',
      riderName: 'R',
      whenLabel: '',
      pickup: 'A',
      dropoff: 'B',
      fare: '195,20 kr',
      category: 'Comfort',
      paymentMethod: 'cash',
      status: TripStatus.completed,
      cashCollected: cash,
      owedToMovera: '4,80 kr',
    );
    expect(record(null).cashBalance, isNull);
    expect(record('200,00 kr').cashBalance!.cashCollected.minorUnits, 20000);
  });
}
