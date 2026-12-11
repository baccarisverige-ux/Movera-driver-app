import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_credit_harness.dart';

/// Rules plan/LANE-B-JOB1-STEPS-S2.md, Fable round 3 note: "Cash to collect
/// fixed per fare version; a route change makes a new amount that must
/// reach and show in the driver app before the trip can be completed."
/// Contract v0.18.209 `moveraCredit.fixedAtStart`.
void main() {
  late CreditHarness h;
  setUp(() => h = CreditHarness());
  tearDown(() => h.dispose());

  testWidgets('route_change_new_collect_amount_shown_before_complete: the '
      'old amount is refused (409 price_changed), the new collect amount and '
      'credit are shown, and only the shown amount is completed', (
    tester,
  ) async {
    // The rider changed the destination after the driver's preview: the
    // server has a new fare version (280 kr, credit still 50 kr).
    h.completeAnswers.add(
      () => priceChanged(
        creditPreview(
          id: 'cpv_route',
          total: 28000,
          credit: 5000,
          driverTotal: 28000,
        ),
      ),
    );
    await h.openCashSheet(tester);
    expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
    expect(CreditHarness.inCredit('−50,00 kr'), findsOneWidget);

    await CreditHarness.finish(tester);
    // Not completed: the sheet is back with the new fare version's amount.
    expect(CreditHarness.inCase('230,00 kr'), findsOneWidget);
    expect(CreditHarness.inCase('200,00 kr'), findsNothing);
    // Fare incl. VAT and You earn: both the new fare version's 280 kr.
    expect(CreditHarness.inCredit('280,00 kr'), findsNWidgets(2));
    expect(CreditHarness.inCredit('230,00 kr'), findsOneWidget);
    expect(CreditHarness.inCredit('−50,00 kr'), findsOneWidget);
    expect(h.completeBodies, hasLength(1));

    await CreditHarness.finish(tester);
    expect(h.completeBodies, hasLength(2));
    expect(h.completeBodies[0]['previewId'], 'cpv_1');
    expect(h.completeBodies[0]['cashCollected'], sek(20000));
    // Only the amount the driver saw is sent; never the old 200 kr again.
    expect(h.completeBodies[1]['previewId'], 'cpv_route');
    expect(h.completeBodies[1]['cashCollected'], sek(23000));
    await CreditHarness.close(tester);
  });

  testWidgets('a route change seen after an offline sheet: Payment collected '
      'asks the server first and shows the new amount; nothing is completed '
      'with the stored one', (tester) async {
    h.preview = CreditHarness.offline;
    await h.openCashSheet(tester);
    // Offline: the server's amount fixed at trip start.
    expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
    // Back online; the route had changed (new fare version).
    h.preview = () => jsonAnswer(
      200,
      creditPreview(
        id: 'cpv_route',
        total: 28000,
        credit: 5000,
        driverTotal: 28000,
      ),
    );
    await CreditHarness.finish(tester);
    expect(h.completeBodies, isEmpty);
    expect(CreditHarness.inCase('230,00 kr'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('cash-collect-offline')),
      findsNothing,
    );
    await CreditHarness.finish(tester);
    expect(h.completeBodies, hasLength(1));
    expect(h.completeBodies.single['previewId'], 'cpv_route');
    expect(h.completeBodies.single['cashCollected'], sek(23000));
    await CreditHarness.close(tester);
  });
}
