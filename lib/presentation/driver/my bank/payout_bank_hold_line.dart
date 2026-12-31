import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_money_colours.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';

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
  Widget build(BuildContext context) => _PayoutPauseBox(
    key: const ValueKey<String>('payout-bank-hold'),
    text: tr.payoutPausedBankChange(untilText(hold.until)),
  );
}

/// Movera paused the payouts (`payoutPause`): why, and never a date.
class PayoutPauseLine extends StatelessWidget {
  const PayoutPauseLine({super.key, required this.pause});

  final PayoutPause pause;

  @override
  Widget build(BuildContext context) => _PayoutPauseBox(
    key: const ValueKey<String>('payout-paused'),
    text: switch (pause) {
      // Someone who runs a fleet now never reads whose card money it is.
      PayoutPause.leftFleet when _ownsFleet(context) => tr.payoutPausedByMovera,
      PayoutPause.leftFleet => tr.payoutPausedLeftFleet,
      PayoutPause.byMovera => tr.payoutPausedByMovera,
    },
  );
}

bool _ownsFleet(BuildContext context) {
  final me = DriverRuntimeScope.maybeOf(context)?.account?.account;
  return me != null && (me.isFleetAccount || (me.fleet?.isOwner ?? false));
}

class _PayoutPauseBox extends StatelessWidget {
  const _PayoutPauseBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MoneyColours.of(context).pauseGround,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: MoneyColours.of(context).pauseText,
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
      ),
    );
  }
}

/// "Your card rides are paid to your fleet, {name}." when the profile on
/// the phone says he drives for a fleet that is not his; else null.
String? payoutToFleetText(BuildContext context) {
  final me = DriverRuntimeScope.maybeOf(context)?.account?.account;
  final fleet = me?.fleet;
  if (me == null ||
      fleet == null ||
      _ownsFleet(context) ||
      me.payoutTo == 'self') {
    return null;
  }
  return fleet.name.isEmpty
      ? tr.payoutToFleet
      : tr.payoutToFleetNamed(fleet.name);
}

/// The wallet's line: reads `GET /driver/payout-account` once and shows
/// [PayoutPauseLine] or [PayoutBankHoldLine] only while a pause runs (nothing
/// on an error or without one: the wallet never shows a made-up state). For a
/// fleet's driver: who gets his card money.
class LivePayoutBankHold extends StatefulWidget {
  const LivePayoutBankHold({super.key, this.load, this.next});

  /// The "next payout" strip; not shown while a line above it says that
  /// nothing is paid to him.
  final Widget? next;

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
        final pause = snap.data?.pause;
        final hold = snap.data?.bankHold;
        final fleet = payoutToFleetText(context);
        final next = widget.next;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (fleet != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  fleet,
                  key: const ValueKey<String>('payout-to-fleet'),
                  style: TextStyle(
                    color: MoneyColours.of(context).fleetText,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ),
            if (pause != null || hold != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: pause != null
                    ? PayoutPauseLine(pause: pause)
                    : PayoutBankHoldLine(hold: hold!),
              ),
            if (fleet == null && pause == null && next != null) next,
          ],
        );
      },
    );
  }
}
