import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/payout_breakdown.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_movera_parts.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_money_colours.dart';
import 'package:movera/widgets/movera_page.dart';

/// DRIVER-WALLET-PAYOUT-DETAILS (owner 2026-12-14, mockups
/// Rules/mockups/driver-wallet-payouts-2026-12-14 wallet-1..4): one week
/// of "Senaste utbetalningar" (status chip, Körningar och dricks, Övrigt,
/// Movera får, Utbetalas/Utbetalt) and its week detail screen. Every
/// number is the server's (`Payout.breakdown`); the phone adds nothing up.
/// Dark mode G4: the colours are MoneyColours (payoutText, payoutTile …).
abstract final class PayoutStyle {
  static TextStyle s(double size, FontWeight w, Color c) =>
      TextStyle(color: c, fontSize: size, fontWeight: w);

  static Color signColor(Money m, MoneyColours c) => m.minorUnits < 0
      ? c.owe
      : m.minorUnits > 0
      ? c.due
      : c.payoutText;
}

/// "7 dec – 14 dec": the week's first and last day.
String payoutRange(DriverPayout p) =>
    '${DriverDates.dayMonth(p.periodStart.toLocal())} – '
    '${DriverDates.dayMonth(p.periodEnd.toLocal().subtract(const Duration(seconds: 1)))}';

/// "Väntar · mån 21 dec" / "Utbetald 8 dec": a week's status words.
String payoutStatusLabel(DriverPayout payout) {
  if (payout.paid) {
    final at = payout.paidAt?.toLocal();
    return at == null
        ? tr.walletPayoutPaid
        : tr.payoutChipPaid(DriverDates.dayMonth(at));
  }
  final due = payout.payoutDueLocal;
  return due == null
      ? tr.walletPayoutPending
      : tr.payoutChipPending(DriverDates.weekdayDayMonth(due));
}

/// "Väntar · mån 21 dec" / "Utbetald 8 dec".
class PayoutStatusChip extends StatelessWidget {
  const PayoutStatusChip({super.key, required this.payout});

  final DriverPayout payout;

  @override
  Widget build(BuildContext context) {
    final paid = payout.paid;
    final label = payoutStatusLabel(payout);
    final c = MoneyColours.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: paid ? c.paidChip : c.payoutTile,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: PayoutStyle.s(
          11,
          FontWeight.w700,
          paid ? c.paidChipText : c.payoutSubtle,
        ),
      ),
    );
  }
}

Widget _row(
  MoneyColours c,
  String key,
  String label,
  String amount, {
  Color? lc,
  Color? ac,
  double ls = 12,
  double as = 14,
  FontWeight lw = FontWeight.w600,
}) => Row(
  key: ValueKey<String>(key),
  children: [
    Expanded(
      child: Text(label, style: PayoutStyle.s(ls, lw, lc ?? c.payoutMuted)),
    ),
    const SizedBox(width: 8),
    Text(amount, style: PayoutStyle.s(as, FontWeight.w900, ac ?? c.payoutText)),
  ],
);

/// One week in "Senaste utbetalningar" (mockup wallet-1). Tap opens the
/// week detail.
class PayoutWeekCard extends StatelessWidget {
  const PayoutWeekCard({super.key, required this.payout, required this.onTap});

  final DriverPayout payout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = payout.breakdown!;
    final other = b.other;
    final c = MoneyColours.of(context);
    return InkWell(
      key: ValueKey<String>(
        'wallet-week-${payout.periodStart.toUtc().toIso8601String()}',
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          payoutRange(payout),
                          style: PayoutStyle.s(
                            13.5,
                            FontWeight.w800,
                            c.payoutText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // A long chip (fr "En attente · lun. 21 déc.") wraps
                      // inside its own box, never past the card.
                      Flexible(child: PayoutStatusChip(payout: payout)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _row(
                    c,
                    'wallet-week-rides-tips',
                    tr.payoutRidesAndTips,
                    b.ridesAndTips.formatted,
                  ),
                  // v0.18.263: no longer inside rides and tips.
                  if (b.cleaningFee case final cleaning?) ...[
                    const SizedBox(height: 2),
                    _row(
                      c,
                      'wallet-week-cleaning',
                      tr.cleaningFeeSentTitle,
                      cleaning.formatted,
                    ),
                  ],
                  if (other != null) ...[
                    const SizedBox(height: 2),
                    _row(
                      c,
                      'wallet-week-other',
                      tr.payoutOther,
                      signedMoney(other),
                      ac: PayoutStyle.signColor(other, c),
                    ),
                  ],
                  const SizedBox(height: 2),
                  _row(
                    c,
                    'wallet-week-movera',
                    tr.walletPayoutMoveraGets,
                    b.moveraGets.formatted,
                  ),
                  const SizedBox(height: 4),
                  _row(
                    c,
                    'wallet-week-payout',
                    payout.paid ? tr.payoutPaidOut : tr.payoutToBePaid,
                    // driverPayoutDetails.debt: last week's debt taken off.
                    payout.toBePaid.formatted,
                    lc: c.payoutText,
                    lw: FontWeight.w800,
                    ls: 13,
                    as: 15,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 20, color: c.payoutMuted),
          ],
        ),
      ),
    );
  }
}

/// The week detail (mockups wallet-2..4): ‹ week ›, trip count, the lines,
/// Övrigt expandable, bold Utbetalas, the status card. [weeks] is the list
/// newest first; ‹ goes to the older week, › to the newer one.
class PayoutWeekScreen extends StatefulWidget {
  const PayoutWeekScreen({super.key, required this.weeks, required this.index});

  final List<DriverPayout> weeks;
  final int index;

  @override
  State<PayoutWeekScreen> createState() => _PayoutWeekScreenState();
}

class _PayoutWeekScreenState extends State<PayoutWeekScreen> {
  late int _index = widget.index;
  bool _open = false;

  /// The fresh week from `GET /driver/payouts/week`, by index.
  final Map<int, DriverPayout> _fresh = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final live = LiveDriverServices.instance;
    if (live == null) return;
    final i = _index;
    try {
      final listed = widget.weeks[i];
      // Contract weekRead: the week's own currency picks its payout.
      final week = await live.earnings.payoutWeek(
        listed.periodStart,
        currency: listed.amount.currency,
      );
      if (!mounted || week == null || week.breakdown == null) return;
      setState(() => _fresh[i] = week);
    } on Object {
      // Kept: the list's copy of the week is shown.
    }
  }

  void _go(int to) {
    if (to < 0 || to >= widget.weeks.length) return;
    setState(() {
      _index = to;
      _open = false;
    });
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final w = _fresh[_index] ?? widget.weeks[_index];
    final canOlder = _index + 1 < widget.weeks.length;
    final canNewer = _index > 0;
    return MoveraPage(
      title: tr.walletPayoutWeekTitle,
      onBack: () => popOwned(context),
      // wall2 10 has its own room: 2 pt under the header, 16 pt between
      // the bands.
      body: ListView(
        padding: EdgeInsets.only(
          top: 2.3,
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _weekBand(context, w, canOlder, canNewer),
          const SizedBox(height: 16.3),
          _hero(w),
          const SizedBox(height: 16.3),
          ..._body(w),
        ],
      ),
    );
  }

  /// ‹ "7 Dec – 13 Dec" › (wall2 10): the week and its neighbours.
  Widget _weekBand(
    BuildContext context,
    DriverPayout w,
    bool older,
    bool newer,
  ) => MoveraBand(
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42.4),
        child: Row(
          children: [
            _arrow(
              'wallet-week-older',
              MoveraStroke.back,
              older,
              tr.payoutPrevWeek,
              _index + 1,
            ),
            Expanded(
              child: KeepWordsText(
                payoutRange(w),
                textKey: const ValueKey<String>('wallet-week-range'),
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  15.6,
                  weight: FontWeight.w600,
                  line: 20.2,
                  color: MoveraTokens.of(context).text,
                ),
              ),
            ),
            _arrow(
              'wallet-week-newer',
              MoveraStroke.chevron,
              newer,
              tr.payoutNextWeek,
              _index - 1,
            ),
          ],
        ),
      ),
    ],
  );

  Widget _arrow(
    String key,
    MoveraStroke stroke,
    bool on,
    String label,
    int to,
  ) => Semantics(
    label: label,
    button: true,
    enabled: on,
    child: InkResponse(
      key: ValueKey<String>(key),
      onTap: on ? () => _go(to) : null,
      radius: 22,
      child: SizedBox(
        width: 48,
        height: 44,
        child: Center(
          child: MoveraStrokeIcon(
            stroke,
            size: 15,
            color: on
                ? MoveraTokens.of(context).label
                : MoveraTokens.of(context).chevron,
          ),
        ),
      ),
    ),
  );

  /// The week's payout: its word, the amount and when it reaches the bank.
  Widget _hero(DriverPayout w) {
    final note = _note(w);
    return MoveraBand(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16.3, 19.6, 16.3, 19.6),
          child: Column(
            children: [
              KeepWordsText(
                w.paid ? tr.payoutPaidOut : tr.payoutToBePaid,
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  15,
                  line: 19.6,
                  color: MoveraTokens.of(context).textSecond,
                ),
              ),
              KeepWordsText(
                w.toBePaid.formatted,
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  32.6,
                  weight: FontWeight.w700,
                  line: 40,
                  spacing: -.7,
                  color: MoveraTokens.of(context).text,
                ),
              ),
              if (note.isNotEmpty)
                KeepWordsText(
                  note,
                  textKey: const ValueKey<String>('wallet-week-note'),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    13.7,
                    line: 18.2,
                    color: MoveraTokens.of(context).textSecond,
                  ),
                ),
              // An older payout without the server's lines: its trips here.
              if (w.breakdown == null)
                KeepWordsText(
                  tr.payoutTripCount(w.tripCount),
                  textKey: const ValueKey<String>('wallet-week-trips'),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.second.copyWith(
                    color: MoveraTokens.of(context).textSecond,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _note(DriverPayout w) {
    if (w.paid) {
      final at = w.paidAt?.toLocal();
      return at == null ? '' : tr.payoutPaidNote(DriverDates.dayMonth(at));
    }
    final due = w.payoutDueLocal;
    return due == null
        ? ''
        : tr.payoutDueNote(
            '${DriverDates.weekdayDayMonth(due)} ${DriverDates.time(due)}',
          );
  }

  Color _sign(Money m) {
    final c = MoveraTokens.of(context);
    return m.minorUnits < 0
        ? c.moneyMinus
        : m.minorUnits > 0
        ? c.moneyPlus
        : c.text;
  }

  Widget _line(
    String key,
    String label,
    String amount, {
    Color? color,
    String? second,
  }) => MoveraValueRow(
    key: ValueKey<String>(key),
    label: label,
    value: amount,
    valueColor: color ?? MoveraTokens.of(context).text,
    second: second,
  );

  String _adjTitle(PayoutAdjustment a) {
    final type = switch (a.type) {
      PayoutAdjustmentType.dispute => tr.payoutAdjDispute,
      PayoutAdjustmentType.bonus => tr.payoutAdjBonus,
      PayoutAdjustmentType.correction => tr.payoutAdjCorrection,
    };
    final date = a.tripDate;
    return date == null
        ? type
        : '$type, ${tr.payoutAdjTrip(DriverDates.dayMonth(date.toLocal()))}';
  }

  String _debtLabel(PayoutDebt d) => switch (d.state) {
    PayoutDebtState.settled => tr.payoutDebtSettled,
    PayoutDebtState.carried => tr.payoutDebtCarried,
    PayoutDebtState.fromLastWeek => tr.payoutDebtFromLastWeek,
  };

  List<Widget> _body(DriverPayout w) {
    // An older payout without the server's lines (no breakdown): the
    // week, its total and its Movera parts, never a crash.
    final b = w.breakdown;
    final other = b?.other;
    final debt = b?.debt;
    return [
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          if (b != null) ...[
            MoveraValueRow(
              key: const ValueKey<String>('wallet-week-rides'),
              label: tr.payoutRides,
              value: b.rides.formatted,
              second: tr.payoutTripCount(w.tripCount),
              secondKey: const ValueKey<String>('wallet-week-trips'),
            ),
            _line('wallet-week-tips', tr.payoutTips, b.tips.formatted),
            // v0.18.263: the week's cleaning fees, not inside rides.
            if (b.cleaningFee case final cleaning?)
              _line(
                'wallet-week-cleaning',
                tr.cleaningFeeSentTitle,
                cleaning.formatted,
              ),
          ],
          if (other != null)
            InkWell(
              key: const ValueKey<String>('wallet-week-other-toggle'),
              onTap: w.adjustments.isEmpty
                  ? null
                  : () => setState(() => _open = !_open),
              child: MoveraValueRow(
                key: const ValueKey<String>('wallet-week-other-line'),
                label: tr.payoutOther,
                valueWidget: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: KeepWordsText(
                        signedMoney(other),
                        style: MoveraPageText.style(
                          15,
                          line: 19.6,
                          weight: FontWeight.w600,
                          color: _sign(other),
                        ),
                      ),
                    ),
                    if (w.adjustments.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          _open
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 20,
                          color: MoveraTokens.of(context).chevron,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (other != null && _open && w.adjustments.isNotEmpty)
            Column(
              key: const ValueKey<String>('wallet-week-other-list'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final a in w.adjustments)
                  Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: MoveraValueRow(
                      key: ValueKey<String>('wallet-week-adj-${a.id}'),
                      label: _adjTitle(a),
                      second: a.label.isEmpty ? null : a.label,
                      value: signedMoney(a.amount),
                      valueColor: _sign(a.amount),
                      strong: false,
                    ),
                  ),
              ],
            ),
          if (b != null)
            _line(
              'wallet-week-cash',
              tr.payoutCashReceived,
              b.cashReceived.minorUnits == 0
                  ? b.cashReceived.formatted
                  : Money(
                      minorUnits: -b.cashReceived.minorUnits.abs(),
                      currency: b.cashReceived.currency,
                    ).formatted,
            ),
          if (debt != null)
            _line(
              'wallet-week-debt',
              _debtLabel(debt),
              signedMoney(debt.amount),
            ),
          // driverPayoutDetails.debt: last week's debt taken off.
          _line(
            'wallet-week-total',
            w.paid ? tr.payoutPaidOut : tr.payoutToBePaid,
            w.toBePaid.formatted,
          ),
          // movera-contracts #255: the part of the transfer held out
          // and sent later, as the server says it is now.
          if (b?.held case final held?)
            Padding(
              padding: const EdgeInsets.fromLTRB(15.64, 0, 15.64, 9.8),
              child: KeepWordsText(
                switch (held.state) {
                  PayoutHeldState.held => tr.payoutHeldSentLater(
                    held.amount.formatted,
                  ),
                  PayoutHeldState.sent => tr.payoutSentLater(
                    held.amount.formatted,
                  ),
                },
                textKey: const ValueKey<String>('wallet-week-held'),
                style: MoveraPageText.second.copyWith(
                  color: MoveraTokens.of(context).textSecond,
                ),
              ),
            ),
        ],
      ),
      // The status and Movera's part of the week: as today, outside the
      // sum above (the rides are already what the driver gets).
      const SizedBox(height: 16.3),
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          MoveraValueRow(
            label: tr.payoutStatus,
            valueWidget: MoveraStatusText(
              payoutStatusLabel(w),
              w.paid ? MoveraStatus.good : MoveraStatus.waiting,
            ),
          ),
          if (b != null)
            _line(
              'wallet-week-movera-fee',
              tr.payoutMoveraFee,
              b.moveraGets.formatted,
            ),
        ],
      ),
      // v0.18.209 (moveraCredit.payoutParts): each Movera part of the
      // week, as the server sent it, kept next to the breakdown.
      if (w.moveraParts.isNotEmpty) ...[
        const SizedBox(height: 16.3),
        MoveraBand(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(15.64, 9.8, 15.64, 9.8),
              child: PayoutMoveraParts(parts: w.moveraParts),
            ),
          ],
        ),
      ],
      const SizedBox(height: 13),
      MoveraNotice(tr.payoutDetailFootnote),
    ];
  }
}
