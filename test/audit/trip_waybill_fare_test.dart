import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';

WaybillRecord _record({
  String fare = '118,39 kr',
  String? waitingFee = '18,39 kr',
  String? driverBonus,
  String? riderFare,
}) {
  return WaybillRecord(
    tripId: 'trip-wait',
    statusLabel: WaybillRecord.completed,
    issuedAt: DateTime(2026, 10, 21, 14, 5),
    fare: fare,
    service: 'Movera',
    riderName: 'Sara',
    pickup: 'Odengatan 1',
    dropoff: 'Solna',
    source: WaybillRecord.localDemoSource,
    driverName: 'Ali',
    vehicle: 'Toyota',
    licensePlate: 'ABC 123',
    passengerCapacity: 4,
    waitingFee: waitingFee,
    driverBonus: driverBonus,
    riderFare: riderFare,
  );
}

Future<void> _openWaybill(WidgetTester tester, WaybillRecord record) async {
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const ValueKey<String>('open'),
            onPressed: () => showMoveraWaybillSheet(context, record),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey<String>('open')));
  await tester.pumpAndSettle();
}

/// The value on the waybill row labelled [label].
String? _row(WidgetTester tester, String label) {
  final rows = find.ancestor(of: find.text(label), matching: find.byType(Row));
  if (rows.evaluate().isEmpty) return null;
  final texts = tester
      .widgetList<Text>(
        find.descendant(of: rows.first, matching: find.byType(Text)),
      )
      .map((text) => text.data)
      .toList();
  return texts.last;
}

void main() {
  group('driver-32: a fare of 1 000 kr or more', () {
    test('the waybill reads every digit group of a grouped fare', () {
      final label = Money(minorUnits: 123450, currency: 'SEK').formatted;
      expect(label, '1 234,50 kr');
      final payment = WaybillPayment.fromFare(label)!;
      expect(payment.fare, '1 234,50 kr');
      expect(payment.serviceFee, '308,63 kr');
      expect(payment.earnings, '925,87 kr');
    });

    test('the net-fare offer card never computes a share itself (owner '
        '2026-11-10): without the server\'s earnings it shows "—"', () {
      const details = OfferCardDetails(netFare: true);
      expect(details.fare('1 234,50 kr', commissionRate: 0.25), '—');
    });

    test('short fares keep their format', () {
      expect(WaybillPayment.fromFare('139,00 kr')!.earnings, '104,25 kr');
      expect(WaybillPayment.fromFare('126.75 kr')!.earnings, '95.06 kr');
      expect(WaybillPayment.fromFare('—'), isNull);
    });
  });

  // Owner 2026-12-23 (decision 319, it replaces the rows of 2026-10-26,
  // 2026-10-27 and N11): the waybill shows ONE amount, "Fare", the total
  // the rider pays. No earnings, fee, waiting or bonus row.
  group('decision 319: one amount, what the rider pays', () {
    void onlyFare(WidgetTester tester, String fare) {
      expect(_row(tester, 'Fare'), fare);
      for (final label in [
        'Movera fee',
        "Movera's fee",
        'Paid by the passenger',
        'Paid by Movera',
        'Rider pays',
        'Your earnings',
        'Base · Movera',
        'Waiting time',
        'Bonus',
      ]) {
        expect(_row(tester, label), isNull, reason: label);
      }
      expect(find.textContaining('Movera bonus'), findsNothing);
      expect(find.textContaining('*'), findsNothing);
    }

    testWidgets('the rider\'s fare, never the driver\'s own money', (
      tester,
    ) async {
      await _openWaybill(
        tester,
        _record(fare: '152,80 kr', waitingFee: null, riderFare: '184,00 kr'),
      );
      onlyFare(tester, '184,00 kr');
      expect(find.textContaining('152,80'), findsNothing);
    });

    testWidgets('a waiting fee and a bonus have no row of their own', (
      tester,
    ) async {
      await _openWaybill(
        tester,
        _record(
          fare: '158,39 kr',
          driverBonus: '40 kr',
          riderFare: '140,00 kr',
        ),
      );
      onlyFare(tester, '140,00 kr');
      expect(find.textContaining('40 kr'), findsNothing);
      expect(find.textContaining('18,39'), findsNothing);
      expect(find.textContaining('158,39'), findsNothing);
    });

    testWidgets('an older save without the rider\'s fare: a dash', (
      tester,
    ) async {
      await _openWaybill(tester, _record());
      onlyFare(tester, '—');
      expect(find.textContaining('118,39'), findsNothing);
    });
  });
}
