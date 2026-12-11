import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/live_trip_money.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_credit_harness.dart';

/// Contract v0.18.209 `moveraCredit` (Rules plan/LANE-B-JOB1-STEPS-S2.md
/// D-4, approved mockup plan/mockups/lane-b-driver-trip-end.png): the trip
/// end shows "Collect 200 kr. Movera pays 50 kr of the fare for the rider."
/// and the summary in the driver's name (`moveraCredit.labels`): Fare incl.
/// VAT 250 kr, Movera promotion −50 kr, Paid to driver 200 kr, then You
/// earn 250 kr and the promotion's full label.
const _credit = Money(minorUnits: 5000, currency: 'SEK');

Future<void> _open(
  WidgetTester tester, {
  Money? credit = _credit,
  bool offline = false,
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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
                cash: '200,00 kr',
                riderName: 'Houssem B',
                moveraCredit: credit,
                fullFare: const Money(minorUnits: 25000, currency: 'SEK'),
                tripId: 'trp_1',
                offline: offline,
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

String _textOf(WidgetTester tester, String key) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(ValueKey<String>(key)),
        matching: find.byType(Text),
      ),
    )
    .map((t) => t.data ?? t.textSpan!.toPlainText())
    .join(' | ');

void main() {
  group('parse', () {
    test('CompletePreview.moveraCredit: the server number, same currency, '
        'above 0; absent from an older server', () {
      final p = CompletePreview.tryParse(
        creditPreview(id: 'c', total: 25000, credit: 5000, driverTotal: 25000),
      )!;
      expect(p.moveraCredit, _credit);
      expect(p.cashDue.formatted, '200,00 kr');
      final old = CompletePreview.tryParse(
        creditPreview(id: 'c', total: 25000, credit: 0, driverTotal: 25000),
      )!;
      expect(old.moveraCredit, isNull);
      final euro = CompletePreview.tryParse({
        ...creditPreview(id: 'c', total: 25000, credit: 5000, driverTotal: 1),
        'moveraCredit': {'amountMinor': 5000, 'currency': 'EUR'},
      })!;
      expect(euro.moveraCredit, isNull);
    });

    test('TripProjection.moveraCredit and the stored amount to collect: '
        'the server\'s cashToCollect as sent, nothing taken off on the '
        'phone', () {
      final money = LiveTripMoney.tryParse({
        'paymentMethod': 'cash',
        'fare': sek(25000),
        'driverEarnings': sek(25000),
        'cashToCollect': sek(20000),
        'moveraCredit': sek(5000),
      })!;
      expect(money.moveraCredit, _credit);
      expect(money.storedCollectWithCredit?.formatted, '200,00 kr');
      expect(money.walletApplied, isNull);
      final noCredit = LiveTripMoney.tryParse({
        'paymentMethod': 'cash',
        'fare': sek(25000),
        'driverEarnings': sek(25000),
        'cashToCollect': sek(25000),
      })!;
      expect(noCredit.moveraCredit, isNull);
      expect(noCredit.storedCollectWithCredit, isNull);
      final card = LiveTripMoney.tryParse({
        'paymentMethod': 'card',
        'fare': sek(25000),
        'driverEarnings': sek(25000),
        'cashToCollect': sek(0),
        'moveraCredit': sek(5000),
      })!;
      // Rule D / contract: a card trip never gets a credit.
      expect(card.moveraCredit, isNull);
    });
  });

  testWidgets('cash_collect_shows_credit_line: Collect 200 kr; Fare incl. '
      'VAT, Movera promotion −50 kr, Paid to driver; You earn; the full '
      'label', (tester) async {
    await _open(tester);
    expect(CreditHarness.inCase('200,00 kr'), findsOneWidget);
    expect(
      find.text(
        'Collect 200,00 kr. Movera pays 50,00 kr of the fare for the rider.',
      ),
      findsOneWidget,
    );
    final rows = _textOf(tester, 'cash-collect-credit');
    expect(
      rows,
      startsWith(
        'Fare incl. VAT | 250,00 kr | Movera promotion | −50,00 kr | '
        'Paid to driver | 200,00 kr | You earn | 250,00 kr | ',
      ),
    );
    expect(
      rows,
      contains(
        'Promotion paid by Movera on behalf of the rider, part of the '
        'fare for trip trp_1. Movera settles the 50,00 kr in your weekly '
        'payout.',
      ),
    );
    expect(
      find.byKey(const ValueKey<String>('cash-collect-offline')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline: the stored amount is marked as fixed at trip start', (
    tester,
  ) async {
    await _open(tester, offline: true);
    expect(
      _textOf(tester, 'cash-collect-offline'),
      'Offline · amount fixed at trip start',
    );
  });

  for (final (lang, collect, credit, payout) in const [
    (
      'sv',
      'Ta betalt 200,00 kr. Movera betalar 50,00 kr av priset åt resenären.',
      'Pris inkl. moms | 250,00 kr | Movera-kampanj | −50,00 kr | '
          'Betalt till föraren | 200,00 kr',
      'Kampanj betald av Movera för resenärens räkning, del av priset för '
          'resa trp_1. Movera reglerar 50,00 kr i din veckoutbetalning.',
    ),
    (
      'fr',
      'Encaissez 200,00 kr. Movera paie 50,00 kr du prix pour le passager.',
      'Prix TTC | 250,00 kr | Promotion Movera | −50,00 kr | '
          'Payé au chauffeur | 200,00 kr',
      'Promotion payée par Movera pour le compte du passager, partie du '
          'prix de la course trp_1. Movera règle 50,00 kr dans votre '
          'virement hebdomadaire.',
    ),
  ]) {
    testWidgets('$lang texts', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() => DriverLanguage.choose(lang));
      DriverAppTexts.language = lang;
      addTearDown(DriverLanguage.resetForTest);
      addTearDown(() => DriverAppTexts.language = 'en');
      await _open(tester);
      expect(find.text(collect), findsOneWidget);
      final rows = _textOf(tester, 'cash-collect-credit');
      expect(rows, contains(credit));
      expect(rows, contains(payout));
    });
  }

  testWidgets('small phone, large text: the finish button stays visible', (
    tester,
  ) async {
    await _open(tester, size: const Size(375, 667), scale: 2);
    expect(tester.takeException(), isNull);
    final finish = find.byKey(const ValueKey('cash-complete-ride'));
    final r = tester.getRect(finish);
    expect(r.bottom <= 667, isTrue, reason: '$r');
    expect(finish.hitTestable(), findsOneWidget);
  });
}
