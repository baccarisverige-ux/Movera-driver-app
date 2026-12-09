import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';

import '_credit_harness.dart';

/// Contract v0.18.209 `moveraCredit.dac7`: `netEarnings` includes the
/// movera_credit entries (income credited by Movera) and
/// `DriverIncomeTotals.moveraCredit` (optional) is their sum. The year
/// statement shows the credit as its own line of the income; an older
/// server (no field) shows today's lines.
Map<String, dynamic> _totals({int? credit}) => {
  'rides': 1,
  'grossFares': sek(25000),
  'tips': sek(0),
  'bonuses': sek(0),
  'adjustments': sek(0),
  'moveraCommission': sek(0),
  // 250 kr earned on the full price; the 50 kr credit is in it.
  'netEarnings': sek(25000),
  'cashCollectedByDriver': sek(20000),
  'paidOutByMovera': sek(5000),
  'moveraCredit': ?(credit == null ? null : sek(credit)),
};

void main() {
  test('year_statement_includes_credit: the server total is read and shown '
      'as a line of the income', () {
    final t = IncomeTotals.of(_totals(credit: 5000), 'SEK');
    expect(t.moveraCredit?.formatted, '50,00 kr');
    expect(t.netEarnings.formatted, '250,00 kr');
    final lines = yearStatementTotalLines(t);
    expect(lines, contains('Earnings: 250,00 kr'));
    expect(lines, contains('Credit from Movera (discount): 50,00 kr'));
    // The credit is inside Earnings: the line comes right after it.
    expect(
      lines.indexOf('Credit from Movera (discount): 50,00 kr'),
      lines.indexOf('Earnings: 250,00 kr') + 1,
    );
  });

  test('an older server (no moveraCredit): no credit line', () {
    final t = IncomeTotals.of(_totals(), 'SEK');
    expect(t.moveraCredit, isNull);
    expect(
      yearStatementTotalLines(t).where((l) => l.contains('Credit from Movera')),
      isEmpty,
    );
  });
}
