import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/live_trip_money.dart';
import 'package:movera/core/money/money.dart';

import '../movera_credit/_credit_harness.dart';

/// Movera promotions (contract 0.18.213, plan step b8: driver = tests only).
/// A promotion's discount reaches the driver app as the same money as batch
/// 1's Movera credit (contract v0.18.209 `moveraCredit`): the discount fare
/// line only carries one more field, `source: { type: "promotion", id }`,
/// and the projection carries `moveraCredit`. These tests prove that the
/// extra field breaks no parsing and that the trip end shows the same
/// "Collect X. Movera credits you Y." lines; and that a trip without it
/// shows today's sheet. No lib/ code is changed.
///
/// The numbers are batch 1's mockup: fare 250 kr, the promotion takes
/// 50 kr off, the rider pays 200 kr in the car, the driver earns 250 kr.
const _promotionCredit = Money(minorUnits: 5000, currency: 'SEK');

/// The fare lines of a trip with a promotion discount Movera pays.
List<Map<String, dynamic>> _promotionFareLines({int discount = 5000}) => [
  {'code': 'base', 'amount': sek(25000)},
  {
    'code': 'discount',
    'amount': sek(-discount),
    'paidBy': 'movera',
    'source': {'type': 'promotion', 'id': 'prm_x'},
  },
];

void main() {
  group('parse: the extra `source` field breaks nothing', () {
    test('TripProjection: the promotion fare line + moveraCredit read as '
        'batch 1\'s credit', () {
      final withPromotion = LiveTripMoney.tryParse({
        'paymentMethod': 'cash',
        'fare': sek(25000),
        'driverEarnings': sek(25000),
        'cashToCollect': sek(25000),
        'fareLines': _promotionFareLines(),
        'moveraCredit': sek(5000),
      });
      expect(withPromotion, isNotNull);
      expect(withPromotion!.moveraCredit, _promotionCredit);
      expect(withPromotion.storedCollectWithCredit?.formatted, '200,00 kr');
      expect(withPromotion.storedCreditAtEnd, _promotionCredit);

      // The same trip as batch 1 sends it (no `source`): the same money.
      final batch1 = LiveTripMoney.tryParse({
        'paymentMethod': 'cash',
        'fare': sek(25000),
        'driverEarnings': sek(25000),
        'cashToCollect': sek(25000),
        'fareLines': [
          {'code': 'base', 'amount': sek(25000)},
          {'code': 'discount', 'amount': sek(-5000), 'paidBy': 'movera'},
        ],
        'moveraCredit': sek(5000),
      })!;
      expect(withPromotion.moveraCredit, batch1.moveraCredit);
      expect(
        withPromotion.storedCollectWithCredit,
        batch1.storedCollectWithCredit,
      );
      expect(withPromotion.driverEarnings, batch1.driverEarnings);
      expect(withPromotion.pickupPay, batch1.pickupPay);
    });

    test('CompletePreview: the promotion fare line + moveraCredit read as '
        'batch 1\'s credit', () {
      final preview = CompletePreview.tryParse({
        ...creditPreview(
          id: 'cpv_p',
          total: 25000,
          credit: 5000,
          driverTotal: 25000,
        ),
        'fareLines': _promotionFareLines(),
      });
      expect(preview, isNotNull);
      expect(preview!.moveraCredit, _promotionCredit);
      expect(preview.cashDue.formatted, '200,00 kr');
      expect(preview.total.formatted, '250,00 kr');
      final batch1 = CompletePreview.tryParse(
        creditPreview(
          id: 'cpv_p',
          total: 25000,
          credit: 5000,
          driverTotal: 25000,
        ),
      )!;
      expect(preview.sameCollectAs(batch1), isTrue);
    });

    test('an odd `source` (unknown type, not a map, null) breaks nothing', () {
      for (final Object? source in [
        {'type': 'something_new', 'id': 'x'},
        'promotion',
        null,
        7,
      ]) {
        final lines = [
          {'code': 'base', 'amount': sek(25000)},
          {
            'code': 'discount',
            'amount': sek(-5000),
            'paidBy': 'movera',
            'source': source,
          },
        ];
        final money = LiveTripMoney.tryParse({
          'paymentMethod': 'cash',
          'fare': sek(25000),
          'driverEarnings': sek(25000),
          'cashToCollect': sek(25000),
          'fareLines': lines,
          'moveraCredit': sek(5000),
        });
        expect(money?.moveraCredit, _promotionCredit, reason: '$source');
        final preview = CompletePreview.tryParse({
          ...creditPreview(
            id: 'c',
            total: 25000,
            credit: 5000,
            driverTotal: 25000,
          ),
          'fareLines': lines,
        });
        expect(preview?.moveraCredit, _promotionCredit, reason: '$source');
      }
    });

    test('no promotion: no moveraCredit, with or without fare lines', () {
      final money = LiveTripMoney.tryParse({
        'paymentMethod': 'cash',
        'fare': sek(25000),
        'driverEarnings': sek(25000),
        'cashToCollect': sek(25000),
        'fareLines': [
          {'code': 'base', 'amount': sek(25000)},
        ],
      })!;
      expect(money.moveraCredit, isNull);
      expect(money.storedCollectWithCredit, isNull);
    });
  });

  group('trip end', () {
    late CreditHarness h;
    setUp(() => h = CreditHarness());
    tearDown(() => h.dispose());

    testWidgets('a promotion discount shows batch 1\'s lines: Collect '
        '200 kr, Movera credits you 50 kr; and completes with 200 kr', (
      tester,
    ) async {
      h.trip = {...h.trip, 'fareLines': _promotionFareLines()};
      h.preview = () => jsonAnswer(200, {
        ...creditPreview(
          id: 'cpv_promo',
          total: 25000,
          credit: 5000,
          driverTotal: 25000,
        ),
        'fareLines': _promotionFareLines(),
      });
      await h.openCashSheet(tester);
      expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
      expect(
        find.text('Collect 200,00 kr. Movera credits you 50,00 kr.'),
        findsOneWidget,
      );
      expect(CreditHarness.inCredit('You earn'), findsOneWidget);
      expect(CreditHarness.inCredit('250,00 kr'), findsOneWidget);
      expect(CreditHarness.inCredit('Collected in car'), findsOneWidget);
      expect(CreditHarness.inCredit('200,00 kr'), findsOneWidget);
      expect(CreditHarness.inCredit('Credit from Movera'), findsOneWidget);
      expect(CreditHarness.inCredit('+50,00 kr'), findsOneWidget);
      expect(
        CreditHarness.inCredit(
          'Movera pays the 50,00 kr credit in your weekly payout.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cash-collect-offline')),
        findsNothing,
      );

      await CreditHarness.finish(tester);
      expect(h.completeBodies, hasLength(1));
      expect(h.completeBodies.single['previewId'], 'cpv_promo');
      expect(h.completeBodies.single['cashCollected'], sek(20000));
      await CreditHarness.close(tester);
    });

    testWidgets('the promotion trip and batch 1\'s trip (no `source`) show '
        'the same texts on the sheet', (tester) async {
      List<String> sheetTexts() => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const ValueKey<String>('cash-collect-case')),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data ?? t.textSpan!.toPlainText())
          .toList();

      // Batch 1: the harness's own trip and preview, untouched.
      await h.openCashSheet(tester);
      final batch1 = sheetTexts();
      expect(batch1, isNotEmpty);
      await CreditHarness.close(tester);
      await h.dispose();

      h = CreditHarness();
      h.trip = {...h.trip, 'fareLines': _promotionFareLines()};
      h.preview = () => jsonAnswer(200, {
        ...creditPreview(
          id: 'cpv_1',
          total: 25000,
          credit: 5000,
          driverTotal: 25000,
        ),
        'fareLines': _promotionFareLines(),
      });
      await h.openCashSheet(tester);
      expect(sheetTexts(), batch1);
      await CreditHarness.close(tester);
    });

    testWidgets('no promotion (no discount line, no moveraCredit): today\'s '
        'sheet, the full 250 kr and no credit lines', (tester) async {
      h.trip = {...h.trip}..remove('moveraCredit');
      h.preview = () => jsonAnswer(
        200,
        creditPreview(
          id: 'cpv_plain',
          total: 25000,
          credit: 0,
          driverTotal: 25000,
        ),
      );
      await h.openCashSheet(tester);
      expect(CreditHarness.inCase('250,00 kr'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('cash-collect-credit')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('cash-collect-offline')),
        findsNothing,
      );
      expect(find.textContaining('Movera credits you'), findsNothing);
      expect(find.textContaining('Credit from Movera'), findsNothing);

      await CreditHarness.finish(tester);
      expect(h.completeBodies, hasLength(1));
      expect(h.completeBodies.single['previewId'], 'cpv_plain');
      expect(h.completeBodies.single['cashCollected'], sek(25000));
      await CreditHarness.close(tester);
    });
  });
}
