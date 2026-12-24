import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_movera_parts.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// New design P4 (SPEC-BUILD 2026-12-24): an amount at the end of a row of
/// the money pages (wwal7, wall2 9), 15 pt weight 500; from text 1.6 it
/// stands under the words, as the shared row's value does.
class MoveraMoneyRow extends StatelessWidget {
  const MoveraMoneyRow({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.subtitleKey,
    this.subtitleColor,
    this.amount,
    this.amountKey,
    this.amountColor = valueColor,
    this.status,
    this.statusColor,
    this.below,
    this.onTap,
  });

  final String title;
  final MoveraIcon? icon;
  final String? subtitle;
  final Key? subtitleKey;
  final Color? subtitleColor;
  final String? amount;
  final Key? amountKey;
  final Color amountColor;

  /// A word after the amount ("Paid"), in its own colour (wall2 9).
  final String? status;
  final Color? statusColor;

  /// Lines under the words (an older server's two payout lines).
  final Widget? below;
  final VoidCallback? onTap;

  static const valueColor = Color(0xFF4A4D55);

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final money = amount == null
        ? null
        : Text(
            amount!,
            key: amountKey,
            maxLines: 1,
            softWrap: false,
            style: MoveraPageText.style(
              15,
              weight: FontWeight.w500,
              color: amountColor,
            ),
          );
    final word = status == null
        ? null
        : Text(
            status!,
            maxLines: 1,
            softWrap: false,
            style: MoveraPageText.style(
              14.3,
              weight: FontWeight.w500,
              color: statusColor ?? MoveraPageColors.second,
            ),
          );
    final end = [
      ?money,
      if (money != null && word != null) const SizedBox(width: 14),
      ?word,
    ];
    final second = [
      if (subtitle != null)
        KeepWordsText(
          subtitle!,
          textKey: subtitleKey,
          style: MoveraPageText.second.copyWith(color: subtitleColor),
        ),
      ?below,
      if (large && end.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: end,
          ),
        ),
    ];
    return MoveraRow(
      title: title,
      icon: icon,
      subtitleWidget: second.isEmpty
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: second,
            ),
      trailing: large || end.isEmpty
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: end),
      chevron: onTap != null,
      onTap: onTap,
    );
  }
}

/// The amount a week's row shows: what is (or was) sent to his bank as the
/// week card says it ([DriverPayout.toBePaid]); an older server's payout:
/// its amount, or nothing when its two summary lines are shown instead.
String? payoutRowAmount(DriverPayout p) => p.breakdown != null
    ? p.toBePaid.formatted
    : p.summary == null
    ? p.amount.formatted
    : null;

/// A week's dates on its row (wwal7, wall2 9): "14 – 20 Dec" within one
/// month, else as the week card ("30 Nov – 6 Dec").
String payoutRowRange(DriverPayout p) {
  final start = p.periodStart.toLocal();
  final end = p.periodEnd.toLocal().subtract(const Duration(seconds: 1));
  if (start.year != end.year || start.month != end.month) return payoutRange(p);
  final last = DriverDates.dayMonth(end);
  final day = '${end.day}';
  // The month after the day ("20 Dec", "20 déc.", "20 dec."): only then
  // the first day stands alone.
  if (!last.startsWith(day)) return payoutRange(p);
  return '${start.day} – $last';
}

/// "Paid" in green, "Waiting" in amber (today's words).
(String, Color) payoutRowStatus(DriverPayout p) => p.paid
    ? (tr.walletPayoutPaid, MoveraPageColors.green)
    : (tr.walletPayoutPending, MoveraPageColors.amber);

/// The day of the week's payout under its dates: paid on, or due on.
String? payoutRowDay(DriverPayout p) {
  final at = p.paid ? p.paidAt?.toLocal() : p.payoutDueLocal;
  return at == null ? null : DriverDates.dayMonth(at);
}

/// New design P4, picture wall2 9 ("Recent payouts", opened by "See more
/// payouts"): every payout the server already sent in the wallet's
/// `GET /driver/payouts` read, newest first; a week with the server's lines
/// opens its payout page. No other call is made.
class RecentPayoutsScreen extends StatelessWidget {
  const RecentPayoutsScreen({super.key, required this.items});

  final List<DriverPayout> items;

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.recentPayouts,
      children: [
        if (items.isEmpty)
          MoveraNotice(tr.walletLiveNoPayouts)
        else
          MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              for (final (index, payout) in items.indexed)
                _week(context, index, payout),
            ],
          ),
      ],
    );
  }

  Widget _week(BuildContext context, int index, DriverPayout payout) {
    final (word, color) = payoutRowStatus(payout);
    final summary = payout.summary;
    return Column(
      key: ValueKey<String>(
        'payouts-week-${payout.periodStart.toUtc().toIso8601String()}',
      ),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoveraMoneyRow(
          title: payoutRowRange(payout),
          subtitle: payoutRowDay(payout),
          amount: payoutRowAmount(payout),
          amountKey: const ValueKey<String>('wallet-week-payout'),
          amountColor: MoveraPageColors.ink,
          status: word,
          statusColor: color,
          below: payout.breakdown == null && summary != null
              ? PayoutSummaryLines(summary: summary)
              : null,
          onTap: payout.breakdown == null
              ? null
              : () => pushSingle(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PayoutWeekScreen(weeks: items, index: index),
                  ),
                ),
        ),
        // v0.18.209 (moveraCredit.payoutParts): the week's per-trip Movera
        // parts stay listed, as the server sent them.
        if (payout.moveraParts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(15.64, 0, 15.64, 10),
            child: PayoutMoveraParts(parts: payout.moveraParts),
          ),
      ],
    );
  }
}

/// The payout's two lines (owner 2026-11-14 "U show how much driver get and
/// how much movera get thats all no details"): amounts only, never a %.
class PayoutSummaryLines extends StatelessWidget {
  const PayoutSummaryLines({super.key, required this.summary});

  final PayoutSummary summary;

  Widget _line(String key, String label, Money amount) => Row(
    key: ValueKey<String>(key),
    children: [
      Expanded(child: Text(label, style: MoveraPageText.second)),
      const SizedBox(width: 8),
      Text(
        amount.formatted,
        style: MoveraPageText.style(13, weight: FontWeight.w500),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      _line(
        'wallet-payout-driver-gets',
        tr.walletPayoutDriverGets,
        summary.driverGets,
      ),
      const SizedBox(height: 2),
      _line(
        'wallet-payout-movera-gets',
        tr.walletPayoutMoveraGets,
        summary.moveraGets,
      ),
    ],
  );
}
