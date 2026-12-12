import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/live_trip_money.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/l10n/app_localizations_en.dart';
import 'package:movera/l10n/app_localizations_fr.dart';
import 'package:movera/l10n/app_localizations_sv.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_movera_parts.dart';

import '../_credit_harness.dart';
import '_taximeter_harness.dart';

Money kr(int minor) => Money(minorUnits: minor, currency: 'SEK');

/// Contract v0.18.209 (`moveraCredit.taximeter`, `.receiptNumber`,
/// `.payoutParts`): the server's objects are taken as sent; texts are the
/// contract's verbatim in sv/en/fr.
void main() {
  final contract =
      jsonDecode(File('contracts/contract.json').readAsStringSync())
          as Map<String, dynamic>;
  final mc = contract['moveraCredit'] as Map<String, dynamic>;

  test('TaximeterSplit: valid split as sent; a broken one is null', () {
    final ok = TaximeterSplit.tryParse(
      taximeter(fixed: 25000, collect: 20000, movera: 5000, isFinal: false),
    )!;
    expect(ok.fixedPrice, kr(25000));
    expect(ok.collectFromRider, kr(20000));
    expect(ok.moveraPart, kr(5000));
    expect(ok.isFinal, isFalse);
    for (final bad in <Object?>[
      null,
      'x',
      {'fixedPrice': sek(1)},
      taximeter(fixed: 100, collect: 90, movera: 20, isFinal: true),
      {
        ...taximeter(fixed: 100, collect: 80, movera: 20, isFinal: true),
        'final': 'yes',
      },
      {
        ...taximeter(fixed: 100, collect: 80, movera: 20, isFinal: true),
        'moveraPart': {'amountMinor': 20, 'currency': 'EUR'},
      },
    ]) {
      expect(TaximeterSplit.tryParse(bad), isNull, reason: '$bad');
    }
  });

  test('the fixture cases parse; the invariant holds with the wallet', () {
    final fx =
        jsonDecode(
              File('contracts/fixtures/movera_credit.json').readAsStringSync(),
            )['taximeter']
            as List;
    for (final c in fx.cast<Map<String, dynamic>>()) {
      final e = c['expect'] as Map<String, dynamic>?;
      if (e == null) continue;
      final split = TaximeterSplit.tryParse(
        taximeter(
          fixed: e['fixedPrice'] as int,
          collect: e['collectFromRider'] as int,
          movera: e['moveraPart'] as int,
          isFinal: e['final'] as bool,
        ),
      )!;
      final wallet = (c['wallet'] as int).clamp(0, c['total'] as int);
      expect(
        split.collectFromRider.minorUnits +
            split.moveraPart.minorUnits +
            wallet,
        split.fixedPrice.minorUnits,
        reason: c['name'] as String,
      );
    }
  });

  test('projection and preview carry it; a card trip never', () {
    final cash = LiveTripMoney.tryParse({
      'paymentMethod': 'cash',
      'fare': sek(25000),
      'driverEarnings': sek(25000),
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    })!;
    expect(cash.taximeter?.moveraPart, kr(5000));
    final card = LiveTripMoney.tryParse({
      'paymentMethod': 'card',
      'fare': sek(25000),
      'driverEarnings': sek(25000),
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    })!;
    expect(card.taximeter, isNull);
    final preview = CompletePreview.tryParse({
      ...creditPreview(id: 'p', total: 25000, credit: 5000, driverTotal: 25000),
      'taximeter': taximeter(
        fixed: 25000,
        collect: 20000,
        movera: 5000,
        isFinal: true,
      ),
    })!;
    expect(preview.taximeter?.collectFromRider, kr(20000));
    expect(
      CompletePreview.tryParse(
        creditPreview(id: 'p', total: 25000, credit: 5000, driverTotal: 25000),
      )!.taximeter,
      isNull,
    );
  });

  test('TaximeterMemory: re-key whenever the fixed price differs from the '
      'first one shown, before boarding too (second review D1)', () {
    TaximeterMemory.clearForTest();
    TaximeterSplit split(int fixed, {required bool isFinal}) =>
        TaximeterSplit.tryParse(
          taximeter(
            fixed: fixed,
            collect: fixed - 5000,
            movera: 5000,
            isFinal: isFinal,
          ),
        )!;
    final shown = split(25000, isFinal: false);
    TaximeterMemory.observe('t', shown);
    expect(TaximeterMemory.lastFinal('t'), isNull);
    expect(TaximeterMemory.rekeyTo('t', shown), isNull);
    // A route change before boarding (final=false): re-key.
    expect(
      TaximeterMemory.rekeyTo('t', split(26000, isFinal: false)),
      kr(26000),
    );
    final boarded = split(25000, isFinal: true);
    TaximeterMemory.observe('t', boarded);
    expect(TaximeterMemory.lastFinal('t'), boarded);
    expect(TaximeterMemory.rekeyTo('t', boarded), isNull);
    final changed = split(28000, isFinal: true);
    expect(TaximeterMemory.rekeyTo('t', changed), kr(28000));
    TaximeterMemory.keyed('t', kr(28000));
    expect(TaximeterMemory.rekeyTo('t', changed), isNull);
  });

  test(
    'earlierFee: its own line, never in the fixed price (second review S1)',
    () {
      final split = TaximeterSplit.tryParse({
        ...taximeter(fixed: 20000, collect: 17000, movera: 3000, isFinal: true),
        'earlierFee': sek(2000),
      })!;
      expect(split.earlierFee, kr(2000));
      expect(split.fixedPrice, kr(20000));
      expect(
        TaximeterSplit.tryParse({
          ...taximeter(fixed: 100, collect: 100, movera: 0, isFinal: true),
          'earlierFee': {'amountMinor': 1, 'currency': 'EUR'},
        }),
        isNull,
      );
    },
  );

  test('keyedPrice: the server\'s re-key (no phone memory needed)', () {
    TaximeterMemory.clearForTest();
    final split = TaximeterSplit.tryParse({
      ...taximeter(fixed: 28000, collect: 23000, movera: 5000, isFinal: true),
      'keyedPrice': sek(25000),
    })!;
    expect(split.keyedPrice, kr(25000));
    expect(TaximeterMemory.rekeyTo('fresh-app', split), kr(28000));
    final same = TaximeterSplit.tryParse({
      ...taximeter(fixed: 25000, collect: 20000, movera: 5000, isFinal: true),
      'keyedPrice': sek(25000),
    });
    expect(TaximeterMemory.rekeyTo('fresh-app', same), isNull);
    // The price the driver confirmed wins over the server's keyedPrice.
    TaximeterMemory.keyed('fresh-app', kr(28000));
    expect(TaximeterMemory.rekeyTo('fresh-app', split), isNull);
    expect(
      TaximeterSplit.tryParse({
        ...taximeter(fixed: 100, collect: 100, movera: 0, isFinal: true),
        'keyedPrice': {'amountMinor': 100, 'currency': 'EUR'},
      }),
      isNull,
    );
    expect(
      TaximeterSplit.tryParse(
        taximeter(fixed: 25000, collect: 25000, movera: 0, isFinal: true),
      )!.noMoveraPart,
      isTrue,
    );
  });

  test('receipt number: the contract form only', () {
    final pattern = RegExp(
      (mc['receiptNumber'] as Map<String, dynamic>)['pattern'] as String,
    );
    for (final v in ['SE-2027-000123', 'TN-2027-1000000']) {
      expect(receiptNumberOf(v), v);
      expect(pattern.hasMatch(v), isTrue);
    }
    for (final v in ['SE-2027-123', 'se-2027-000123', '', 12]) {
      expect(receiptNumberOf(v), isNull, reason: '$v');
    }
    expect(
      TripFinishInfo.tryParse({
        'endedEarly': false,
        'receiptNumber': 'SE-2027-000123',
      })!.receiptNumber,
      'SE-2027-000123',
    );
  });

  test('payout Movera parts: rows as sent (signed), invalid rows dropped', () {
    final payout = DriverPayout.tryParse({
      'amount': sek(1500),
      'status': 'pending',
      'periodStart': '2027-01-04T07:00:00Z',
      'periodEnd': '2027-01-11T07:00:00Z',
      'tripCount': 2,
      'moveraParts':
          (jsonDecode(
                    File(
                      'contracts/fixtures/movera_credit.json',
                    ).readAsStringSync(),
                  )['payoutParts']['moveraParts']
                  as List)
              .followedBy([
                {'tripId': '', 'endedAt': 'x'},
              ])
              .toList(),
    })!;
    expect(payout.moveraParts, hasLength(3));
    expect(payout.moveraParts.map((p) => p.amount.minorUnits).toList(), [
      -1500,
      3000,
      2500,
    ]);
    expect(payout.moveraParts.first.receiptNumber, 'SE-2026-000990');
    final none = DriverPayout.tryParse({
      'amount': sek(1500),
      'status': 'paid',
      'periodStart': '2027-01-04T07:00:00Z',
      'periodEnd': '2027-01-11T07:00:00Z',
    })!;
    expect(none.moveraParts, isEmpty);
  });

  testWidgets('the weekly payout lists each part: date and time, receipt '
      'number, amount', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PayoutMoveraParts(
            parts: [
              PayoutMoveraPart(
                tripId: 'trp_1',
                endedAt: DateTime.utc(2027, 1, 4, 9, 12),
                receiptNumber: 'SE-2027-000041',
                amount: kr(3000),
              ),
              PayoutMoveraPart(
                tripId: 'trp_0',
                endedAt: DateTime.utc(2026, 12, 30, 21, 5),
                amount: kr(-1500),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Invoice/credit Movera per trip'), findsOneWidget);
    expect(find.textContaining('SE-2027-000041'), findsOneWidget);
    expect(find.text('30,00 kr'), findsOneWidget);
    expect(
      find.text('−15,00 kr').evaluate().length +
          find.text('-15,00 kr').evaluate().length,
      1,
    );
  });

  test('texts verbatim from the contract (sv, en, fr)', () {
    final t =
        (mc['taximeter'] as Map<String, dynamic>)['texts']
            as Map<String, dynamic>;
    String c(String key, String lang) =>
        ((t[key] as Map<String, dynamic>)[lang] as String);
    for (final (lang, l) in [
      ('en', AppLocalizationsEn()),
      ('sv', AppLocalizationsSv()),
      ('fr', AppLocalizationsFr()),
    ]) {
      expect(l.taximeterFixed('{fare}'), c('taximeterFixed', lang));
      expect(l.taximeterCollect('{cash}'), c('collectFromRider', lang));
      expect(l.taximeterMoveraPart('{credit}'), c('moveraPart', lang));
      expect(l.taximeterNeverDiscount, c('neverDiscountButton', lang));
      expect(l.taximeterRekey('{fare}'), c('rekey', lang));
      expect(l.taximeterLockedAtStart, c('lockedAtStart', lang));
      expect(l.taximeterNoMoveraPart, c('noMoveraPart', lang));
      expect(l.taximeterEarlierFee('{fee}'), c('earlierFee', lang));
      expect(l.taximeterRekeyDone, c('rekeyDone', lang));
      expect(
        l.receiptNumberLabel,
        ((mc['receiptNumber'] as Map)['texts'] as Map)['label'][lang],
      );
      expect(
        l.payoutMoveraPartsTitle,
        ((mc['payoutParts'] as Map)['texts'] as Map)['title'][lang],
      );
    }
    expect(c('taximeterFixed', 'sv'), 'Taxameter: {fare} (fast pris)');
    expect(
      c('neverDiscountButton', 'sv'),
      'Använd aldrig taxameterns rabattknapp.',
    );
    expect(c('lockedAtStart', 'sv'), 'Beloppet låses när resan startar.');
  });
}
