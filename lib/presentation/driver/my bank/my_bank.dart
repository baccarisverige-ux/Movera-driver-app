import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/payout/bank_details.dart';
import 'package:movera/presentation/driver/my%20bank/bank_details_page.dart';
import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/my%20bank/add%20new%20account/add_new_account.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/movera_page.dart';

class MyBank extends StatelessWidget {
  const MyBank({super.key});

  static const bool _showOldLiveLine = false;

  @override
  Widget build(BuildContext context) {
    // Contract driverBankDetails: the zone says where he gives his bank. A
    // company's driver who is not its owner gives none: his page as before.
    if (LiveDriverServices.active &&
        BankDetailsMode.current == BankDetailsMode.typed &&
        payoutToFleetText(context) == null) {
      return const BankDetailsPage();
    }
    return MoveraPage(
      title: tr.myBank,
      onBack: () => maybePopOwned(context),
      // Audit 2026-11-01: no preview form on a live build.
      action: LiveDriverServices.active
          ? null
          : IconButton(
              tooltip: tr.bankPreviewAccountDetails,
              onPressed: () {
                pushSingle(
                  context,
                  TopToBottomTransition(const AddNewAccount()),
                );
              },
              icon: const Icon(
                Icons.add_rounded,
                size: 25,
                color: MoveraPageColors.ink,
              ),
            ),
      // Not a list: with large text the card is taller than the screen, and a
      // list dropped it on the way down and read the bank again.
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          top: 22.8,
          bottom: 28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // v0.18.223 (cardPayments.driverApp, owner 2026-12-14): on a live
            // build, the bank for card rides (Stripe Connect Express) and the
            // money kept for him. The older texts below stay (Rule 21).
            if (LiveDriverServices.active)
              const PayoutAccountCard()
            else ...[
              MoveraBand(
                children: [
                  MoveraRow(
                    title: tr.noPayoutAccountConnected,
                    icon: MoveraIcon.card,
                  ),
                ],
              ),
              const SizedBox(height: 9.5),
              MoveraNotice(tr.bankLocalPreviewOnly),
              const SizedBox(height: 9.5),
              MoveraNotice(tr.bankCheckInPreview),
            ],
            // v0.18.223: the "soon" line is no longer shown on a live build
            // (the card above replaces it); kept for the record (Rule 21).
            if (LiveDriverServices.active && _showOldLiveLine)
              MoveraNotice(tr.liveBankSoon),
          ],
        ),
      ),
    );
  }
}
