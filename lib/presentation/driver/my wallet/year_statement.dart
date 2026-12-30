import 'package:flutter/material.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:share_plus/share_plus.dart';

/// v0.18.153 P29 (contract.json#driverIncomeYear; owner 2026-11-21 "Don't
/// only save ! Execute ! ... everywhere" + "yearly but with monthly details
/// ... monthly and daily ... even all trip per day"; EU DAC7): Earnings ›
/// Year statement. Year → months → days → trips, with the server's totals
/// (the same row Movera's accountant reports). Share sends a plain text.
class YearStatementScreen extends StatefulWidget {
  const YearStatementScreen({super.key, this.source, this.now});

  /// Test seam: the statement reader (default: the live services').
  final LiveIncomeStatement? source;
  final DateTime? now;

  @override
  State<YearStatementScreen> createState() => _YearStatementScreenState();
}

/// The line for a failed read: the server's too-big answer has its own
/// text (contract driverIncomeYear.texts.tooBig), anything else the
/// generic one.
String yearStatementError(Object? error) =>
    error is ApiError && error.reason == 'income_detail_too_big'
    ? tr.yearStatementTooBig
    : tr.yearStatementUnavailable;

/// The totals' lines (Rules plan/LANE-B-JOB1-STEPS-S2.md D-4): v0.18.209
/// `moveraCredit.dac7` puts Movera's part of the fares ("Movera promotion",
/// `moveraCredit.texts.line`; never a bonus) right under Earnings, which
/// already holds it; absent (an older server), today's lines. Fares and
/// commission stay the server's numbers on the full fare.
List<String> yearStatementTotalLines(IncomeTotals t) => [
  tr.yearStatementRides(t.rides),
  '${tr.yearStatementEarnings}: ${t.netEarnings.formatted}',
  if (t.moveraCredit case final credit?)
    '${tr.creditPromotionLine}: ${credit.formatted}',
  // v0.18.263 cleaningClaims.payoutViews: also inside Earnings.
  if (t.cleaningFees case final cleaning?)
    '${tr.cleaningFeeSentTitle}: ${cleaning.formatted}',
  '${tr.yearStatementFares}: ${t.grossFares.formatted}',
  '${tr.yearStatementCommission}: ${t.moveraCommission.formatted}',
  '${tr.yearStatementTips}: ${t.tips.formatted}',
  '${tr.yearStatementBonuses}: ${t.bonuses.formatted}',
  '${tr.yearStatementCash}: ${t.cash.formatted}',
  '${tr.yearStatementPaidOut}: ${t.paidOut.formatted}',
];

/// A trip line's label (existing texts only): a payout is "Paid out by
/// Movera"; a credit says what it holds (tip, bonus, a change by Movera);
/// a trip line names its trip.
String tripLineLabel(IncomeTripLine t) {
  if (t.lineKind == 'payout') return tr.yearStatementPaidOut;
  if (t.lineKind == 'credit') {
    final x = t.totals;
    if (x.tips.minorUnits != 0) return tr.yearStatementTips;
    if (x.bonuses.minorUnits != 0) {
      return t.tripId == null
          ? tr.yearStatementBonusLine
          : tr.yearStatementBonuses;
    }
    if ((x.adjustments?.minorUnits ?? 0) != 0) return tr.g8LineAdjustment;
    if ((x.cleaningFees?.minorUnits ?? 0) != 0) return tr.cleaningFeeSentTitle;
    return tr.yearStatementEarnings;
  }
  return t.tripId ?? tr.yearStatementBonusLine;
}

/// v0.18.209 (`moveraCredit.labels`): a trip line with a Movera promotion
/// says so in full, "Promotion paid by Movera on behalf of the rider, part
/// of the fare for trip X: amount" (`texts.ledgerLine`); null without one.
String? tripLineCreditNote(IncomeTripLine t) {
  final credit = t.totals.moveraCredit;
  final trip = t.tripId;
  if (credit == null || credit.minorUnits == 0) return null;
  return trip == null
      ? '${tr.creditPromotionLine}: ${credit.formatted}'
      : '${tr.creditLedgerLine(trip)}: ${credit.formatted}';
}

/// The amount a line shows: what Movera paid out for a payout line, else
/// the line's earnings.
Money tripLineAmount(IncomeTripLine t) =>
    t.lineKind == 'payout' ? t.totals.paidOut : t.totals.netEarnings;

class _YearStatementScreenState extends State<YearStatementScreen> {
  late final DateTime _now = widget.now ?? DateTime.now();
  late int _year = _now.year - 1 < 2020 ? 2020 : _now.year - 1;
  late Future<IncomeStatement> _statement = _load();
  final Map<String, Future<IncomeStatement>> _trips = {};

  /// The days opened, each in its own row: only their month's trips are read
  /// (one read per month, when a day of it is opened).
  final Set<(String payeeId, String currency, String day)> _openDays = {};

  LiveIncomeStatement get _source =>
      widget.source ?? LiveDriverServices.instance!.incomeStatement;

  Future<IncomeStatement> _load() => _source.load(year: _year, detail: 'day');

  Future<IncomeStatement> _tripsOf(String month) => _trips.putIfAbsent(
    month,
    () => _source.load(year: _year, detail: 'trips', month: month),
  );

  void _pickYear(int year) => setState(() {
    _year = year;
    _trips.clear();
    _openDays.clear();
    _statement = _load();
  });

  static String _shareText(IncomeStatement s) {
    final lines = <String>[tr.yearStatementReported(s.year)];
    for (final row in s.rows) {
      lines.add('');
      lines.add(row.ownPartOnly ? tr.yearStatementOwnPart(row.name) : row.name);
      if (row.orgNumber != null) lines.add(row.orgNumber!);
      lines.addAll(_totalLines(row.totals));
      for (final m in row.months) {
        lines.add(
          '${m.month}: ${tr.yearStatementEarnings} ${m.totals.netEarnings.formatted} · ${tr.yearStatementRides(m.totals.rides)}',
        );
      }
    }
    return lines.join('\n');
  }

  static List<String> _totalLines(IncomeTotals t) => yearStatementTotalLines(t);

  @override
  Widget build(BuildContext context) => FutureBuilder<IncomeStatement>(
    future: _statement,
    builder: (context, snap) => MoveraPage(
      title: tr.yearStatementTitle,
      onBack: () => popOwned(context),
      // wall2 11 has its own room: 2 pt under the header, 16 pt between
      // the bands.
      body: ListView(
        padding: EdgeInsets.only(
          top: 2.3,
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _yearBand(),
          ..._content(snap),
          const SizedBox(height: 20.5),
          MoveraInset(
            child: MoveraButton(
              key: const ValueKey<String>('year-statement-share'),
              label: tr.yearStatementShare,
              onTap: snap.hasData && snap.data!.rows.isNotEmpty
                  ? () => SharePlus.instance.share(
                      ShareParams(text: _shareText(snap.data!)),
                    )
                  : null,
            ),
          ),
        ],
      ),
    ),
  );

  /// ‹ 2026 ›: the years the menu offered (2020 to this year).
  Widget _yearBand() => MoveraBand(
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42.4),
        child: Row(
          children: [
            _arrow(
              'year-statement-older',
              MoveraStroke.back,
              _year - 1,
              _year > 2020,
            ),
            Expanded(
              child: Semantics(
                label: tr.yearStatementYear,
                child: KeepWordsText(
                  '$_year',
                  textKey: const ValueKey<String>('year-statement-year'),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    15.6,
                    weight: FontWeight.w600,
                    line: 20.2,
                    color: MoveraTokens.of(context).text,
                  ),
                ),
              ),
            ),
            _arrow(
              'year-statement-newer',
              MoveraStroke.chevron,
              _year + 1,
              _year < _now.year,
            ),
          ],
        ),
      ),
    ],
  );

  Widget _arrow(String key, MoveraStroke stroke, int to, bool on) => Semantics(
    label: '${tr.yearStatementYear} $to',
    button: true,
    enabled: on,
    child: InkResponse(
      key: ValueKey<String>(key),
      onTap: on ? () => _pickYear(to) : null,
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

  List<Widget> _content(AsyncSnapshot<IncomeStatement> snap) {
    if (snap.connectionState != ConnectionState.done) {
      return const [
        SizedBox(height: 24),
        Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ];
    }
    if (snap.hasError) {
      return [
        const SizedBox(height: 9.5),
        MoveraNotice(yearStatementError(snap.error)),
        MoveraInset(
          child: Align(
            alignment: Alignment.centerLeft,
            child: MoveraTextButton(
              label: tr.retry,
              onTap: () => setState(() => _statement = _load()),
            ),
          ),
        ),
      ];
    }
    final s = snap.data!;
    if (s.rows.isEmpty) {
      return [
        const SizedBox(height: 9.5),
        MoveraNotice(
          tr.yearStatementEmpty,
          textKey: const ValueKey<String>('year-statement-empty'),
        ),
      ];
    }
    return [
      for (final (i, row) in s.rows.indexed) ..._row(row, s, first: i == 0),
    ];
  }

  Widget _line(String label, Money amount, {String? second}) =>
      MoveraValueRow(label: label, value: amount.formatted, second: second);

  /// One company's year: its name, the totals (as the server sends them,
  /// Movera's fee without a sign, as before), the cash and payouts, then
  /// the months, their days and the day's trips.
  List<Widget> _row(IncomeRow row, IncomeStatement s, {required bool first}) {
    final t = row.totals;
    return [
      const SizedBox(height: 16.3),
      MoveraSection(
        row.ownPartOnly ? tr.yearStatementOwnPart(row.name) : row.name,
      ),
      if (row.orgNumber case final org?)
        MoveraInset(
          child: KeepWordsText(
            org,
            style: MoveraPageText.second.copyWith(
              color: MoveraTokens.of(context).textSecond,
            ),
          ),
        ),
      const SizedBox(height: 6.5),
      MoveraBand(
        // Two payees can have the same currency: a key is used once.
        key: ValueKey<String>(
          s.rows.firstWhere((r) => r.currency == row.currency) == row
              ? 'year-total-${row.currency}'
              : 'year-total-${row.currency}-${row.payeeId}',
        ),
        separator: MoveraSeparator.full,
        children: [
          _line(
            tr.yearStatementEarnings,
            t.netEarnings,
            second: tr.yearStatementRides(t.rides),
          ),
          if (t.moveraCredit case final credit?)
            _line(tr.creditPromotionLine, credit),
          // v0.18.263 cleaningClaims.payoutViews: also inside Earnings.
          if (t.cleaningFees case final cleaning?)
            _line(tr.cleaningFeeSentTitle, cleaning),
          _line(tr.yearStatementFares, t.grossFares),
          _line(tr.yearStatementCommission, t.moveraCommission),
          _line(tr.yearStatementTips, t.tips),
          _line(tr.yearStatementBonuses, t.bonuses),
        ],
      ),
      const SizedBox(height: 16.3),
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          _line(tr.yearStatementCash, t.cash),
          _line(tr.yearStatementPaidOut, t.paidOut),
        ],
      ),
      const SizedBox(height: 16.3),
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          if (first)
            Padding(
              padding: const EdgeInsets.fromLTRB(15.64, 12.7, 15.64, 12.7),
              child: Semantics(
                header: true,
                child: KeepWordsText(
                  tr.yearStatementReported(s.year),
                  style: MoveraPageText.style(
                    15.6,
                    line: 20.2,
                    weight: FontWeight.w500,
                    color: MoveraTokens.of(context).text,
                  ),
                ),
              ),
            ),
          for (final m in row.months) _month(row, m),
        ],
      ),
    ];
  }

  Widget _tile({
    required Key key,
    required String title,
    required String subtitle,
    required List<Widget> children,
    ValueChanged<bool>? onChanged,
    double indent = 0,
  }) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      key: key,
      tilePadding: EdgeInsets.fromLTRB(15.64 + indent, 0, 12, 0),
      iconColor: MoveraTokens.of(context).chevron,
      collapsedIconColor: MoveraTokens.of(context).chevron,
      title: KeepWordsText(
        title,
        style: MoveraPageText.style(
          15,
          line: 19.6,
          color: MoveraTokens.of(context).text,
        ),
      ),
      subtitle: KeepWordsText(
        subtitle,
        style: MoveraPageText.second.copyWith(
          color: MoveraTokens.of(context).textSecond,
        ),
      ),
      onExpansionChanged: onChanged,
      children: children,
    ),
  );

  Widget _month(IncomeRow row, IncomeMonth m) => _tile(
    key: ValueKey<String>('year-month-${m.month}'),
    title: m.month,
    subtitle:
        '${m.totals.netEarnings.formatted} · ${tr.yearStatementRides(m.totals.rides)}',
    children: [
      _totals(m.totals),
      for (final d in m.days ?? const <IncomeDay>[])
        _tile(
          key: ValueKey<String>('year-day-${d.day}'),
          indent: 14,
          title: d.day,
          subtitle:
              '${d.totals.netEarnings.formatted} · ${tr.yearStatementRides(d.totals.rides)}',
          onChanged: (open) => setState(
            () => open
                ? _openDays.add((row.payeeId, row.currency, d.day))
                : _openDays.remove((row.payeeId, row.currency, d.day)),
          ),
          children: [
            if (_openDays.contains((row.payeeId, row.currency, d.day)))
              _dayTrips(row, m.month, d.day),
          ],
        ),
    ],
  );

  Widget _dayTrips(
    IncomeRow row,
    String month,
    String day,
  ) => FutureBuilder<IncomeStatement>(
    future: _tripsOf(month),
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const MoveraLoadingLine();
      }
      if (snap.hasError) {
        return MoveraNotice(yearStatementError(snap.error));
      }
      final same = snap.data!.rows.where(row.sameRow);
      final lines = [
        for (final r in same)
          for (final m in r.months)
            for (final d in m.days ?? const <IncomeDay>[])
              if (d.day == day) ...?d.trips,
      ];
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final t in lines)
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: MoveraValueRow(
                label:
                    '${t.localTime.length >= 16 ? t.localTime.substring(11, 16) : t.localTime} · ${tripLineLabel(t)}${t.lineKind == 'credit' && t.tripId != null ? ' · ${t.tripId}' : ''}',
                second: t.lineKind != 'trip'
                    ? null
                    : '${tr.yearStatementFares} ${t.totals.grossFares.formatted} · ${tr.yearStatementCommission} ${t.totals.moveraCommission.formatted}${t.paymentMethod == 'cash' ? ' · ${tr.yearStatementCash} ${t.totals.cash.formatted}' : ''}${tripLineCreditNote(t) == null ? '' : '\n${tripLineCreditNote(t)}'}',
                value: tripLineAmount(t).formatted,
                strong: false,
              ),
            ),
        ],
      );
    },
  );

  /// A month's totals, the same lines as the year's, in a few sentences.
  Widget _totals(IncomeTotals t) => Padding(
    padding: const EdgeInsets.fromLTRB(15.64, 0, 15.64, 9.8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in _totalLines(t))
          KeepWordsText(
            line,
            style: MoveraPageText.second.copyWith(
              color: MoveraTokens.of(context).textSecond,
            ),
          ),
      ],
    ),
  );
}
