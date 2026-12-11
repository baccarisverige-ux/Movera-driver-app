import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';

import '_credit_harness.dart';

/// Contract v0.18.209 is additive: an older server (or a trip without a
/// Movera-paid discount, or the switch OFF) sends no `moveraCredit`, and
/// the collect sheet is today's sheet: the amount only (owner 2026-11-21
/// 14:55), no credit lines, no offline mark.
void main() {
  testWidgets('no_credit_field_old_sheet: no moveraCredit → today\'s sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const ValueKey('open'),
                onPressed: () => showCashCollectSheet(
                  context,
                  fare: '250,00 kr',
                  cash: '250,00 kr',
                  riderName: 'Houssem B',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(CreditHarness.inCase('250,00 kr'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('cash-collect-credit')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('cash-collect-offline')),
      findsNothing,
    );
    expect(find.textContaining('Movera pays'), findsNothing);
    expect(find.textContaining('Movera promotion'), findsNothing);
    expect(find.text('Take the cash before you finish.'), findsNothing);
    expect(find.textContaining('Houssem'), findsOneWidget);
  });
}
