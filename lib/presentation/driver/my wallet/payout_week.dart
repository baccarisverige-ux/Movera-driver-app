import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/payout_breakdown.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_movera_parts.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/large_text.dart';

/// DRIVER-WALLET-PAYOUT-DETAILS (owner 2026-12-14, mockups
/// Rules/mockups/driver-wallet-payouts-2026-12-14 wallet-1..4): one week
/// of "Senaste utbetalningar" (status chip, Körningar och dricks, Övrigt,
/// Movera får, Utbetalas/Utbetalt) and its week detail screen. Every
/// number is the server's (`Payout.breakdown`); the phone adds nothing up.
abstract final class PayoutStyle {
  static const Color page = Color(0xFFFFFFFF);
  static const Color tile = Color(0xFFF4F5F6);
  static const Color text = Color(0xFF1F2933);
  static const Color subtle = Color(0xFF5F6B72);
  static const Color muted = Color(0xFF667178);
  static const Color line = Color(0xFFECEEF0);
  static const Color owe = Color(0xFFB4232C);
  static const Color due = Color(0xFF1E7A46);
  static const Color paidChip = Color(0xFFE7F4EC);

  static TextStyle s(double size, FontWeight w, [Color c = text]) =>
      TextStyle(color: c, fontSize: size, fontWeight: w);

  static Color signColor(Money m) => m.minorUnits < 0
      ? owe
      : m.minorUnits > 0
      ? due
      : text;
}

/// "7 dec – 14 dec": the week's first and last day.
String payoutRange(DriverPayout p) =>
    '${DriverDates.dayMonth(p.periodStart.toLocal())} – '
    '${DriverDates.dayMonth(p.periodEnd.toLocal().subtract(const Duration(seconds: 1)))}';

/// "Väntar · mån 21 dec" / "Utbetald 8 dec".
class PayoutStatusChip extends StatelessWidget {
  const PayoutStatusChip({super.key, required this.payout});

  final DriverPayout payout;

  @override
  Widget build(BuildContext context) {
    final paid = payout.paid;
    final String label;
    if (paid) {
      final at = payout.paidAt?.toLocal();
      label = at == null
          ? tr.walletPayoutPaid
          : tr.payoutChipPaid(DriverDates.dayMonth(at));
    } else {
      final due = payout.payoutDueLocal;
      label = due == null
          ? tr.walletPayoutPending
          : tr.payoutChipPending(DriverDates.weekdayDayMonth(due));
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: paid ? PayoutStyle.paidChip : PayoutStyle.tile,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: PayoutStyle.s(
          11,
          FontWeight.w700,
          paid ? PayoutStyle.due : PayoutStyle.subtle,
        ),
      ),
    );
  }
}

Widget _row(
  String key,
  String label,
  String amount, {
  Color lc = PayoutStyle.muted,
  Color ac = PayoutStyle.text,
  double ls = 12,
  double as = 14,
  FontWeight lw = FontWeight.w600,
}) => Row(
  key: ValueKey<String>(key),
  children: [
    Expanded(child: Text(label, style: PayoutStyle.s(ls, lw, lc))),
    const SizedBox(width: 8),
    Text(amount, style: PayoutStyle.s(as, FontWeight.w900, ac)),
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
                          style: PayoutStyle.s(13.5, FontWeight.w800),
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
                    'wallet-week-rides-tips',
                    tr.payoutRidesAndTips,
                    b.ridesAndTips.formatted,
                  ),
                  // v0.18.263: no longer inside rides and tips.
                  if (b.cleaningFee case final cleaning?) ...[
                    const SizedBox(height: 2),
                    _row(
                      'wallet-week-cleaning',
                      tr.cleaningFeeSentTitle,
                      cleaning.formatted,
                    ),
                  ],
                  if (other != null) ...[
                    const SizedBox(height: 2),
                    _row(
                      'wallet-week-other',
                      tr.payoutOther,
                      signedMoney(other),
                      ac: PayoutStyle.signColor(other),
                    ),
                  ],
                  const SizedBox(height: 2),
                  _row(
                    'wallet-week-movera',
                    tr.walletPayoutMoveraGets,
                    b.moveraGets.formatted,
                  ),
                  const SizedBox(height: 4),
                  _row(
                    'wallet-week-payout',
                    payout.paid ? tr.payoutPaidOut : tr.payoutToBePaid,
                    // driverPayoutDetails.debt: last week's debt taken off.
                    payout.toBePaid.formatted,
                    lc: PayoutStyle.text,
                    lw: FontWeight.w800,
                    ls: 13,
                    as: 15,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 20, color: PayoutStyle.muted),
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
    return Scaffold(
      backgroundColor: PayoutStyle.page,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(context, w, canOlder, canNewer),
            Expanded(child: _body(w)),
          ],
        ),
      ),
    );
  }

  Widget _arrow(String key, IconData icon, bool on, String label, int to) =>
      Semantics(
        label: label,
        button: true,
        child: InkResponse(
          key: ValueKey<String>(key),
          onTap: on ? () => _go(to) : null,
          radius: 22,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(
              icon,
              size: 26,
              color: on ? PayoutStyle.text : PayoutStyle.line,
            ),
          ),
        ),
      );

  /// "30 nov. – 6 déc.": on one line, a little smaller where it does not
  /// fit; from text 1.6 on as many lines as it needs.
  Widget _range(BuildContext context, DriverPayout w) {
    final range = Text(
      payoutRange(w),
      key: const ValueKey<String>('wallet-week-range'),
      style: PayoutStyle.s(17, FontWeight.w800),
    );
    return isLargeText(context)
        ? range
        : FittedBox(fit: BoxFit.scaleDown, child: range);
  }

  /// The week's total: the amount beside its word, from text 1.6 under it.
  Widget _total(BuildContext context, String label, String amount) {
    final word = KeepWordsText(
      label,
      from: 1,
      style: PayoutStyle.s(17, FontWeight.w900),
    );
    final sum = Text(amount, style: PayoutStyle.s(19, FontWeight.w900));
    if (isLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [word, sum],
      );
    }
    return Row(
      children: [
        Expanded(child: word),
        sum,
        const SizedBox(width: 24),
      ],
    );
  }

  Widget _topBar(
    BuildContext context,
    DriverPayout w,
    bool older,
    bool newer,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 18, 8),
    // From text 1.6 the bar grows with the week.
    child: HeightOrMore(
      height: 54,
      child: Row(
        children: [
          Material(
            color: PayoutStyle.page,
            shape: const CircleBorder(
              side: BorderSide(color: PayoutStyle.line),
            ),
            child: InkWell(
              key: const ValueKey<String>('wallet-week-back'),
              onTap: () => popOwned(context),
              customBorder: const CircleBorder(),
              child: Semantics(
                label: tr.back,
                button: true,
                child: SizedBox(
                  height: 48,
                  width: 48,
                  child: Center(
                    child: SvgPicture.asset(
                      AppAssets.solarAltArrowLeft,
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(
                        PayoutStyle.text,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _arrow(
                  'wallet-week-older',
                  Icons.chevron_left,
                  older,
                  tr.payoutPrevWeek,
                  _index + 1,
                ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _range(context, w),
                  ),
                ),
                _arrow(
                  'wallet-week-newer',
                  Icons.chevron_right,
                  newer,
                  tr.payoutNextWeek,
                  _index - 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 42),
        ],
      ),
    ),
  );

  Widget _line(
    String key,
    String label,
    String amount, {
    Color? color,
    Widget? trail,
    bool sub = false,
    String? subtitle,
  }) => Padding(
    key: ValueKey<String>(key),
    padding: EdgeInsets.fromLTRB(sub ? 14 : 0, sub ? 7 : 13, 0, sub ? 7 : 13),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: PayoutStyle.s(
                  sub ? 13 : 14.5,
                  sub ? FontWeight.w600 : FontWeight.w700,
                  sub ? PayoutStyle.subtle : PayoutStyle.text,
                ),
              ),
              if (subtitle != null && subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: PayoutStyle.s(
                    11.5,
                    FontWeight.w600,
                    PayoutStyle.muted,
                  ),
                ),
            ],
          ),
        ),
        Text(
          amount,
          style: PayoutStyle.s(
            sub ? 13.5 : 15,
            sub ? FontWeight.w700 : FontWeight.w800,
            color ?? PayoutStyle.text,
          ),
        ),
        trail ?? const SizedBox(width: 24),
      ],
    ),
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

  Widget _box(Widget child, {EdgeInsets? pad, double r = 24}) => Container(
    width: double.infinity,
    padding: pad ?? const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: PayoutStyle.page,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: PayoutStyle.line),
    ),
    child: child,
  );

  Widget _body(DriverPayout w) {
    // An older payout without the server's lines (no breakdown): the
    // week, its total and its Movera parts, never a crash.
    final b = w.breakdown;
    final other = b?.other;
    final debt = b?.debt;
    const div = Divider(height: 1, color: PayoutStyle.line);
    final String note;
    if (w.paid) {
      final at = w.paidAt?.toLocal();
      note = at == null ? '' : tr.payoutPaidNote(DriverDates.dayMonth(at));
    } else {
      final due = w.payoutDueLocal;
      note = due == null
          ? ''
          : tr.payoutDueNote(
              '${DriverDates.weekdayDayMonth(due)} ${DriverDates.time(due)}',
            );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
      children: [
        Center(
          child: Text(
            tr.payoutTripCount(w.tripCount),
            key: const ValueKey<String>('wallet-week-trips'),
            style: PayoutStyle.s(12, FontWeight.w600, PayoutStyle.muted),
          ),
        ),
        const SizedBox(height: 14),
        _box(
          pad: const EdgeInsets.fromLTRB(16, 4, 12, 4),
          Column(
            children: [
              if (b != null) ...[
                _line('wallet-week-rides', tr.payoutRides, b.rides.formatted),
                div,
                _line('wallet-week-tips', tr.payoutTips, b.tips.formatted),
                div,
                // v0.18.263: the week's cleaning fees, not inside rides.
                if (b.cleaningFee case final cleaning?) ...[
                  _line(
                    'wallet-week-cleaning',
                    tr.cleaningFeeSentTitle,
                    cleaning.formatted,
                  ),
                  div,
                ],
              ],
              if (other != null) ...[
                InkWell(
                  key: const ValueKey<String>('wallet-week-other-toggle'),
                  onTap: w.adjustments.isEmpty
                      ? null
                      : () => setState(() => _open = !_open),
                  child: _line(
                    'wallet-week-other-line',
                    tr.payoutOther,
                    signedMoney(other),
                    color: PayoutStyle.signColor(other),
                    trail: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        _open
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 20,
                        color: PayoutStyle.muted,
                      ),
                    ),
                  ),
                ),
                if (_open && w.adjustments.isNotEmpty)
                  Container(
                    key: const ValueKey<String>('wallet-week-other-list'),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: PayoutStyle.tile,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (final a in w.adjustments)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: _line(
                              'wallet-week-adj-${a.id}',
                              _adjTitle(a),
                              signedMoney(a.amount),
                              color: PayoutStyle.signColor(a.amount),
                              sub: true,
                              subtitle: a.label,
                              trail: const SizedBox.shrink(),
                            ),
                          ),
                      ],
                    ),
                  ),
                div,
              ],
              if (b != null) ...[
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
                div,
              ],
              if (debt != null) ...[
                _line(
                  'wallet-week-debt',
                  _debtLabel(debt),
                  signedMoney(debt.amount),
                ),
                div,
              ],
              Padding(
                key: const ValueKey<String>('wallet-week-total'),
                padding: const EdgeInsets.symmetric(vertical: 15),
                child: _total(
                  context,
                  w.paid ? tr.payoutPaidOut : tr.payoutToBePaid,
                  // driverPayoutDetails.debt: last week's debt taken off.
                  w.toBePaid.formatted,
                ),
              ),
              // movera-contracts #255: the part of the transfer held out
              // and sent later, as the server says it is now.
              if (b?.held case final held?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 13),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      switch (held.state) {
                        PayoutHeldState.held => tr.payoutHeldSentLater(
                          held.amount.formatted,
                        ),
                        PayoutHeldState.sent => tr.payoutSentLater(
                          held.amount.formatted,
                        ),
                      },
                      key: const ValueKey<String>('wallet-week-held'),
                      style: PayoutStyle.s(
                        12.5,
                        FontWeight.w700,
                        PayoutStyle.subtle,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _box(
          r: 20,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr.payoutStatus,
                      style: PayoutStyle.s(13, FontWeight.w700),
                    ),
                  ),
                  PayoutStatusChip(payout: w),
                ],
              ),
              if (b != null) ...[
                const SizedBox(height: 10),
                _row(
                  'wallet-week-movera-fee',
                  tr.payoutMoveraFee,
                  b.moveraGets.formatted,
                ),
              ],
              if (note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  note,
                  key: const ValueKey<String>('wallet-week-note'),
                  style: PayoutStyle.s(
                    11.5,
                    FontWeight.w600,
                    PayoutStyle.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        // v0.18.209 (moveraCredit.payoutParts): each Movera part of the
        // week, as the server sent it, kept next to the breakdown.
        if (w.moveraParts.isNotEmpty) ...[
          const SizedBox(height: 12),
          _box(r: 20, PayoutMoveraParts(parts: w.moveraParts)),
        ],
        const SizedBox(height: 14),
        Text(
          tr.payoutDetailFootnote,
          style: PayoutStyle.s(11.5, FontWeight.w600, PayoutStyle.muted),
        ),
      ],
    );
  }
}
