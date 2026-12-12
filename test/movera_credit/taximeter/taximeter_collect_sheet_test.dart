import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/money/money.dart';

import '../_credit_harness.dart';
import '_taximeter_harness.dart';

/// Contract v0.18.209 `moveraCredit.taximeter.completePreview` and
/// `.routeChange`: the same three lines at the top of the collect sheet
/// (the preview's final split); a route change shows the re-key line
/// before completion; offline the stored final values.
void main() {
  late CreditHarness h;
  setUp(() {
    TaximeterMemory.clearForTest();
    h = CreditHarness();
  });
  tearDown(() => h.dispose());

  Map<String, dynamic> previewWith(int fixed, int collect, int movera) => {
    ...creditPreview(
      id: 'cpv_t',
      total: fixed,
      credit: movera,
      driverTotal: fixed,
    ),
    'taximeter': taximeter(
      fixed: fixed,
      collect: collect,
      movera: movera,
      isFinal: true,
    ),
  };

  testWidgets('the collect sheet starts with the three lines', (tester) async {
    h.preview = () => jsonAnswer(200, previewWith(25000, 20000, 5000));
    await h.openCashSheet(tester);
    const card = 'taximeter-card-compact';
    expect(find.byKey(const ValueKey(card)), findsOneWidget);
    expect(inCard(card, 'Taximeter: 250,00 kr (fixed price)'), findsOneWidget);
    expect(inCard(card, 'Collect from the rider: 200,00 kr'), findsOneWidget);
    expect(inCard(card, 'Invoice/credit Movera: 50,00 kr'), findsOneWidget);
    expect(find.byKey(const ValueKey('taximeter-rekey')), findsNothing);
    // Completed with the server's cash, as before.
    await CreditHarness.finish(tester);
    expect(h.completeBodies.single['cashCollected'], sek(20000));
    await CreditHarness.close(tester);
  });

  testWidgets('a route change: the re-key line with the new fixed price '
      'before completion', (tester) async {
    // Keyed at boarding: 250 kr.
    TaximeterMemory.observe(
      'live-trip',
      TaximeterSplit.tryParse(
        taximeter(fixed: 25000, collect: 20000, movera: 5000, isFinal: true),
      ),
    );
    h.preview = () => jsonAnswer(200, previewWith(28000, 23000, 5000));
    await h.openCashSheet(tester);
    expect(
      find.text(
        'The price has changed. New fixed price in the taximeter: '
        '280,00 kr.',
      ),
      findsOneWidget,
    );
    expect(
      inCard('taximeter-card-compact', 'Taximeter: 280,00 kr (fixed price)'),
      findsOneWidget,
    );
    await CreditHarness.close(tester);
  });

  testWidgets('no taximeter in the preview = today\'s sheet', (tester) async {
    await h.openCashSheet(tester);
    expect(find.byKey(const ValueKey('taximeter-card-compact')), findsNothing);
    expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
    await CreditHarness.close(tester);
  });

  testWidgets('offline: the stored final values', (tester) async {
    h.trip = {
      ...h.trip,
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    };
    h.preview = CreditHarness.offline;
    await h.openCashSheet(tester);
    expect(find.byKey(const ValueKey('cash-collect-offline')), findsOneWidget);
    expect(
      inCard('taximeter-card-compact', 'Taximeter: 250,00 kr (fixed price)'),
      findsOneWidget,
    );
    expect(
      TaximeterMemory.lastFinal('live-trip')?.collectFromRider,
      const Money(minorUnits: 20000, currency: 'SEK'),
    );
    await CreditHarness.close(tester);
  });

  testWidgets('second review S1: an earlier unpaid fee is its own line, the '
      'taximeter keeps this ride\'s fare', (tester) async {
    h.preview = () => jsonAnswer(200, {
      ...creditPreview(
        id: 'cpv_fee',
        total: 27000,
        credit: 5000,
        driverTotal: 25000,
      ),
      'cashDueRide': sek(20000),
      'cashDueOutstandingFee': sek(2000),
      'taximeter': {
        ...taximeter(fixed: 25000, collect: 20000, movera: 5000, isFinal: true),
        'earlierFee': sek(2000),
      },
    });
    await h.openCashSheet(tester);
    const card = 'taximeter-card-compact';
    expect(inCard(card, 'Taximeter: 250,00 kr (fixed price)'), findsOneWidget);
    expect(inCard(card, 'Collect from the rider: 200,00 kr'), findsOneWidget);
    expect(
      inCard(card, 'Earlier unpaid fee (outside the taximeter): 20,00 kr'),
      findsOneWidget,
    );
    await CreditHarness.close(tester);
  });
}
