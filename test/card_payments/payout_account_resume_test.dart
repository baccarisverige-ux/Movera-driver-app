import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';

/// Contract v0.18.223 `cardPayments.driverApp`: Money › Bank opens Stripe
/// Connect Express onboarding in the browser. When the driver comes back
/// (the app resumes) the account is read again, so the new status shows.
///
/// Fails before: the account was read only once, right when the browser
/// opened (still "pending" then), and never again on the return.
void main() {
  tearDown(DriverAppTexts.reset);

  testWidgets('My bank: back from Stripe onboarding (app resume) the new '
      'status shows', (tester) async {
    DriverAppTexts.language = 'en';
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const held = Money(minorUnits: 124000, currency: 'SEK');
    // What the server says on each read: no bank; still pending while
    // the driver is in Stripe's page; active once he finished there.
    final answers = <DriverPayoutAccount>[
      const DriverPayoutAccount(
        status: PayoutAccountStatus.none,
        heldBalance: held,
      ),
      const DriverPayoutAccount(
        status: PayoutAccountStatus.pending,
        heldBalance: held,
      ),
      DriverPayoutAccount(
        status: PayoutAccountStatus.active,
        heldBalance: const Money(minorUnits: 0, currency: 'SEK'),
        nextPayoutAt: DateTime.utc(2026, 12, 21, 8),
      ),
    ];
    var reads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PayoutAccountCard(
            load: () async => answers[(reads++).clamp(0, answers.length - 1)],
            makeLink: () async => PayoutOnboardingLink(
              url: Uri.parse('https://connect.stripe.com/setup/e/x'),
            ),
            openLink: (_) async => true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payout-add-bank')), findsOneWidget);

    // The driver opens Stripe; the app goes to the background.
    await tester.tap(find.byKey(const ValueKey('payout-add-bank-button')));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    // Still in Stripe: the screen says to finish the bank.
    expect(find.text(tr.payoutFinishBankButton), findsOneWidget);

    // Back in the app: the account is read again and is active.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payout-active')), findsOneWidget);
    expect(find.text(tr.payoutActiveTitle), findsOneWidget);
    expect(reads, 3);
  });
}
