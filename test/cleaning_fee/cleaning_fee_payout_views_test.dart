import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/core/live/payout_breakdown.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contract v0.18.263 `cleaningClaims.payoutViews` (release session 21:50):
/// the server sends `PayoutBreakdown.cleaningFee` and
/// `DriverIncomeTotals.cleaningFees` (only when not 0) and takes the fee
/// out of `rides` / `ridesAndTips`. Without its own line the week's lines
/// no longer add up and the year statement does not say it.
Map<String, dynamic> sek(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

Map<String, dynamic> breakdown({int? cleaning}) => {
  'rides': sek(40000),
  'tips': sek(5000),
  'ridesAndTips': sek(45000),
  'cleaningFee': ?(cleaning == null ? null : sek(cleaning)),
  'cashReceived': sek(0),
  'moveraGets': sek(8000),
};

DriverPayout payout(PayoutBreakdown? b) => DriverPayout(
  amount: const Money(minorUnits: 75000, currency: 'SEK'),
  paid: false,
  periodStart: DateTime(2026, 12, 14),
  periodEnd: DateTime(2026, 12, 21),
  tripCount: 6,
  breakdown: b,
);

Map<String, dynamic> totals({int? cleaning}) => {
  'rides': 6,
  'grossFares': sek(50000),
  'tips': sek(5000),
  'bonuses': sek(0),
  'adjustments': sek(0),
  'moveraCommission': sek(8000),
  'netEarnings': sek(77000),
  'cashCollectedByDriver': sek(0),
  'paidOutByMovera': sek(0),
  'cleaningFees': ?(cleaning == null ? null : sek(cleaning)),
};

void main() {
  tearDown(DriverLanguage.resetForTest);

  test('the payout breakdown reads cleaningFee; absent = none', () {
    expect(
      PayoutBreakdown.tryParse(breakdown(cleaning: 30000))!.cleaningFee,
      const Money(minorUnits: 30000, currency: 'SEK'),
    );
    expect(PayoutBreakdown.tryParse(breakdown())!.cleaningFee, isNull);
  });

  for (final (name, widget) in [
    (
      'the week card',
      (DriverPayout p) => PayoutWeekCard(payout: p, onTap: () {}),
    ),
    (
      'the week detail',
      (DriverPayout p) => PayoutWeekScreen(weeks: [p], index: 0),
    ),
  ]) {
    testWidgets('$name: the cleaning fee has its own line', (tester) async {
      final b = PayoutBreakdown.tryParse(breakdown(cleaning: 30000));
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: widget(payout(b)))),
      );
      await tester.pump();
      final line = find.byKey(const ValueKey('wallet-week-cleaning'));
      expect(line, findsOneWidget);
      expect(
        find.descendant(of: line, matching: find.text('Cleaning fee')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: line, matching: find.text('300,00 kr')),
        findsOneWidget,
      );
    });

    testWidgets('$name: no cleaning fee, no line', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: widget(payout(PayoutBreakdown.tryParse(breakdown()))),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('wallet-week-cleaning')), findsNothing);
    });
  }

  test(
    'the year statement: cleaningFees right under Earnings (it holds it)',
    () {
      final t = IncomeTotals.of(totals(cleaning: 30000), 'SEK');
      expect(t.cleaningFees?.formatted, '300,00 kr');
      final lines = yearStatementTotalLines(t);
      expect(
        lines.indexOf('Cleaning fee: 300,00 kr'),
        lines.indexOf('Earnings: 770,00 kr') + 1,
      );
      expect(
        yearStatementTotalLines(
          IncomeTotals.of(totals(), 'SEK'),
        ).where((l) => l.startsWith('Cleaning fee')),
        isEmpty,
      );
    },
  );

  test('a credit line that only holds a cleaning fee is named so', () {
    final line = IncomeTripLine(
      localTime: '2026-12-15T10:00',
      lineKind: 'credit',
      tripId: 'T1',
      paymentMethod: null,
      totals: IncomeTotals.of({
        ...totals(cleaning: 30000),
        'rides': 0,
        'grossFares': sek(0),
        'tips': sek(0),
        'moveraCommission': sek(0),
        'netEarnings': sek(30000),
      }, 'SEK'),
    );
    expect(tripLineLabel(line), 'Cleaning fee');
  });

  test('Swedish: Städavgift', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await DriverLanguage.choose('sv');
    final t = IncomeTotals.of(totals(cleaning: 30000), 'SEK');
    expect(yearStatementTotalLines(t), contains('Städavgift: 300,00 kr'));
  });
}
