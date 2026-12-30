import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20bank/bank_details_page.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_movera_parts.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_money_colours.dart';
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
    this.amountColor,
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

  /// Null: [MoneyColours.moneyRowValue].
  final Color? amountColor;

  /// A word after the amount ("Paid"), in its own colour (wall2 9).
  final String? status;
  final Color? statusColor;

  /// Lines under the words (an older server's two payout lines).
  final Widget? below;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = MoveraTokens.of(context);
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
              color: amountColor ?? MoneyColours.of(context).moneyRowValue,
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
              color: statusColor ?? c.textSecond,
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
          style: MoveraPageText.second.copyWith(
            color: subtitleColor ?? c.textSecond,
          ),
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
/// [c]: the theme's tokens (light when not given).
(String, Color) payoutRowStatus(
  DriverPayout p, [
  MoveraTokens c = MoveraTokens.light,
]) => p.paid
    ? (tr.walletPayoutPaid, c.moneyPlus)
    : (tr.walletPayoutPending, c.warning);

/// The day of the week's payout under its dates: paid on, or due on.
String? payoutRowDay(DriverPayout p) {
  final at = p.paid ? p.paidAt?.toLocal() : p.payoutDueLocal;
  return at == null ? null : DriverDates.dayMonth(at);
}

/// New design P4, picture wall2 9 ("Recent payouts", opened by "See more
/// payouts"): the payouts, newest first; a week with the server's lines
/// opens its payout page. It starts with the page the wallet has read
/// ([items]); the end of the list reads the older pages, from [nextCursor]
/// on, one at a time.
class RecentPayoutsScreen extends StatefulWidget {
  const RecentPayoutsScreen({
    super.key,
    required this.items,
    this.nextCursor,
    this.paidOnly = false,
  });

  final List<DriverPayout> items;

  /// [DriverPayoutPage.nextCursor] of the wallet's page; null: no older one.
  final String? nextCursor;

  /// His typed bank is approved (picture driver-bank-11, screen 6): the
  /// waiting weeks stand on My bank, so only the paid ones are here.
  final bool paidOnly;

  @override
  State<RecentPayoutsScreen> createState() => _RecentPayoutsScreenState();
}

class _RecentPayoutsScreenState extends State<RecentPayoutsScreen> {
  /// So near the end (about one row) the older page is read.
  static const _nearEnd = 60.0;

  final _scroll = ScrollController();
  late List<DriverPayout> _items = widget.items;
  late String? _cursor = widget.nextCursor;

  /// The cursors already read: no page is read twice.
  final _read = <String>{};
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_atEnd);
    _afterLayout();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// A list that ends on the screen has nothing to scroll: looked at after
  /// each layout that can change it.
  void _afterLayout() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _atEnd();
  });

  void _atEnd() {
    if (_cursor == null || _loading || _failed || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter <= _nearEnd) unawaited(_older());
  }

  static (DateTime, String) _weekOf(DriverPayout p) =>
      (p.periodStart.toUtc(), p.amount.currency);

  Future<void> _older() async {
    final cursor = _cursor;
    final live = LiveDriverServices.instance;
    if (cursor == null || live == null || _loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await live.earnings.payoutPage(cursor: cursor);
      if (!mounted) return;
      _read.add(cursor);
      final shown = {for (final p in _items) _weekOf(p)};
      setState(() {
        _loading = false;
        // A new list: an open week page keeps the one it was given.
        _items = [
          ..._items,
          for (final p in page.items)
            if (shown.add(_weekOf(p))) p,
        ];
        _cursor = _read.contains(page.nextCursor) ? null : page.nextCursor;
      });
      _afterLayout();
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      // The phone was turned or the text size changed.
      onNotification: (_) {
        _afterLayout();
        return false;
      },
      child: widget.paidOnly
          ? _paidPage(context)
          : MoveraPage(
              title: tr.recentPayouts,
              controller: _scroll,
              children: [
                if (_items.isEmpty && _cursor == null)
                  MoveraNotice(tr.walletLiveNoPayouts)
                else
                  MoveraBand(
                    separator: MoveraSeparator.text,
                    children: [
                      for (final (index, payout) in _items.indexed)
                        _week(context, index, payout),
                      if (_loading) const MoveraLoadingLine(),
                      if (_failed)
                        MoveraRow(
                          title: tr.walletLiveUnavailable,
                          trailing: MoveraTextButton(
                            key: const ValueKey<String>('payouts-older-retry'),
                            label: tr.retry,
                            onTap: () => unawaited(_older()),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }

  /// The paid weeks as the owner's picture shows them; a tap still opens the
  /// week's page.
  Widget _paidPage(BuildContext context) {
    final paid = [
      for (final p in _items)
        if (p.paid) p,
    ];
    return MoveraPage(
      title: tr.recentPayouts,
      controller: _scroll,
      white: true,
      flat: true,
      closeButton: false,
      children: [
        if (paid.isEmpty && _cursor == null)
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: MoveraNotice(tr.walletLiveNoPayouts),
          ),
        const SizedBox(height: 4),
        for (final (index, payout) in paid.indexed)
          InkWell(
            key: ValueKey<String>(
              'payouts-week-${payout.periodStart.toUtc().toIso8601String()}',
            ),
            onTap: payout.breakdown == null
                ? null
                : () => pushSingle(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PayoutWeekScreen(weeks: paid, index: index),
                    ),
                  ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: BankDetailsPage.side,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BankWeekRow(
                    week: payout,
                    line: switch (payout.paidAt?.toLocal()) {
                      final at? => tr.payoutChipPaid(DriverDates.dayMonth(at)),
                      null => null,
                    },
                  ),
                  if (payout.moveraParts.isNotEmpty)
                    PayoutMoveraParts(parts: payout.moveraParts),
                  SizedBox(
                    height: 1,
                    child: ColoredBox(color: MoveraTokens.of(context).thinLine),
                  ),
                ],
              ),
            ),
          ),
        if (_loading) const MoveraLoadingLine(),
        if (_failed)
          MoveraRow(
            title: tr.walletLiveUnavailable,
            trailing: MoveraTextButton(
              key: const ValueKey<String>('payouts-older-retry'),
              label: tr.retry,
              onTap: () => unawaited(_older()),
            ),
          ),
      ],
    );
  }

  Widget _week(BuildContext context, int index, DriverPayout payout) {
    final (word, color) = payoutRowStatus(payout, MoveraTokens.of(context));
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
          amountColor: MoveraTokens.of(context).text,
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
                        PayoutWeekScreen(weeks: _items, index: index),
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

  Widget _line(BuildContext context, String key, String label, Money amount) {
    final c = MoveraTokens.of(context);
    return Row(
      key: ValueKey<String>(key),
      children: [
        Expanded(
          child: Text(
            label,
            style: MoveraPageText.second.copyWith(color: c.textSecond),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amount.formatted,
          style: MoveraPageText.style(
            13,
            weight: FontWeight.w500,
            color: c.text,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      _line(
        context,
        'wallet-payout-driver-gets',
        tr.walletPayoutDriverGets,
        summary.driverGets,
      ),
      const SizedBox(height: 2),
      _line(
        context,
        'wallet-payout-movera-gets',
        tr.walletPayoutMoveraGets,
        summary.moveraGets,
      ),
    ],
  );
}
