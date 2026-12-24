import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

/// Rule 21 (P4, wwal7): the wallet's next-payout card in the OLD look, as
/// it stood before the new design. The new Wallet page shows the next
/// payout under the car instead and no longer uses this card; it is kept,
/// not deleted, until the owner decides (named in the 3A report).
class WalletOldNextPayoutCard extends StatelessWidget {
  const WalletOldNextPayoutCard({super.key, this.next});

  /// The next payout as the payout zone's wall clock; null → the old
  /// "no automatic payout" line.
  final DateTime? next;

  static const Color _white = Color(0xFFFFFFFF);
  static const Color _tile = Color(0xFFF4F5F6);
  static const Color _text = Color(0xFF1F2933);
  static const Color _subtle = Color(0xFF5F6B72);
  static const Color _muted = Color(0xFF667178);
  static const Color _line = Color(0xFFECEEF0);

  static Widget _solarIcon(String asset) => SvgPicture.asset(
    asset,
    width: 20,
    height: 20,
    colorFilter: const ColorFilter.mode(_text, BlendMode.srcIn),
  );

  /// [next] (job A5, contract v0.18.94 `nextPayoutLocal`): the next payout
  /// as the payout zone's wall clock → "Next payout: Mon 08:00" and its
  /// date; null → the old "no automatic payout" line.
  @override
  Widget build(BuildContext context) {
    final next = this.next;
    // Large text (release evidence b8bd860, F3): the "not set" chip moves
    // under the texts so the subtitle keeps the width of the strip, and
    // the strip's scale is capped so its longest word ("Utbetalningsdatum")
    // still fits one line instead of being split inside the word.
    final large = MediaQuery.textScalerOf(context).scale(14) > 20;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Text(
        tr.notSet,
        style: TextStyle(
          color: _subtle,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _tile,
                borderRadius: BorderRadius.circular(13),
              ),
              child: _solarIcon(AppAssets.solarRefresh),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    next == null
                        ? tr.noAutomaticPayout
                        : tr.walletNextPayout(DriverDates.weekdayTime(next)),
                    key: next == null
                        ? null
                        : const ValueKey<String>('wallet-next-payout'),
                    style: TextStyle(
                      color: _text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    next == null
                        ? tr.payoutDateIsNotAvailable
                        : DriverDates.dayMonthYear(next),
                    style: TextStyle(
                      color: _muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (large && next == null) ...[
                    const SizedBox(height: 8),
                    chip,
                  ],
                ],
              ),
            ),
            if (!large && next == null) chip,
          ],
        ),
      ),
    );
  }
}
