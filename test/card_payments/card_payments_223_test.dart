import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';

/// Contract v0.18.223 `cardPayments.driverApp` (owner 2026-12-14): a card or
/// Apple Pay trip says "Paid by card – collect nothing" with no cash case;
/// My bank shows "Add bank to get paid" with the money kept for him and
/// opens Stripe's page; a driver with an active bank sees the next payout.
/// Fails before v0.18.223 (no paidByCard, no payout account).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  tearDown(DriverAppTexts.reset);

  for (final language in ['sv', 'en', 'fr']) {
    testWidgets('card trip: collect nothing, no cash case ($language)', (
      tester,
    ) async {
      DriverAppTexts.language = language;
      _phone(tester);
      await tester.pumpWidget(
        _host(
          const CashCollectSheet(
            fare: '80,00 kr',
            cash: '0,00 kr',
            riderName: 'Anna',
            live: true,
            paidByCard: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
      expect(find.text(tr.paidByCardCollectNothingSub), findsOneWidget);
      expect(find.byKey(const ValueKey('cash-collect-case')), findsNothing);
      expect(find.byKey(const ValueKey('cash-complete-ride')), findsOneWidget);
    });
  }

  testWidgets('cash trip unchanged: the cash case and amount stay', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    _phone(tester);
    await tester.pumpWidget(
      _host(
        const CashCollectSheet(
          fare: '80,00 kr',
          cash: '100,00 kr',
          riderName: 'Anna',
          live: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('cash-collect-case')), findsOneWidget);
    expect(find.text(tr.paidByCardCollectNothing), findsNothing);
  });

  test('payout account: parse, broken answers refused', () {
    final a = DriverPayoutAccount.of({
      'status': 'none',
      'heldBalance': {'amountMinor': 124000, 'currency': 'SEK'},
      'nextPayoutAt': null,
    });
    expect(a.status, PayoutAccountStatus.none);
    expect(a.needsBank, isTrue);
    expect(a.heldBalance.minorUnits, 124000);
    final b = DriverPayoutAccount.of({
      'status': 'active',
      'heldBalance': {'amountMinor': 0, 'currency': 'SEK'},
      'nextPayoutAt': '2026-12-21T08:00:00Z',
    });
    expect(b.needsBank, isFalse);
    expect(b.nextPayoutAt, DateTime.utc(2026, 12, 21, 8));
    expect(
      () => DriverPayoutAccount.of({'status': 'odd', 'heldBalance': {}}),
      throwsFormatException,
    );
    expect(
      () => DriverPayoutAccount.of({'status': 'none'}),
      throwsFormatException,
    );
    expect(
      PayoutOnboardingLink.of({
        'url': 'https://connect.stripe.com/setup/e/x',
      }).url.host,
      'connect.stripe.com',
    );
    expect(
      () => PayoutOnboardingLink.of({'url': 'http://evil.example'}),
      throwsFormatException,
    );
  });

  testWidgets('My bank: add bank with money kept, opens the Stripe link', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    _phone(tester);
    Uri? opened;
    await tester.pumpWidget(
      _host(
        PayoutAccountCard(
          load: () async => const DriverPayoutAccount(
            status: PayoutAccountStatus.none,
            heldBalance: Money(minorUnits: 124000, currency: 'SEK'),
          ),
          makeLink: () async => PayoutOnboardingLink(
            url: Uri.parse('https://connect.stripe.com/setup/e/x'),
          ),
          openLink: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr.payoutAddBankTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('payout-held')), findsOneWidget);
    expect(find.text(tr.payoutAddBankButton), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payout-add-bank-button')));
    await tester.pumpAndSettle();
    expect(opened?.host, 'connect.stripe.com');
  });

  testWidgets(
    'My bank: active bank shows the weekly payout; error never an amount',
    (tester) async {
      DriverAppTexts.language = 'en';
      _phone(tester);
      await tester.pumpWidget(
        _host(
          PayoutAccountCard(
            load: () async => DriverPayoutAccount(
              status: PayoutAccountStatus.active,
              heldBalance: const Money(minorUnits: 0, currency: 'SEK'),
              nextPayoutAt: DateTime.utc(2026, 12, 21, 8),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(tr.payoutActiveTitle), findsOneWidget);
      await tester.pumpWidget(
        _host(
          PayoutAccountCard(
            key: const ValueKey('b'),
            load: () async => throw const FormatException('x'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payout-load-failed')), findsOneWidget);
    },
  );

  test('Apple Pay is named in the ride history', () {
    DriverAppTexts.language = 'en';
    expect(paymentMethodText('apple_pay'), tr.paymentApplePay);
    expect(paymentMethodText('card'), tr.paymentCard);
  });
}
