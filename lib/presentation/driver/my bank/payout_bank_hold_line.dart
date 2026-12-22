import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/payout/payout_account.dart';

/// Contract v0.18.226 `payoutHold.bankChange.driverAppTexts.paused` (owner
/// Q4 2026-12-16): "Payouts paused until `date time` because your bank
/// account was changed." on My bank and in the wallet. The time is the
/// server's [PayoutBankHold.until], shown in the phone's time zone.
class PayoutBankHoldLine extends StatelessWidget {
  const PayoutBankHoldLine({super.key, required this.hold});

  final PayoutBankHold hold;

  static String untilText(DateTime until) {
    final local = until.toLocal();
    return tr.payoutUntilAt(
      DriverDates.dayMonthYear(local),
      DriverDates.time(local),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('payout-bank-hold'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        tr.payoutPausedBankChange(untilText(hold.until)),
        style: const TextStyle(
          color: Color(0xFF8A4B00),
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
      ),
    );
  }
}

/// The wallet's line: reads `GET /driver/payout-account` once and shows
/// [PayoutBankHoldLine] only while a bank change pause runs (nothing on an
/// error or without a pause: the wallet never shows a made-up state).
class LivePayoutBankHold extends StatefulWidget {
  const LivePayoutBankHold({super.key, this.load});

  /// Reads the account; default: the live server.
  final Future<DriverPayoutAccount> Function()? load;

  @override
  State<LivePayoutBankHold> createState() => _LivePayoutBankHoldState();
}

class _LivePayoutBankHoldState extends State<LivePayoutBankHold> {
  late final Future<DriverPayoutAccount?> _view = _load();

  Future<DriverPayoutAccount?> _load() async {
    try {
      final load = widget.load;
      if (load != null) return await load();
      final live = LiveDriverServices.instance;
      if (live == null) return null;
      return await live.earnings.payoutAccount();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DriverPayoutAccount?>(
      future: _view,
      builder: (context, snap) {
        final hold = snap.data?.bankHold;
        if (hold == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: PayoutBankHoldLine(hold: hold),
        );
      },
    );
  }
}
