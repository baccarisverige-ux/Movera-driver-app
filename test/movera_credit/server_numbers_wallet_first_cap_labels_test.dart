import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';

import '_credit_harness.dart';

/// Contract v0.18.209 `moveraCredit` owner decisions of 2026-12-11:
/// D4 `order` (wallet first), D6 `weeklyCap.apply` (over the cap the server
/// lowers moveraCredit and raises cashDue; the rider pays the difference,
/// never the driver) and `labels` (the driver's VAT base and the commission
/// are on the FULL fare; Movera's part is a "Movera promotion", never a
/// bonus). The app only SHOWS the server's numbers.
Money _sek(int minor) => Money(minorUnits: minor, currency: 'SEK');

Future<void> _openSheet(
  WidgetTester tester, {
  required String fare,
  required String cash,
  Money? credit,
  Money? fullFare,
  Money? wallet,
  String? tripId = 'trp_1',
}) async {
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
                fare: fare,
                cash: cash,
                riderName: 'Passenger',
                moveraCredit: credit,
                fullFare: fullFare,
                walletApplied: wallet,
                tripId: tripId,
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
}

List<String> _texts(WidgetTester tester, String key) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(ValueKey<String>(key)),
        matching: find.byType(Text),
      ),
    )
    .map((t) => t.data ?? t.textSpan!.toPlainText())
    .toList();

String _rows(WidgetTester tester) =>
    _texts(tester, 'cash-collect-credit').join(' | ');

Map<String, dynamic> _arb(String lang) =>
    jsonDecode(
          File('lib/l10n/parts/movera_credit.$lang.arb').readAsStringSync(),
        )
        as Map<String, dynamic>;

void main() {
  group(
    'D4 wallet first (contract fixture movera_credit.json walletFirst)',
    () {
      test('the fixture case: total 100.00, wallet 90.00, credit 10.00 after '
          'wallet first, collect 0', () {
        final fixture =
            jsonDecode(
                  File(
                    'contracts/fixtures/movera_credit.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        final c = (fixture['walletFirst'] as List)
            .cast<Map<String, dynamic>>()
            .firstWhere((c) => c['name'] == 'discount_plus_wallet_over_fare');
        expect(c['total'], 10000);
        expect(c['wallet'], 9000);
        expect(c['expect'], {
          'walletPart': 9000,
          'moveraCredit': 1000,
          'cashDue': 0,
        });
        // The server's answer for that case, read as sent.
        final p = CompletePreview.tryParse(
          creditPreview(
            id: 'c',
            total: 10000,
            credit: 1000,
            wallet: 9000,
            driverTotal: 8000,
          ),
        )!;
        expect(p.cashDue, _sek(0));
        expect(p.moveraCredit, _sek(1000));
        expect(
          moveraCreditAddsUp(
            total: p.total,
            credit: p.moveraCredit!,
            wallet: _sek(9000),
            cash: p.cashDue,
          ),
          isTrue,
        );
      });

      testWidgets('the sheet shows it: Collect 0; Fare 100 · Movera promotion '
          '−10 · wallet −90 · Paid to driver 0', (tester) async {
        await _openSheet(
          tester,
          fare: '80,00 kr',
          cash: '0,00 kr',
          credit: _sek(1000),
          fullFare: _sek(10000),
          wallet: _sek(9000),
        );
        expect(CreditHarness.inCase('0,00 kr'), findsOneWidget);
        expect(
          find.text(
            'Collect 0,00 kr. Movera pays 10,00 kr of the fare for the rider.',
          ),
          findsOneWidget,
        );
        expect(
          _rows(tester),
          startsWith(
            'Fare incl. VAT | 100,00 kr | Movera promotion | −10,00 kr | '
            'Paid from the rider\'s wallet | −90,00 kr | '
            'Paid to driver | 0,00 kr | You earn | 80,00 kr | ',
          ),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('the whole trip end: the server\'s cashDue 0 is what is '
          'completed', (tester) async {
        final h = CreditHarness();
        addTearDown(h.dispose);
        h.trip = {
          ...h.trip,
          'fare': sek(10000),
          'driverEarnings': sek(8000),
          'walletApplied': sek(9000),
          'cashToCollect': sek(0),
          'moveraCredit': sek(1000),
        };
        h.preview = () => jsonAnswer(
          200,
          creditPreview(
            id: 'cpv_w',
            total: 10000,
            credit: 1000,
            wallet: 9000,
            driverTotal: 8000,
          ),
        );
        await h.openCashSheet(tester);
        expect(CreditHarness.inCase('0,00 kr'), findsOneWidget);
        expect(CreditHarness.inCredit('−10,00 kr'), findsOneWidget);
        expect(CreditHarness.inCredit('−90,00 kr'), findsOneWidget);
        expect(CreditHarness.inCredit('100,00 kr'), findsOneWidget);
        await CreditHarness.finish(tester);
        expect(h.completeBodies.single['previewId'], 'cpv_w');
        expect(h.completeBodies.single['cashCollected'], sek(0));
        await CreditHarness.close(tester);
      });
    },
  );

  group('the app never works the credit out', () {
    testWidgets('the case shows the server\'s cashDue, also when it is not '
        'fare − credit; rows that would not add up are not shown', (
      tester,
    ) async {
      final h = CreditHarness();
      addTearDown(h.dispose);
      // A server answer the phone could not have made itself.
      h.preview = () => jsonAnswer(
        200,
        creditPreview(
          id: 'cpv_x',
          total: 25000,
          credit: 5000,
          driverTotal: 20000,
          cashDue: 18000,
        ),
      );
      await h.openCashSheet(tester);
      expect(CreditHarness.inCase('180,00 kr'), findsOneWidget);
      expect(CreditHarness.inCase('200,00 kr'), findsNothing);
      expect(
        find.text(
          'Collect 180,00 kr. Movera pays 50,00 kr of the fare for the '
          'rider.',
        ),
        findsOneWidget,
      );
      final rows = _rows(tester);
      expect(rows, isNot(contains('Fare incl. VAT')));
      expect(
        rows,
        startsWith(
          'Movera promotion | −50,00 kr | Paid to driver | 180,00 kr | '
          'You earn | 200,00 kr | ',
        ),
      );
      await CreditHarness.finish(tester);
      expect(h.completeBodies.single['cashCollected'], sek(18000));
      await CreditHarness.close(tester);
    });

    testWidgets('offline: the stored cashToCollect is shown as sent (the '
        'credit is not taken off it again)', (tester) async {
      final h = CreditHarness();
      addTearDown(h.dispose);
      h.preview = CreditHarness.offline;
      await h.openCashSheet(tester);
      expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
      expect(CreditHarness.inCase('150,00 kr'), findsNothing);
      expect(
        _rows(tester),
        startsWith(
          'Fare incl. VAT | 250,00 kr | Movera promotion | −50,00 kr | '
          'Paid to driver | 200,00 kr | ',
        ),
      );
      await CreditHarness.close(tester);
    });

    testWidgets('offline: stored numbers that do not add up are not shown '
        '(today\'s rule: no amount the server did not confirm)', (
      tester,
    ) async {
      final h = CreditHarness();
      addTearDown(h.dispose);
      h.trip = {...h.trip, 'cashToCollect': sek(25000)};
      h.preview = CreditHarness.offline;
      await h.openCashSheet(tester);
      expect(
        find.byKey(const ValueKey<String>('cash-collect-sheet')),
        findsNothing,
      );
      expect(h.completeBodies, isEmpty);
      await CreditHarness.close(tester);
    });
  });

  group('D6 weekly cap (weeklyCap.apply): the rider pays the difference', () {
    testWidgets('a preview with a lowered credit shows the higher Collect '
        'amount, and that amount is completed', (tester) async {
      final h = CreditHarness();
      addTearDown(h.dispose);
      // Fixture weeklyCap "reaches_cap_partly": the discount was 50 kr, the
      // cap leaves 20 kr; the server fixed 20 kr at trip start.
      h.trip = {
        ...h.trip,
        'cashToCollect': sek(23000),
        'moveraCredit': sek(2000),
      };
      h.preview = () => jsonAnswer(
        200,
        creditPreview(
          id: 'cpv_cap',
          total: 25000,
          credit: 2000,
          driverTotal: 20000,
        ),
      );
      await h.openCashSheet(tester);
      expect(CreditHarness.inCase('230,00 kr'), findsOneWidget);
      expect(
        find.text(
          'Collect 230,00 kr. Movera pays 20,00 kr of the fare for the '
          'rider.',
        ),
        findsOneWidget,
      );
      expect(
        _rows(tester),
        startsWith(
          'Fare incl. VAT | 250,00 kr | Movera promotion | −20,00 kr | '
          'Paid to driver | 230,00 kr | You earn | 200,00 kr | ',
        ),
      );
      await CreditHarness.finish(tester);
      expect(h.completeBodies.single['cashCollected'], sek(23000));
      await CreditHarness.close(tester);
    });

    for (final (name, credit) in const [('absent', null), ('0', 0)]) {
      testWidgets('cap used up (moveraCredit $name): today\'s screen and '
          'today\'s text exactly, the full fare is collected', (tester) async {
        final h = CreditHarness();
        addTearDown(h.dispose);
        h.trip = {...h.trip, 'cashToCollect': sek(25000)}
          ..remove('moveraCredit');
        h.preview = () => jsonAnswer(200, {
          ...creditPreview(
            id: 'cpv_none',
            total: 25000,
            credit: 0,
            driverTotal: 20000,
          ),
          'moveraCredit': ?(credit == null ? null : sek(credit)),
        });
        await h.openCashSheet(tester);
        expect(CreditHarness.inCase('250,00 kr'), findsOneWidget);
        expect(
          _texts(tester, 'cash-collect-sheet'),
          // Today's sheet, text for text, in the order of the owner's
          // picture of 24 December 2026: title, the label and the amount of
          // the case, the sentence, the two buttons.
          [
            'Collect cash',
            ..._texts(tester, 'cash-collect-case'),
            'Take the cash from Passenger before you finish.',
            'Not yet',
            'Finish ride',
          ],
        );
        expect(_texts(tester, 'cash-collect-case'), contains('250,00 kr'));
        expect(
          find.byKey(const ValueKey<String>('cash-collect-credit')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('cash-collect-offline')),
          findsNothing,
        );
        await CreditHarness.finish(tester);
        expect(h.completeBodies.single['cashCollected'], sek(25000));
        await CreditHarness.close(tester);
      });
    }
  });

  group('switched OFF on the server: the app is exactly today\'s', () {
    testWidgets('no moveraCredit → the sheet is the same, text for text, '
        'with or without the new fields', (tester) async {
      await _openSheet(tester, fare: '200,00 kr', cash: '250,00 kr');
      final today = _texts(tester, 'cash-collect-sheet');
      final size = tester.getSize(
        find.byKey(const ValueKey<String>('cash-collect-sheet')),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      // What the trip flow passes for a trip without a credit.
      await _openSheet(
        tester,
        fare: '200,00 kr',
        cash: '250,00 kr',
        fullFare: _sek(25000),
        wallet: _sek(1000),
        credit: _sek(0),
      );
      expect(_texts(tester, 'cash-collect-sheet'), today);
      expect(
        tester.getSize(
          find.byKey(const ValueKey<String>('cash-collect-sheet')),
        ),
        size,
      );
      expect(today, isNot(contains('Movera promotion')));
      expect(
        find.byKey(const ValueKey<String>('cash-collect-credit')),
        findsNothing,
      );
    });

    test('no moveraCredit in the answers → nothing of the feature is read', () {
      final p = CompletePreview.tryParse(
        creditPreview(id: 'c', total: 25000, credit: 0, driverTotal: 20000),
      )!;
      expect(p.moveraCredit, isNull);
      expect(p.cashDue, _sek(25000));
      final t = IncomeTotals.of({
        'rides': 1,
        'grossFares': sek(25000),
        'moveraCommission': sek(5000),
        'netEarnings': sek(20000),
        'cashCollectedByDriver': sek(25000),
        'paidOutByMovera': sek(0),
      }, 'SEK');
      expect(t.moveraCredit, isNull);
      expect(
        yearStatementTotalLines(t).join('\n'),
        isNot(contains('Movera promotion')),
      );
    });
  });

  group('labels (moveraCredit.labels, tax research 2026-12-11)', () {
    final texts =
        ((jsonDecode(File('contracts/contract.json').readAsStringSync())
                    as Map<String, dynamic>)['moveraCredit']
                as Map<String, dynamic>)['texts']
            as Map<String, dynamic>;

    test('the contract texts are in the app verbatim (sv, en, fr)', () {
      for (final lang in const ['sv', 'en', 'fr']) {
        final arb = _arb(lang);
        for (final (key, text) in const [
          ('creditCollectLine', 'driverCollect'),
          ('creditPromotionLine', 'line'),
          ('creditLedgerLine', 'ledgerLine'),
          ('creditReceiptFare', 'receiptFare'),
          ('creditReceiptPaidToDriver', 'receiptPaidToDriver'),
        ]) {
          expect(
            arb[key],
            (texts[text] as Map)[lang],
            reason: '$lang $key = moveraCredit.texts.$text',
          );
        }
      }
    });

    test('no text of this feature says bonus, gift, "Credit from Movera" or '
        '"Movera credits you" (sv, en, fr)', () {
      final banned = RegExp(
        r'bonus|\bgift\b|gåva|cadeau|prime\b|credit from movera|'
        r'movera credits you|kredit från movera|krediterar dig|'
        r'crédit de movera|vous crédite',
        caseSensitive: false,
      );
      for (final lang in const ['sv', 'en', 'fr']) {
        final arb = _arb(lang);
        final values = [
          for (final e in arb.entries)
            if (!e.key.startsWith('@')) e.value as String,
        ];
        expect(values, hasLength(11), reason: lang);
        for (final value in values) {
          expect(banned.hasMatch(value), isFalse, reason: '$lang: $value');
        }
      }
    });

    testWidgets('earnings are on the full fare: You earn is the server\'s '
        'driverTotal (80 % of the full 200 kr), not of the 150 kr cash', (
      tester,
    ) async {
      final h = CreditHarness();
      addTearDown(h.dispose);
      h.trip = {
        ...h.trip,
        'fare': sek(20000),
        'driverEarnings': sek(16000),
        'commission': sek(4000),
        'cashToCollect': sek(15000),
        'moveraCredit': sek(5000),
      };
      h.preview = () => jsonAnswer(
        200,
        creditPreview(
          id: 'cpv_full',
          total: 20000,
          credit: 5000,
          driverTotal: 16000,
        ),
      );
      await h.openCashSheet(tester);
      // Contract example: Fare 200 incl. VAT · Movera promotion −50 · Paid
      // to driver 150.
      expect(
        _rows(tester),
        startsWith(
          'Fare incl. VAT | 200,00 kr | Movera promotion | −50,00 kr | '
          'Paid to driver | 150,00 kr | You earn | 160,00 kr | ',
        ),
      );
      expect(_rows(tester), isNot(contains('120,00 kr')));
      await CreditHarness.close(tester);
    });

    test('year statement: fares and commission are the full-fare numbers; '
        'the promotion is a line of its own, and a trip line names its '
        'trip in full', () {
      final totals = {
        'rides': 1,
        'grossFares': sek(20000),
        'tips': sek(0),
        'bonuses': sek(0),
        'adjustments': sek(0),
        'moveraCommission': sek(4000),
        'netEarnings': sek(16000),
        'cashCollectedByDriver': sek(15000),
        'paidOutByMovera': sek(0),
        'moveraCredit': sek(5000),
      };
      final t = IncomeTotals.of(totals, 'SEK');
      final lines = yearStatementTotalLines(t);
      expect(lines, contains('Fares: 200,00 kr'));
      expect(lines, contains('Movera\'s fee: 40,00 kr'));
      expect(lines, contains('Earnings: 160,00 kr'));
      expect(lines, contains('Movera promotion: 50,00 kr'));
      // The promotion is never counted as a bonus.
      expect(lines, contains('Bonuses: 0,00 kr'));
      final line = IncomeTripLine(
        localTime: '2026-12-11T10:00',
        tripId: 'trp_9',
        paymentMethod: 'cash',
        totals: t,
      );
      expect(
        tripLineCreditNote(line),
        'Promotion paid by Movera on behalf of the rider, part of the fare '
        'for trip trp_9: 50,00 kr',
      );
      expect(
        tripLineCreditNote(
          IncomeTripLine(
            localTime: '2026-12-11T10:00',
            tripId: 'trp_9',
            paymentMethod: 'cash',
            totals: IncomeTotals.of({...totals}..remove('moveraCredit'), 'SEK'),
          ),
        ),
        isNull,
      );
    });
  });
}
