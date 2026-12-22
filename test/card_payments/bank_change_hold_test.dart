import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';
import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';

/// Contract v0.18.226 `payoutHold.bankChange` (owner Q4 2026-12-16): after a
/// bank change the server pauses payouts and `GET /driver/payout-account`
/// carries `bankHold { until, newLast4 }`. My bank and the wallet say
/// "Payouts paused until … because your bank account was changed." An
/// answer without the field (an older server) or with a broken one still
/// reads as before (never a crash, never a made-up pause).
void main() {
  tearDown(DriverAppTexts.reset);

  test(
    'payout-account: bankHold read; absent or broken = none; old fields unchanged',
    () {
      final base = <String, dynamic>{
        'status': 'active',
        'heldBalance': {'amountMinor': 0, 'currency': 'SEK'},
        'nextPayoutAt': '2026-12-21T07:00:00.000Z',
      };
      final old = DriverPayoutAccount.of(base);
      expect(old.bankHold, isNull);
      expect(old.status, PayoutAccountStatus.active);
      expect(old.nextPayoutAt, DateTime.utc(2026, 12, 21, 7));
      final held = DriverPayoutAccount.of({
        ...base,
        'bankHold': {'until': '2026-12-19T10:00:00.000Z', 'newLast4': '2222'},
      });
      expect(held.bankHold!.until, DateTime.utc(2026, 12, 19, 10));
      expect(held.bankHold!.newLast4, '2222');
      for (final broken in <Object?>[
        'x',
        {'until': 'soon', 'newLast4': '2222'},
        {'until': '2026-12-19T10:00:00.000Z', 'newLast4': '22'},
        {'until': '2026-12-19T10:00:00.000Z'},
      ]) {
        final read = DriverPayoutAccount.of({...base, 'bankHold': broken});
        expect(read.bankHold, isNull, reason: '$broken');
        expect(read.status, PayoutAccountStatus.active);
      }
    },
  );

  for (final lang in ['en', 'sv', 'fr']) {
    testWidgets(
      'My bank ($lang): the pause line replaces the next payout line',
      (tester) async {
        DriverAppTexts.language = lang;
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final until = DateTime.utc(2026, 12, 19, 10);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PayoutAccountCard(
                load: () async => DriverPayoutAccount(
                  status: PayoutAccountStatus.active,
                  heldBalance: const Money(minorUnits: 0, currency: 'SEK'),
                  nextPayoutAt: DateTime.utc(2026, 12, 21, 7),
                  bankHold: PayoutBankHold(until: until, newLast4: '2222'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('payout-bank-hold')), findsOneWidget);
        final text = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const ValueKey('payout-bank-hold')),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(text, contains(PayoutBankHoldLine.untilText(until)));
        final words = {
          'en': 'bank account was changed',
          'sv': 'bankkonto ändrades',
          'fr': 'compte bancaire a été modifié',
        };
        expect(text, contains(words[lang]));
      },
    );
  }

  // Words: Fable 3, 2026-12-22. The hour is the phone's own.
  for (final (lang, words) in const [
    ('en', 'Payouts paused until 19 Dec 2026 at 11:00 because'),
    ('sv', 'Utbetalningar pausade till 19 dec. 2026 kl. 11:00 eftersom'),
    ('fr', "Versements suspendus jusqu'au 19 déc. 2026 à 11:00 car"),
  ]) {
    testWidgets('the end of the pause is said as a time ($lang), and fits 320 '
        'with the largest text', (tester) async {
      DriverAppTexts.language = lang;
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(3.12),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: PayoutBankHoldLine(
                  hold: PayoutBankHold(
                    until: DateTime(2026, 12, 19, 11),
                    newLast4: '2222',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining(words), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('My bank without a pause: no pause line (as before)', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PayoutAccountCard(
            load: () async => DriverPayoutAccount(
              status: PayoutAccountStatus.active,
              heldBalance: const Money(minorUnits: 0, currency: 'SEK'),
              nextPayoutAt: DateTime.utc(2026, 12, 21, 7),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payout-bank-hold')), findsNothing);
    expect(find.byKey(const ValueKey('payout-active')), findsOneWidget);
  });

  testWidgets('wallet line: shown only while a pause runs; a failed read '
      'shows nothing', (tester) async {
    DriverAppTexts.language = 'en';
    final until = DateTime.utc(2026, 12, 19, 10);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              LivePayoutBankHold(
                load: () async => DriverPayoutAccount(
                  status: PayoutAccountStatus.active,
                  heldBalance: const Money(minorUnits: 0, currency: 'SEK'),
                  bankHold: PayoutBankHold(until: until, newLast4: '2222'),
                ),
              ),
              LivePayoutBankHold(load: () async => throw StateError('down')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payout-bank-hold')), findsOneWidget);
  });
}
