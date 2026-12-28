// Rule 21 (P4): the old next-payout card is kept, unused by the new Wallet
// page. This keeps it working until the owner decides about it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet_old_next_payout_card.dart';

void main() {
  testWidgets('kept old next-payout card still shows its lines', (t) async {
    DriverAppTexts.language = 'en';
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: WalletOldNextPayoutCard())),
    );
    expect(find.text(tr.noAutomaticPayout), findsOneWidget);
    expect(find.text(tr.notSet), findsOneWidget);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletOldNextPayoutCard(next: DateTime(2026, 11, 16, 8)),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('wallet-next-payout')), findsOneWidget);
    expect(find.text(tr.notSet), findsNothing);
  });
}
