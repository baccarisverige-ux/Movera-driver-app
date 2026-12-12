import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_credit_harness.dart';

/// Rules plan/LANE-B-JOB1-STEPS-S2.md, Fable round 3 fix 5: "Cash-to-collect
/// fixed at trip start (stored on trip); shown at trip end even offline.
/// RED: driver app offline at end -> shows stored amount."
void main() {
  late CreditHarness h;
  setUp(() => h = CreditHarness());
  tearDown(() => h.dispose());

  testWidgets('offline at the end: the sheet shows the stored collect amount '
      'and credit, marked offline, and completes nothing while offline', (
    tester,
  ) async {
    h.preview = CreditHarness.offline;
    await h.openCashSheet(tester);
    expect(
      find.byKey(const ValueKey<String>('cash-collect-sheet')),
      findsOneWidget,
    );
    expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
    expect(CreditHarness.inCredit('−50,00 kr'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('cash-collect-offline')),
      findsOneWidget,
    );
    // Still offline: Payment collected cannot complete (the server must
    // confirm the fare version first); the sheet stays.
    await CreditHarness.finish(tester);
    expect(h.completeBodies, isEmpty);
    expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
    await CreditHarness.close(tester);
  });

  testWidgets('back online with the same fare version: one tap completes with '
      'the server preview of the shown amount', (tester) async {
    h.preview = CreditHarness.offline;
    await h.openCashSheet(tester);
    h.preview = () => jsonAnswer(
      200,
      creditPreview(
        id: 'cpv_2',
        total: 25000,
        credit: 5000,
        driverTotal: 25000,
      ),
    );
    await CreditHarness.finish(tester);
    expect(h.completeBodies, hasLength(1));
    expect(h.completeBodies.single['previewId'], 'cpv_2');
    expect(h.completeBodies.single['cashCollected'], sek(20000));
    await CreditHarness.close(tester);
  });

  testWidgets('a trip without a Movera credit keeps today\'s rule offline: '
      'no stored amount is shown (owner live bug A)', (tester) async {
    h.trip = {...h.trip}..remove('moveraCredit');
    h.preview = CreditHarness.offline;
    await h.openCashSheet(tester);
    expect(
      find.byKey(const ValueKey<String>('cash-collect-sheet')),
      findsNothing,
    );
    expect(h.completeBodies, isEmpty);
    await CreditHarness.close(tester);
  });
}
