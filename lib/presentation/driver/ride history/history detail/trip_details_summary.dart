import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/earnings/cash_balance.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';

/// v0.18.226 P1c (owner 2026-12-16, v5-open): "Sammanställning", one row
/// (total + chevron) that opens. Owner: only passenger paid (with Grundpris
/// / Tillägg indented), Movera's fee (its real commission, as a minus),
/// Dricks and your earnings; the card note, cash received and "you owe /
/// Movera owes" lines inside (Q5). The rows need not add up (owner). A
/// cancel / no-show: Avbokningsavgift, Moveras avgift, Dina intäkter (R7).
class TripDetailsSummaryBlock extends StatefulWidget {
  const TripDetailsSummaryBlock({super.key, required this.details});

  final DriverTripDetails details;

  /// "−27,50 kr"; 0 without a minus ("0,00 kr", R7).
  static String minus(Money m) =>
      m.minorUnits == 0 ? m.formatted : '−${m.formatted}';

  @override
  State<TripDetailsSummaryBlock> createState() =>
      _TripDetailsSummaryBlockState();
}

class _TripDetailsSummaryBlockState extends State<TripDetailsSummaryBlock> {
  static const Color _ink = Color(0xFF1F2933);
  static const Color _muted = Color(0xFF7C868D);
  static const Color _line = Color(0xFFECEEF0);
  bool _open = false;

  DriverTripDetails get _d => widget.details;
  TripDetailsSummary get _s => widget.details.summary;

  Widget _row(
    String label,
    String value, {
    Key? key,
    bool indent = false,
    bool bold = false,
    bool muted = false,
  }) {
    final style = TextStyle(
      color: muted || indent ? _muted : _ink,
      fontSize: indent ? 15 : 16,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final beside = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: style)),
        const SizedBox(width: 12),
        Text(value, style: style),
      ],
    );
    return Padding(
      key: key,
      padding: EdgeInsets.only(left: indent ? 16 : 0, top: 6, bottom: 6),
      // N2's open point 2 (French, 320 wide, text 2.0): "Moveras avgift"'s
      // value ran 11 px out of the card. From large text, when the label's
      // words do not fit beside the value, the value stands under the label
      // (as the Summary line above does); below it the row is as today.
      child: LabelBesideOrUnder(
        beside: beside,
        label: label,
        labelStyle: style,
        besideWidth: textWidth(context, value, style) + 12,
        under: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: KeepWordsText(value, style: style),
        ),
      ),
    );
  }

  List<Widget> _rows() {
    final s = _s;
    final category = _d.categoryText;
    final fee = s.moveraCommission;
    final cancelled = s.passengerPaid == null && s.cancelFee != null;
    return [
      if (cancelled)
        _row(
          tr.tripDetailsCancelFee,
          s.cancelFee!.formatted,
          key: const ValueKey<String>('trip-details-cancel-fee'),
        ),
      if (s.passengerPaid case final paid?) ...[
        _row(
          // Fable 1, 2026-12-22: "Cash" only when all of it was cash (not
          // when the rider's credit paid a part).
          _d.paymentMethod == 'cash' && !s.allInCash
              ? tr.tripDetailsPassengerPaidOnly
              : tr.tripDetailsPassengerPaid(
                  paymentMethodText(_d.paymentMethod),
                ),
          paid.formatted,
          key: const ValueKey<String>('trip-details-passenger-paid'),
        ),
        if (s.base case final base? when base.minorUnits != 0)
          _row(
            tr.tripDetailsBasePrice(category),
            base.formatted,
            key: const ValueKey<String>('trip-details-base'),
            indent: true,
          ),
        if (s.extras case final extras? when extras.minorUnits != 0)
          _row(
            tr.tripDetailsExtras,
            extras.formatted,
            key: const ValueKey<String>('trip-details-extras'),
            indent: true,
          ),
      ],
      if (fee != null)
        _row(
          tr.tripDetailsMoveraFee,
          TripDetailsSummaryBlock.minus(fee),
          key: const ValueKey<String>('trip-details-movera-fee'),
        ),
      // A ride's tip row ("—" when none); never on a cancel / no-show (R7).
      if (!cancelled)
        _row(
          tr.tip,
          s.tip?.formatted ?? '—',
          key: const ValueKey<String>('trip-details-tip'),
          muted: s.tip == null,
        ),
      // Q5: the card note, the cash received and the balance with Movera.
      if (_d.cardNoCollect)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            tr.paidByCardCollectNothing,
            key: const ValueKey<String>('trip-details-card-note'),
            style: const TextStyle(
              color: Color(0xFF1C7C54),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      if (s.cashCollected case final cash?)
        _row(
          tr.cashCollected,
          cash.formatted,
          key: const ValueKey<String>('trip-details-cash'),
        ),
      if (s.owedToMovera case final owed?) ...[
        _row(
          CashBalance.direction(_flip(owed)),
          CashBalance.signed(_flip(owed)),
          key: const ValueKey<String>('trip-details-owed'),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            owed.minorUnits != 0
                ? tr.settledInYourNextPayout
                : tr.cashMatchedYourEarnings,
            key: const ValueKey<String>('trip-details-owed-note'),
            style: const TextStyle(
              color: _muted,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
      const Divider(height: 20, color: _line),
      _row(
        tr.tripDetailsYourEarnings,
        s.earnings.formatted,
        key: const ValueKey<String>('trip-details-earnings-row'),
        bold: true,
      ),
    ];
  }

  /// owedToMovera above 0 = he owes Movera; CashBalance's balance is the
  /// other way round (below 0 = he owes), as today's history row.
  static Money _flip(Money owed) =>
      Money(minorUnits: -owed.minorUnits, currency: owed.currency);

  static const _labelStyle = TextStyle(color: _ink, fontSize: 15.6);
  static const _totalStyle = TextStyle(
    color: _ink,
    fontSize: 15.6,
    fontWeight: FontWeight.w600,
  );

  /// "Summary ……… total ˅". Job 35 (row L-DETAILS-LABEL-BREAKS): from text
  /// 1.6, when a word of the label does not fit beside the total, the label
  /// takes its own line and the total with the arrow goes under it, at the
  /// end; the label never breaks inside a word.
  Widget _summaryLine(BuildContext context, BoxConstraints constraints) {
    final total = Text(
      _s.earnings.formatted,
      key: const ValueKey<String>('trip-details-summary-total'),
      style: _totalStyle,
    );
    final arrow = Icon(
      _open
          ? Icons.keyboard_arrow_up_rounded
          : Icons.keyboard_arrow_down_rounded,
      color: _muted,
    );
    if (isLargeText(context)) {
      final painter = TextPainter(
        text: TextSpan(
          text: _s.earnings.formatted,
          style: DefaultTextStyle.of(context).style.merge(_totalStyle),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final beside = constraints.maxWidth - painter.width - 8 - 24;
      painter.dispose();
      // N2's open point 2 (French, 320, text 3.12): the total alone took
      // more than the line, so there was no room at all beside it.
      if (beside <= 0 ||
          keepWordsScale(context, tr.tripDetailsSummary, _labelStyle, beside) !=
              null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KeepWordsText(tr.tripDetailsSummary, style: _labelStyle),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(child: total),
                const SizedBox(width: 8),
                arrow,
              ],
            ),
          ],
        );
      }
    }
    return Row(
      children: [
        Expanded(child: Text(tr.tripDetailsSummary, style: _labelStyle)),
        total,
        const SizedBox(width: 8),
        arrow,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey<String>('trip-details-summary'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InkWell(
        key: const ValueKey<String>('trip-details-summary-toggle'),
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: LayoutBuilder(builder: _summaryLine),
        ),
      ),
      if (_open) ..._rows(),
    ],
  );
}
