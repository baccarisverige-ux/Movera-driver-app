import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/live_trip_money.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';

Map<String, Object> _m(int minor, [String currency = 'SEK']) => {
  'amountMinor': minor,
  'currency': currency,
};

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(home: screen),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

WaybillRecord _record({
  List<EarningsLine> lines = const [],
  TripTipInfo? tip,
  Money? debt,
  String? endedBy,
  String riderFare = '318,00 kr',
  String fare = '60,05 kr',
  String? commission,
}) => WaybillRecord(
  tripId: 'trp_g8',
  statusLabel: WaybillRecord.completed,
  issuedAt: DateTime(2026, 11, 1, 12),
  fare: fare,
  service: 'Movera',
  riderName: 'Anna',
  pickup: 'A, Stockholm',
  dropoff: 'B, Stockholm',
  source: WaybillRecord.exclusiveOfferSource,
  driverName: 'D',
  vehicle: 'V',
  licensePlate: 'P',
  passengerCapacity: 4,
  riderFare: riderFare,
  earningsBreakdown: lines,
  tip: tip,
  debtCollected: debt,
  endedEarlyBy: endedBy,
  // S5 J5d (v0.18.82 moneyBase.commission): the server's number, as the
  // live finish keeps it (accept_ride_trip.dart); the phone never works it out.
  commission: commission,
  // v0.18.87 commissionRow: the server also sends what Movera keeps now
  // (moveraKeepsNow); with no later change it equals the commission.
  moveraKeepsNow: commission,
);

void main() {
  group('G8 money (contract 0.18.10)', () {
    test('driverTotal is the one money number, with its lines', () {
      final money = LiveTripMoney.tryParse({
        'fare': _m(31800),
        'driverEarnings': _m(5645),
        'pickupPay': _m(360),
        'driverTotal': _m(6005),
        'earningsBreakdown': [
          {'code': 'trip', 'amount': _m(5645)},
          {'code': 'pickup_pay', 'amount': _m(360)},
        ],
        'debtCollected': _m(24000),
        'tip': {'amount': _m(2000), 'method': 'cash'},
      })!;
      expect(money.driverPay, Money(minorUnits: 6005, currency: 'SEK'));
      expect(money.earningsBreakdown.map((l) => l.code), [
        'trip',
        'pickup_pay',
      ]);
      expect(money.debtCollected, Money(minorUnits: 24000, currency: 'SEK'));
      expect(money.tip!.cash, isTrue);
    });

    test('an older server without driverTotal: no sum on the phone', () {
      // Price audit 2026-11-14 gap 11: never earnings + pickup pay + bonus
      // worked out here; the screens show "—".
      final money = LiveTripMoney.tryParse({
        'fare': _m(10000),
        'driverEarnings': _m(8000),
        'pickupPay': _m(300),
      })!;
      expect(money.driverPay, isNull);
      expect(money.finish, isNull);
    });

    test('the rider ended early: finish with the cash to collect', () {
      final money = LiveTripMoney.tryParse({
        'status': 'cancelled_by_rider',
        'fare': _m(5400),
        'driverEarnings': _m(4300),
        'finish': {
          'endedEarly': true,
          'endedBy': 'rider',
          'total': _m(5400),
          'cashToCollect': _m(5400),
          'driverTotal': _m(4300),
          'ratingAllowed': true,
        },
      })!;
      expect(money.finish!.riderEndedEarly, isTrue);
      expect(money.finish!.ratingAllowed, isTrue);
      expect(money.cash, Money(minorUnits: 5400, currency: 'SEK'));
      expect(money.driverPay, Money(minorUnits: 4300, currency: 'SEK'));
    });

    test('France: euros', () {
      final money = LiveTripMoney.tryParse({
        'fare': _m(1300, 'EUR'),
        'driverEarnings': _m(1000, 'EUR'),
        'driverTotal': _m(1200, 'EUR'),
        'tip': {'amount': _m(200, 'EUR'), 'method': 'cash'},
      })!;
      expect(money.driverPay?.currency, 'EUR');
      expect(money.tip!.amount.currency, 'EUR');
    });

    test('CompletePreview reads driverTotal and repriced', () {
      final preview = CompletePreview.tryParse({
        'total': _m(9300),
        'cashDue': _m(9300),
        'earlyEnd': true,
        'driverEarnings': _m(7000),
        'driverTotal': _m(7360),
        'earningsBreakdown': [
          {'code': 'trip', 'amount': _m(7000)},
          {'code': 'pickup_pay', 'amount': _m(360)},
        ],
        'repriced': false,
      })!;
      expect(preview.yourShare, Money(minorUnits: 7360, currency: 'SEK'));
      expect(preview.repriced, isFalse);
      expect(preview.earningsBreakdown, hasLength(2));
    });
  });

  group('G8 screens', () {
    testWidgets('cash sheet: "Finish ride", never the brand name; your share', (
      tester,
    ) async {
      await _pump(
        tester,
        const Scaffold(
          body: CashCollectSheet(
            fare: '73,60 kr',
            cash: '93,00 kr',
            riderName: 'Anna',
            category: 'Movera',
            earlyEndNote: 'The booked price applies.',
            showEarnings: true,
          ),
        ),
      );
      expect(find.text('Finish Movera'), findsNothing);
      expect(find.text('Finish ride'), findsOneWidget);
      expect(find.text('Your share'), findsOneWidget);
      expect(find.text('The booked price applies.'), findsOneWidget);
      expect(find.byKey(const ValueKey('cash-not-yet')), findsOneWidget);
    });

    testWidgets('cash sheet after the rider ended: amount, no Not yet', (
      tester,
    ) async {
      await _pump(
        tester,
        const Scaffold(
          body: CashCollectSheet(
            fare: '43,00 kr',
            cash: '54,00 kr',
            riderName: 'Anna',
            riderEnded: true,
          ),
        ),
      );
      expect(
        find.text('The rider ended the trip. Collect 54,00 kr.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('cash-not-yet')), findsNothing);
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('finished: old debt is its own line, not commission', (
      tester,
    ) async {
      final waybills = InMemoryWaybillRepository.instance..reset();
      waybills.beginCurrent(
        _record(
          debt: Money(minorUnits: 24000, currency: 'SEK'),
          lines: [
            EarningsLine('trip', Money(minorUnits: 5645, currency: 'SEK')),
            EarningsLine('pickup_pay', Money(minorUnits: 360, currency: 'SEK')),
          ],
          endedBy: 'rider',
          commission: Money(minorUnits: 1795, currency: 'SEK').formatted,
        ),
      );
      waybills.completeCurrent();
      await _pump(tester, DriverRideCompleted(waybillRepository: waybills));
      // RIDE COMPLETED wdone7 (owner, approved 11:58 UTC 24 Dec): only Trip
      // total; no fee row and no 'Your share' here. The earlier fee keeps
      // its own line and note. The server's commission (not the debt)
      // stays on the record.
      expect(
        find.byKey(const ValueKey('ride-completed-commission')),
        findsNothing,
      );
      expect(
        waybills.last!.commission,
        Money(minorUnits: 1795, currency: 'SEK').formatted,
      );
      expect(find.byKey(const ValueKey('ride-completed-debt')), findsOneWidget);
      // Fix job 0 (owner A2-2, contract 0.18.29): the line is explained in words.
      expect(
        find.byKey(const ValueKey('ride-completed-debt-note')),
        findsOneWidget,
      );
      expect(
        find.text(
          'The rider had an unpaid fee from an earlier trip. It is in the price and goes to Movera.',
        ),
        findsOneWidget,
      );
      expect(find.text('Your share'), findsNothing);
      expect(
        find.byKey(const ValueKey('ride-completed-line-pickup_pay')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('ride-completed-early')),
        findsOneWidget,
      );
      waybills.reset();
    });

    testWidgets('finished: the tip is the driver\'s, outside commission', (
      tester,
    ) async {
      final waybills = InMemoryWaybillRepository.instance..reset();
      waybills.beginCurrent(
        _record(
          riderFare: '100,00 kr',
          fare: '100,00 kr',
          tip: TripTipInfo(
            amount: Money(minorUnits: 2000, currency: 'SEK'),
            method: 'cash',
          ),
          commission: Money(minorUnits: 2000, currency: 'SEK').formatted,
        ),
      );
      waybills.completeCurrent();
      await _pump(tester, DriverRideCompleted(waybillRepository: waybills));
      // wdone7: no fee row and no tip amount row here; today's tip note
      // stays. The tip stays the driver's on the record, outside the fee.
      expect(
        find.byKey(const ValueKey('ride-completed-commission')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('ride-completed-tip')), findsNothing);
      expect(
        waybills.last!.commission,
        Money(minorUnits: 2000, currency: 'SEK').formatted,
      );
      expect(waybills.last!.tip!.amount.minorUnits, 2000);
      expect(
        find.text('The rider gives you a 20,00 kr tip in cash.'),
        findsOneWidget,
      );
      waybills.reset();
    });
  });

  testWidgets('history: a tip given after the trip comes from the receipt', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final asked = <String>[];
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: DriverRideHistoryDetail(
            record: const TripHistoryRecord(
              tripId: 'trp_tip',
              riderName: 'Anna',
              whenLabel: '01/11/2026, 12:00',
              pickup: 'A',
              dropoff: 'B',
              fare: '80,00 kr',
              category: 'Comfort',
              paymentMethod: 'Cash',
            ),
            loadRideChecks: (_) async => const [],
            loadPath: (_) async => null,
            loadTip: (record) async {
              asked.add(record.tripId);
              return '20,00 kr';
            },
          ),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(asked, ['trp_tip']);
    expect(find.text('20,00 kr'), findsOneWidget);
  });
}
