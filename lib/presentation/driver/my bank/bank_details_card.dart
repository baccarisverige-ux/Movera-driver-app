import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/payout/bank_details.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/my%20bank/add%20new%20account/add_new_account.dart';
import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// My bank in a zone where the driver types his bank in the app (contract
/// `driverBankDetails`, mode `typed`): the bank's name and the last 4, or
/// that none is saved, and the button that opens the form.
class BankDetailsCard extends StatefulWidget {
  const BankDetailsCard({super.key});

  @override
  State<BankDetailsCard> createState() => _BankDetailsCardState();
}

class _BankDetailsCardState extends State<BankDetailsCard> {
  late Future<DriverBankDetails> _view = _load();

  Future<DriverBankDetails> _load() =>
      LiveDriverServices.instance!.earnings.bankDetails();

  void _show(Future<DriverBankDetails> view) {
    if (!mounted) return;
    setState(() {
      _view = view;
    });
  }

  void _edit() => pushSingle(
    context,
    TopToBottomTransition(
      AddNewAccount(
        save: (input, key) async {
          final saved = await LiveDriverServices.instance!.earnings
              .saveBankDetails(input, idempotencyKey: key);
          _show(Future.value(saved));
        },
      ),
    ),
  );

  static Widget _sentence(String text, {Key? key}) => Padding(
    padding: const EdgeInsets.fromLTRB(15.64, 11.7, 15.64, 15),
    child: KeepWordsText(
      text,
      textKey: key,
      style: MoveraPageText.style(
        14.3,
        line: 20.5,
        color: MoveraPageColors.second,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<DriverBankDetails>(
    future: _view,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const MoveraLoadingLine();
      }
      final bank = snap.data;
      if (snap.hasError || bank == null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MoveraNotice(
              tr.payoutLoadFailed,
              textKey: const ValueKey<String>('payout-load-failed'),
            ),
            MoveraInset(
              child: Align(
                alignment: Alignment.centerLeft,
                child: MoveraTextButton(
                  label: tr.retry,
                  onTap: () => _show(_load()),
                ),
              ),
            ),
          ],
        );
      }
      // In a fleet that is not his own the server refuses a bank from him.
      final toFleet = payoutToFleetText(context);
      final hold = bank.holdUntil;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoveraBand(
            key: const ValueKey<String>('bank-details'),
            separator: MoveraSeparator.text,
            children: [
              MoveraRow(
                title:
                    toFleet ??
                    (bank.saved
                        ? bank.bankName ?? tr.bankAccount
                        : tr.noPayoutAccountConnected),
                icon: MoveraIcon.card,
                subtitle: toFleet == null && bank.saved && bank.last4 != null
                    ? '•••• ${bank.last4}'
                    : null,
              ),
              if (toFleet != null)
                _sentence(tr.payErrPayoutGoesToFleet)
              else if (hold != null && hold.isAfter(DateTime.now()))
                Padding(
                  padding: const EdgeInsets.fromLTRB(15.64, 9.8, 15.64, 11.7),
                  child: PayoutBankHoldLine(
                    hold: PayoutBankHold(
                      until: hold,
                      newLast4: bank.last4 ?? '',
                    ),
                  ),
                )
              else if (!bank.saved)
                _sentence(tr.bankTypedBody),
            ],
          ),
          if (toFleet == null) ...[
            const SizedBox(height: 18.6),
            MoveraInset(
              child: MoveraButton(
                key: const ValueKey<String>('bank-details-edit'),
                label: bank.saved ? tr.bankTypedChange : tr.payoutAddBankButton,
                onTap: _edit,
              ),
            ),
          ],
        ],
      );
    },
  );
}
