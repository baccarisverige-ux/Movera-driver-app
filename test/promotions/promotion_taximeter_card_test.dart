import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/ride/active_ride_repository.dart';

import '../movera_credit/_credit_harness.dart';
import '../movera_credit/taximeter/_taximeter_harness.dart';

/// Movera promotions + contract v0.18.209 `moveraCredit.taximeter` (owner
/// 2026-12-11, Sweden): a promotion trip (the discount line `paidBy: movera`
/// with `source: { type: promotion }`) shows the taximeter card before the
/// trip (full fare as a fixed price, the expected split, "locked when the
/// trip starts") and the same three lines at the trip end (final), and is
/// completed with the rider's part.
void main() {
  late CreditHarness h;
  setUp(() {
    TaximeterMemory.clearForTest();
    h = CreditHarness();
  });
  tearDown(() => h.dispose());

  final promotionLines = [
    {'code': 'base', 'amount': sek(25000)},
    {
      'code': 'discount',
      'amount': sek(-5000),
      'paidBy': 'movera',
      'source': {'type': 'promotion', 'id': 'prm_x'},
    },
  ];

  testWidgets('a promotion trip: the taximeter card before the trip and the '
      'same lines at the end', (tester) async {
    // Before the trip (arrived, Start trip): the expected split.
    h.trip = {
      ...h.trip,
      'status': 'arrived',
      'fareLines': promotionLines,
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: false,
      ),
    };
    await openTripAt(tester, h, ActiveRideStage.waitingForRider);
    const card = 'taximeter-card';
    expect(inCard(card, 'Taximeter: 250,00 kr (fixed price)'), findsOneWidget);
    expect(inCard(card, 'Collect from the rider: 200,00 kr'), findsOneWidget);
    expect(inCard(card, 'Invoice/credit Movera: 50,00 kr'), findsOneWidget);
    expect(
      inCard(card, "Never use the taximeter's discount button."),
      findsOneWidget,
    );
    expect(
      inCard(card, 'The amount is locked when the trip starts.'),
      findsOneWidget,
    );
    await CreditHarness.close(tester);

    // At the end (on board → Collect cash): the preview's final split.
    h.trip = {
      ...h.trip,
      'status': 'in_trip',
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    };
    h.preview = () => jsonAnswer(200, {
      ...creditPreview(
        id: 'cpv_promo_t',
        total: 25000,
        credit: 5000,
        driverTotal: 25000,
      ),
      'fareLines': promotionLines,
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    });
    await h.openCashSheet(tester);
    const end = 'taximeter-card-compact';
    expect(inCard(end, 'Taximeter: 250,00 kr (fixed price)'), findsOneWidget);
    expect(inCard(end, 'Collect from the rider: 200,00 kr'), findsOneWidget);
    expect(inCard(end, 'Invoice/credit Movera: 50,00 kr'), findsOneWidget);
    expect(find.byKey(const ValueKey('taximeter-rekey')), findsNothing);
    await CreditHarness.finish(tester);
    expect(h.completeBodies.single['previewId'], 'cpv_promo_t');
    expect(h.completeBodies.single['cashCollected'], sek(20000));
    await CreditHarness.close(tester);
  });
}
