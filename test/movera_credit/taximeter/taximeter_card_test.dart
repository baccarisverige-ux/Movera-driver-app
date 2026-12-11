import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/ride/active_ride_repository.dart';

import '../_credit_harness.dart';
import '_taximeter_harness.dart';

/// Contract v0.18.209 `moveraCredit.taximeter` (owner 2026-12-11, Sweden):
/// the full fare keyed in the taximeter as a fixed price before the trip,
/// the payment split rider + "faktura/kredit Movera"; never the discount
/// button. Texts verbatim from the contract (en in tests).
void main() {
  late CreditHarness h;
  setUp(() {
    TaximeterMemory.clearForTest();
    h = CreditHarness();
  });
  tearDown(() => h.dispose());

  for (final stage in [
    ActiveRideStage.headingToPickup,
    ActiveRideStage.waitingForRider,
  ]) {
    testWidgets('before the trip (${stage.name}): the three lines, the '
        'never-discount line and "locked when the trip starts" while not '
        'final', (tester) async {
      h.trip = {
        ...h.trip,
        'status': stage == ActiveRideStage.headingToPickup
            ? 'driver_to_pickup'
            : 'arrived',
        'cashToCollect': sek(20000),
        'taximeter': taximeter(
          fixed: 25000,
          collect: 20000,
          movera: 5000,
          isFinal: false,
        ),
      };
      await openTripAt(tester, h, stage);
      expect(find.byKey(const ValueKey('taximeter-card')), findsWidgets);
      expect(
        inCard('taximeter-card', 'Taximeter: 250,00 kr (fixed price)'),
        findsOneWidget,
      );
      expect(
        inCard('taximeter-card', 'Collect from the rider: 200,00 kr'),
        findsOneWidget,
      );
      expect(
        inCard('taximeter-card', 'Invoice/credit Movera: 50,00 kr'),
        findsOneWidget,
      );
      expect(
        inCard('taximeter-card', "Never use the taximeter's discount button."),
        findsOneWidget,
      );
      expect(
        inCard('taximeter-card', 'The amount is locked when the trip starts.'),
        findsOneWidget,
      );
      await CreditHarness.close(tester);
    });
  }

  testWidgets('at Start trip with a final split: no "locked" line', (
    tester,
  ) async {
    h.trip = {
      ...h.trip,
      'status': 'arrived',
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    };
    await openTripAt(tester, h, ActiveRideStage.waitingForRider);
    expect(find.byKey(const ValueKey('taximeter-card')), findsWidgets);
    expect(
      find.byKey(const ValueKey('taximeter-locked-at-start')),
      findsNothing,
    );
    await CreditHarness.close(tester);
  });

  testWidgets('field absent = today\'s screen (no card)', (tester) async {
    h.trip = {...h.trip, 'status': 'arrived'}..remove('taximeter');
    await openTripAt(tester, h, ActiveRideStage.waitingForRider);
    expect(find.byKey(const ValueKey('taximeter-card')), findsNothing);
    expect(find.textContaining('Taximeter'), findsNothing);
    await CreditHarness.close(tester);
  });

  testWidgets('on board without a route change: no card (it was keyed)', (
    tester,
  ) async {
    h.trip = {
      ...h.trip,
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    };
    await openTripAt(tester, h, ActiveRideStage.onTrip);
    expect(find.byKey(const ValueKey('taximeter-card')), findsNothing);
    await CreditHarness.close(tester);
  });

  testWidgets('Fable review: a Movera part of 0 at boarding keeps the card: '
      'the full collect and "No Movera part", never "Movera 0"', (
    tester,
  ) async {
    h.trip = {
      ...h.trip,
      'cashToCollect': sek(25000),
      'taximeter': taximeter(
        fixed: 25000,
        collect: 25000,
        movera: 0,
        isFinal: true,
      ),
    };
    h.preview = () => jsonAnswer(200, {
      ...creditPreview(
        id: 'cpv_0',
        total: 25000,
        credit: 0,
        driverTotal: 25000,
      ),
      'taximeter': taximeter(
        fixed: 25000,
        collect: 25000,
        movera: 0,
        isFinal: true,
      ),
    });
    await h.openCashSheet(tester);
    const card = 'taximeter-card-compact';
    expect(inCard(card, 'Collect from the rider: 250,00 kr'), findsOneWidget);
    expect(inCard(card, 'No Movera part on this trip.'), findsOneWidget);
    expect(find.textContaining('Invoice/credit Movera'), findsNothing);
    await CreditHarness.finish(tester);
    expect(h.completeBodies.single['cashCollected'], sek(25000));
    await CreditHarness.close(tester);
  });

  testWidgets('a route change after an app restart: the re-key line from the '
      'server\'s keyedPrice', (tester) async {
    TaximeterMemory.clearForTest(); // a fresh app: nothing kept
    h.trip = {
      ...h.trip,
      'taximeter': {
        ...taximeter(fixed: 28000, collect: 23000, movera: 5000, isFinal: true),
        'keyedPrice': sek(25000),
      },
    };
    await openTripAt(tester, h, ActiveRideStage.onTrip);
    expect(find.byKey(const ValueKey('taximeter-card')), findsWidgets);
    expect(
      find.text(
        'The price has changed. New fixed price in the taximeter: 280,00 kr.',
      ),
      findsWidgets,
    );
    await CreditHarness.close(tester);
  });

  testWidgets('the driver confirms he keyed the new price: the re-key line '
      'goes away and stays away (wins over the server\'s keyedPrice)', (
    tester,
  ) async {
    TaximeterMemory.clearForTest();
    h.trip = {
      ...h.trip,
      'status': 'arrived',
      'taximeter': {
        ...taximeter(fixed: 28000, collect: 23000, movera: 5000, isFinal: true),
        'keyedPrice': sek(25000),
      },
    };
    await openTripAt(tester, h, ActiveRideStage.waitingForRider);
    expect(find.byKey(const ValueKey('taximeter-rekey')), findsWidgets);
    final done = find.byKey(const ValueKey('taximeter-rekey-done')).first;
    expect(find.text('New price keyed in'), findsWidgets);
    expect(find.byKey(const ValueKey('taximeter-card')), findsWidgets);
    await tester.tap(done);
    await CreditHarness.frames(tester, 4);
    expect(find.byKey(const ValueKey('taximeter-rekey')), findsNothing);
    expect(find.byKey(const ValueKey('taximeter-rekey-done')), findsNothing);
    // The confirmed price is kept for the trip: every later build (also after
    // the sheet moves) keeps the line away until the price changes again.
    final split = TaximeterSplit.tryParse(h.trip['taximeter']);
    expect(TaximeterMemory.rekeyTo('live-trip', split), isNull);
    await CreditHarness.close(tester);
  });
}
