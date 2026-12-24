import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/live/live_trip_money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:movera/widgets/radar_offer_card.dart';

/// G32 (owner 2026-11-12 ~16:05, "all details in waybill"): the offer card
/// shows only what the driver gets; the waybill shows everything: what
/// the rider pays, Movera's commission (the server's `commission`), what
/// the driver gets and how the rider pays.
WaybillRecord _record({
  String fare = '152,80 kr',
  String? riderFare = '184,00 kr',
  String? commission,
  bool cash = true,
}) {
  return WaybillRecord(
    tripId: 'trip-g32',
    statusLabel: WaybillRecord.completed,
    issuedAt: DateTime(2026, 11, 12, 16, 5),
    fare: fare,
    service: 'Movera',
    riderName: 'Sara',
    pickup: 'Odengatan 1',
    dropoff: 'Solna',
    source: WaybillRecord.moveraRadarSource,
    driverName: 'Ali',
    vehicle: 'Toyota',
    licensePlate: 'ABC 123',
    passengerCapacity: 4,
    paidByCash: cash,
    riderFare: riderFare,
    commission: commission,
    // v0.18.87 commissionRow: the server also sends what Movera keeps now
    // (moveraKeepsNow); with no later change it equals the commission.
    moveraKeepsNow: commission,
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

/// The value on the waybill row labelled [label]; null without the row.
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

RadarOfferView _offer() => const RadarOfferView(
  id: 'o-g32',
  category: 'Comfort',
  payment: 'Cash',
  rating: '4.9',
  fare: '184,00 kr',
  driverEarnings: '152,80 kr',
  pickupMinutes: 3,
  pickupKm: 1.2,
  tripMinutes: 14,
  tripKm: 8.4,
  pickup: 'Odengatan 1',
  dropoff: 'Solna',
);

void main() {
  // Decision 319 (owner 2026-12-23) replaces G32's rows on the waybill: only
  // "Fare", what the rider pays. The commission stays the server's number on
  // the record (Ride completed shows it).
  group('decision 319: the waybill shows no commission', () {
    void onlyFare(WidgetTester tester, String fare) {
      expect(_row(tester, 'Fare'), fare);
      expect(_row(tester, "Movera's fee"), isNull);
      expect(_row(tester, 'Rider pays'), isNull);
      expect(_row(tester, 'Your earnings'), isNull);
      expect(_row(tester, 'Payment'), isNull);
    }

    testWidgets('known commission and earnings: not on the page', (
      tester,
    ) async {
      await _openWaybill(tester, _record(commission: '28,20 kr'));
      onlyFare(tester, '184,00 kr');
      expect(find.textContaining('28,20'), findsNothing);
      expect(find.textContaining('152,80'), findsNothing);
    });

    testWidgets('no commission known: the same page', (tester) async {
      await _openWaybill(tester, _record());
      onlyFare(tester, '184,00 kr');
    });

    testWidgets('nothing known: a dash, never the earnings', (tester) async {
      await _openWaybill(tester, _record(riderFare: null));
      onlyFare(tester, '—');
      expect(find.textContaining('152,80'), findsNothing);
    });

    test('a bonus larger than the commission: a minus amount', () {
      // The server's commission is negative when the driver's bonus is
      // larger than Movera's share; the record holds it as the server sent
      // it, with a minus sign (U+2212), never as a positive number.
      final money = LiveTripMoney.tryParse({
        'fare': {'amountMinor': 10000, 'currency': 'SEK'},
        'driverEarnings': {'amountMinor': 8000, 'currency': 'SEK'},
        'driverBonus': {'amountMinor': 2500, 'currency': 'SEK'},
        'commission': {'amountMinor': -500, 'currency': 'SEK'},
      })!;
      final record = _record(
        fare: '105,00 kr',
        riderFare: '100,00 kr',
        commission: money.commission?.formatted,
      );
      expect(record.commissionText, '\u22125,00 kr');
    });

    test('the live projection carries the commission to the waybill', () {
      final money = LiveTripMoney.tryParse({
        'fare': {'amountMinor': 18400, 'currency': 'SEK'},
        'driverEarnings': {'amountMinor': 15280, 'currency': 'SEK'},
        'commission': {'amountMinor': 2820, 'currency': 'SEK'},
      })!;
      expect(money.commission?.minorUnits, 2820);
    });
  });

  test('Swedish: the waybill says it as the ride-completed screen', () {
    final sv = lookupAppLocalizations(const Locale('sv'));
    expect(sv.waybillMoveraCommission, 'Moveras avgift');
    expect(sv.waybillMoveraCommission, sv.rcMoveraCommission);
  });

  group('G32: the offer card shows only what the driver gets', () {
    testWidgets('Radar card: no rider fare', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RadarOfferCard(
              offer: _offer(),
              details: const OfferCardDetails(),
              onMatch: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      bool shows(String text) => find
          .byWidgetPredicate(
            (w) =>
                (w is RichText && w.text.toPlainText().contains(text)) ||
                (w is Text && (w.data ?? '').contains(text)),
          )
          .evaluate()
          .isNotEmpty;
      expect(shows('152'), isTrue);
      expect(shows('184'), isFalse);
      expect(shows('Rider pays'), isFalse);
      expect(shows('collect'), isFalse);
    });

    testWidgets('Exclusive sheet: no rider fare', (tester) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExclusiveRequestSheet(
                offer: _offer(),
                clock: ExclusiveClock.still(12),
                details: const OfferCardDetails(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      bool shows(String text) => find
          .byWidgetPredicate(
            (w) =>
                (w is RichText && w.text.toPlainText().contains(text)) ||
                (w is Text && (w.data ?? '').contains(text)),
          )
          .evaluate()
          .isNotEmpty;
      expect(shows('152'), isTrue);
      expect(shows('184'), isFalse);
      expect(shows('collect'), isFalse);
    });
  });
}
