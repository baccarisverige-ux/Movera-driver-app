import 'package:movera/presentation/driver/promotions/live_campaigns.dart'
    show campaignDuration;
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/geo/compact_address.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/zones/zone_clock.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/earnings/cash_balance.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/presentation/driver/ride%20history/cash_balance_sheet.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/core/payments/paid_in_app.dart';

class DriverRideHistory extends StatefulWidget {
  const DriverRideHistory({
    super.key,
    this.loadHistory,
    this.loadServerPage,
    this.loadTotals,
  });

  final Future<List<TripHistoryRecord>> Function()? loadHistory;

  /// D18: one page of the server's ride history (tests); a live build
  /// reads `GET /driver/trips` without it.
  /// D18b: [from] / [to] bound a past month's read.
  final Future<DriverTripHistoryPage> Function({
    String? cursor,
    DateTime? from,
    DateTime? to,
  })?
  loadServerPage;

  /// D18b: the period totals as `GET /driver/earnings` counts them
  /// (tests); a live build reads the server without it.
  final Future<EarningsTotals> Function({required DateTime from, DateTime? to})?
  loadTotals;

  @override
  State<DriverRideHistory> createState() => _DriverRideHistoryState();
}

enum _HistoryView { overview, rides }

enum _HistoryPeriod { today, week, month }

class _DriverRideHistoryState extends State<DriverRideHistory> {
  _HistoryView _view = _HistoryView.overview;
  _HistoryPeriod _period = _HistoryPeriod.week;

  /// D18b (owner G11 Q10 "any past month"): how many months back the Month
  /// period shows; 0 is the current month, never below (no future month).
  int _monthsBack = 0;

  List<_HistoryRide> _rides = <_HistoryRide>[];
  late final _readHistory =
      widget.loadHistory ?? PrefsTripHistoryRepository().list;
  bool _loading = true;
  bool _loadFailed = false;
  bool _restoring = false;

  /// G28 step 1: a live build reads the period totals from the server
  /// (`GET /driver/earnings`), as Home's TODAY face does: the phone's
  /// archive is wiped at sign-out and reinstall and holds only this
  /// phone's trips. The ride list below stays the phone's (step 2).
  late final LiveDriverServices? _live = widget.loadHistory == null
      ? LiveDriverServices.instance
      : null;
  EarningsTotals? _serverTotals;
  bool _serverFailed = false;
  int _serverRead = 0;

  /// The server's totals reader: the test's, or the live build's.
  late final Future<EarningsTotals> Function({
    required DateTime from,
    DateTime? to,
  })?
  _readTotals =
      widget.loadTotals ??
      (_live == null
          ? null
          : ({required DateTime from, DateTime? to}) => _live.earnings.range(
              from: from,
              to: to,
              // The driver's zone currency, as the wallet opens on (owner
              // 2026-11-10); the server's default until a zone is known.
              // One currency is right: one account per country (owner),
              // so no kr / € switch here (G28 review F2).
              currency: Money.zoneKnown ? Money.zoneCurrency : null,
            ));

  bool get _serverCounts => _readTotals != null;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    if (_live != null) {
      Money.zoneCurrencyChanges.addListener(_readServerTotals);
    }
    _readServerTotals();
  }

  @override
  void dispose() {
    if (_live != null) {
      Money.zoneCurrencyChanges.removeListener(_readServerTotals);
    }
    super.dispose();
  }

  void _selectPeriod(_HistoryPeriod period) {
    setState(() {
      _period = period;
      _monthsBack = 0;
    });
    _readServerTotals();
  }

  /// D18b: one month back ([step] 1) or forward (-1), never past the
  /// current month. A past month reads its own trips from the server.
  void _stepMonth(int step) {
    final back = _monthsBack + step;
    if (back < 0) return;
    setState(() => _monthsBack = back);
    _readServerTotals();
    if (back > 0) _loadHistory();
  }

  /// The shown month's first instant ([back] months before [now]'s), on
  /// the zone's clock: the server's Earnings counts the driver's home zone
  /// month, so a 23:50 trip on the 30th is in that month in the list and
  /// the total alike, whatever the phone's own time zone. Without a live
  /// zone (demo, tests) the phone's clock, as [zoneWallTime].
  static DateTime monthStart(DateTime now, int back) {
    final zone = zoneTimeZone();
    if (zone == null || zone.isEmpty) {
      return DateTime(now.year, now.month - back);
    }
    final wall = ZoneClock.wallTime(zone, now);
    return ZoneClock.toUtc(DateTime.utc(wall.year, wall.month - back), zone);
  }

  /// [at]'s month on the same clock as [monthStart].
  static bool inMonth(DateTime at, DateTime now, int back) {
    final shown = zoneWallTime(monthStart(now, back));
    final wall = zoneWallTime(at);
    return wall.year == shown.year && wall.month == shown.month;
  }

  /// The selected period's start: today from the phone's midnight,
  /// "last 7 days" from now − 7 days, the month from its 1st. Every period
  /// ends now, so no `to` is sent: the server counts up to its own now,
  /// included (G28 fix F1: a phone clock behind the server's cut off a
  /// trip just finished).
  static DateTime startOf(_HistoryPeriod period, DateTime now) =>
      switch (period) {
        _HistoryPeriod.today => DateTime(now.year, now.month, now.day),
        _HistoryPeriod.week => now.subtract(const Duration(days: 7)),
        _HistoryPeriod.month => monthStart(now, 0),
      };

  Future<void> _readServerTotals() async {
    final readTotals = _readTotals;
    if (readTotals == null || !mounted) return;
    final read = ++_serverRead;
    setState(() {
      _serverTotals = null;
      _serverFailed = false;
    });
    final now = DateTime.now();
    final past = _period == _HistoryPeriod.month && _monthsBack > 0;
    // D18b: a past month is [its 1st, next month's 1st), the same bounds
    // GET /driver/earnings counts, so the total is that month's earnings.
    final from = past ? monthStart(now, _monthsBack) : startOf(_period, now);
    EarningsTotals? totals;
    try {
      totals = await readTotals(
        from: from,
        to: past ? monthStart(now, _monthsBack - 1) : null,
      );
    } catch (_) {
      totals = null;
    }
    if (!mounted || read != _serverRead) return;
    setState(() {
      _serverTotals = totals;
      _serverFailed = totals == null;
    });
  }

  Future<void> _loadHistory() async {
    if (_restoring || !mounted) return;
    _restoring = true;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final phone = await _readHistory();
      final records = await _withServerRows(phone);
      if (!mounted) {
        return;
      }
      setState(
        () => _rides = records.map((record) {
          final at = record.completedAt;
          return _HistoryRide(
            record: record,
            id: record.tripId,
            day: at == null ? tr.previous : DriverDates.numericDate(at),
            time: at == null
                ? ''
                : '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
            category: record.category,
            pickup: record.pickup,
            dropoff: record.dropoff,
            distance: record.distance,
            duration: record.duration,
            earnings: record.status == TripStatus.completed
                ? record.fare
                : record.feeEarned ?? '—',
            status: record.status,
            // The fare, or a cancel / no-show fee earned (driver-r5-13).
            fareMoney: record.earnedMoney,
            completedAt: at,
          );
        }).toList(),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _loadFailed = true);
      }
    } finally {
      _restoring = false;
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  /// D18 (contract v0.18.124 C10 `driverTripHistory`; owner G11 Q10
  /// "Load from server (Recommended)"): on a live build the ride list is
  /// the server's (`GET /driver/trips`), so a reinstall or a new phone
  /// shows the same trips; the phone copy fills in only what the server
  /// did not send, and is the whole list when the server cannot be
  /// reached (offline). Pages are read until this month's start is
  /// covered (the longest period shown), at most [maxServerPages].
  static const maxServerPages = 10;

  Future<List<TripHistoryRecord>> _withServerRows(
    List<TripHistoryRecord> phone,
  ) async {
    final live = _live;
    final read =
        widget.loadServerPage ??
        (live == null
            ? null
            : ({String? cursor, DateTime? from, DateTime? to}) =>
                  live.tripHistory.page(cursor: cursor, from: from, to: to));
    if (read == null) return phone;
    final server = <TripHistoryRecord>[];
    final now = DateTime.now();
    final back = _period == _HistoryPeriod.month ? _monthsBack : 0;
    final shownStart = monthStart(now, back);
    // D18b: a past month is read with its own bounds. The server bounds
    // createdAt and the list shows the end time, so one day before the 1st
    // is read too (a trip started on the 31st and ended on the 1st).
    final from = back > 0 ? shownStart.subtract(const Duration(days: 1)) : null;
    final to = back > 0 ? monthStart(now, back - 1) : null;
    try {
      String? cursor;
      for (var i = 0; i < maxServerPages; i++) {
        final page = await read(cursor: cursor, from: from, to: to);
        server.addAll(page.items);
        cursor = page.nextCursor;
        final oldest = page.items.isEmpty ? null : page.items.last.completedAt;
        if (cursor == null || (oldest != null && oldest.isBefore(shownStart))) {
          break;
        }
      }
    } catch (_) {
      // Offline or the server could not answer: the phone copy, plus any
      // server page already read.
    }
    // Rows already read (other months) stay, so going back and forth
    // does not lose them.
    final kept = [for (final ride in _rides) ride.record];
    return LiveTripHistory.merge(
      server: server,
      phone: LiveTripHistory.merge(server: phone, phone: kept),
    );
  }

  /// Retry: the phone's archive and, on a live build, the server's
  /// totals (G28 fix F4: the totals stayed "Unavailable").
  void _retry() {
    _loadHistory();
    _readServerTotals();
  }

  List<_HistoryRide> get _periodRidesList {
    final now = DateTime.now();
    return _rides.where((ride) {
      final at = ride.completedAt;
      if (at == null) {
        return false;
      }
      return switch (_period) {
        _HistoryPeriod.today =>
          at.year == now.year && at.month == now.month && at.day == now.day,
        _HistoryPeriod.week =>
          now.difference(at).inDays < 7 && !at.isAfter(now),
        _HistoryPeriod.month => inMonth(at, now, _monthsBack),
      };
    }).toList();
  }

  String get _periodLabel {
    switch (_period) {
      case _HistoryPeriod.today:
        return tr.today;
      case _HistoryPeriod.week:
        return tr.last7Days;
      case _HistoryPeriod.month:
        return DriverDates.monthYear(
          zoneWallTime(monthStart(DateTime.now(), _monthsBack)),
        );
    }
  }

  String get _periodEarnings {
    if (_serverCounts) {
      // Never the phone's sum shown as the truth (audit R3).
      if (_serverFailed) return tr.unavailable;
      return _serverTotals?.net.formatted ?? _pending;
    }
    final amounts = <Money>[];
    for (final ride in _periodRidesList) {
      if (ride.fareMoney == null) {
        return tr.unavailable;
      }
      amounts.add(ride.fareMoney!);
    }
    // Live sweep 2026-11-02 M-5: one total per currency (kr · €).
    return Money.formatTotals(amounts);
  }

  /// R8-4: completed cash trips of the period, for "Other earnings".
  List<TripHistoryRecord> get _periodCashTrips => [
    for (final ride in _periodRidesList)
      if (ride.record.cashBalance != null) ride.record,
  ];

  /// Fare − cash over the period's cash trips: owed to (+) or by (−) the
  /// driver.
  List<Money> get _periodCashBalance =>
      CashBalance.totals(_periodCashTrips.map((trip) => trip.cashBalance!));

  String get _periodRides => _periodRideCount.toString();

  /// Audit 2026-11-20 N5, owner 2026-11-20 "Must see all kind" (option A):
  /// ONE count for "Rides" and "View all N rides": the server's
  /// completed + cancelled + no-show rides of the period (contract
  /// v0.18.146 `driverRideCounts`); a server before it → its tripCount
  /// (the contract's fallback). No server totals (a test build, still
  /// reading, or the read failed) → every ride listed below.
  int get _periodRideCount {
    final totals = _serverCounts && !_serverFailed ? _serverTotals : null;
    if (totals != null) return totals.rideCount ?? totals.tripCount;
    return _periodRidesList.length;
  }

  /// The completed trips of the list below (this phone's archive).
  int get _localCompletedRides => _periodRidesList
      .where((ride) => ride.status == TripStatus.completed)
      .length;

  static const String _pending = '—';

  /// The total's label: on a live build the server's earnings (owner
  /// 2026-11-12: "Earnings"); else the fares this phone recorded.
  String get _totalLabel => _serverCounts ? tr.earnings : tr.recordedFares;

  /// Whole minutes, never rounded up; a dash while it is not known.
  String get _periodHours => switch (_serverTotals?.online) {
    final online? when !_serverFailed => campaignDuration(online.inMinutes),
    _ => '—',
  };

  void _showOverview() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (_view == _HistoryView.overview) {
      return;
    }
    setState(() => _view = _HistoryView.overview);
  }

  void _showAllRides() {
    if (!mounted ||
        _loading ||
        _loadFailed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (_view == _HistoryView.rides) {
      return;
    }
    setState(() => _view = _HistoryView.rides);
  }

  void _closeHistory() {
    if (!mounted ||
        _view != _HistoryView.overview ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    popOwned(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _view == _HistoryView.overview,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _view == _HistoryView.rides) _showOverview();
      },
      // Earnings & history in the new design (approved pictures whis1 and
      // wall3 14): the same periods, numbers, rows, keys and pages.
      child: MoveraPage(
        title: _view == _HistoryView.overview
            ? tr.earningsHistory
            : tr.allRides,
        onBack: _view == _HistoryView.rides ? _showOverview : _closeHistory,
        body: _loading || _loadFailed
            ? _buildLoadState()
            : _view == _HistoryView.overview
            ? _buildOverview()
            : _buildAllRides(),
      ),
    );
  }

  Widget _buildLoadState() => ListView(
    key: ValueKey<String>(_loading ? 'history-loading' : 'history-load-error'),
    padding: const EdgeInsets.symmetric(vertical: 23),
    children: [
      if (_loading) const MoveraLoadingLine(),
      const SizedBox(height: 16),
      Semantics(
        liveRegion: true,
        child: MoveraNotice(
          _loading ? tr.loadingRideHistoryEllipsis : tr.couldNotLoadRideHistory,
          center: true,
        ),
      ),
      if (!_loading)
        Center(
          child: MoveraTextButton(
            key: const ValueKey<String>('history-retry'),
            label: tr.retry,
            onTap: _retry,
          ),
        ),
    ],
  );

  Widget _buildOverview() {
    final visibleRideCount = _periodRideCount;
    return ListView(
      key: const ValueKey<String>('history-overview'),
      padding: const EdgeInsets.only(top: 11 - _tabsTouchExtra, bottom: 28),
      physics: const ClampingScrollPhysics(),
      children: [
        MoveraInset(child: _buildPeriodSelector()),
        const SizedBox(height: 12 - _tabsTouchExtra),
        Center(child: _buildEarningsHero(visibleRideCount)),
        const SizedBox(height: 10),
        _buildOnlineLine(),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          label: tr.earningsBreakdown,
          child: _buildBreakdownCard(),
        ),
        const SizedBox(height: 18),
        // Job 35: from text 1.6 "All rides" goes under a title that does
        // not fit beside it.
        MoveraInset(
          child: LabelBesideOrUnder(
            label: tr.latestRides,
            labelStyle: MoveraPageText.section.copyWith(
              color: MoveraTokens.of(context).label,
            ),
            besideWidth: 16 + textWidth(context, tr.allRides, _allRidesStyle),
            under: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _allRidesButton(),
            ),
            beside: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: KeepWordsText(
                      tr.latestRides,
                      style: MoveraPageText.section.copyWith(
                        color: MoveraTokens.of(context).label,
                      ),
                    ),
                  ),
                ),
                _allRidesButton(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        // driver-85: the 'Rides' number and this note count completed
        // trips; the rows and the counts next to them count every
        // finished trip listed, cancelled ones included.
        if (_localCompletedRides == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: MoveraNotice(tr.noCompletedRidesInThisPeriod),
          ),
        if (_periodRidesList.isNotEmpty)
          MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              for (final ride in _periodRidesList.take(3))
                _HistoryRideCard(ride: ride, compact: true),
            ],
          ),
      ],
    );
  }

  Widget _buildAllRides() {
    final groups = <String, List<_HistoryRide>>{};
    for (final ride in _periodRidesList) {
      groups.putIfAbsent(ride.day, () => <_HistoryRide>[]).add(ride);
    }
    return ListView(
      key: const ValueKey<String>('history-all-rides'),
      padding: const EdgeInsets.only(top: 11 - _tabsTouchExtra, bottom: 28),
      physics: const ClampingScrollPhysics(),
      children: [
        MoveraInset(child: _buildPeriodSelector()),
        const SizedBox(height: 16 - _tabsTouchExtra),
        MoveraBand(
          children: [
            MoveraValueRow(
              label: tr.periodRidesRidesInPeriodLabel(
                '${_periodRidesList.length}',
                _periodLabel,
              ),
              value: _periodEarnings,
            ),
          ],
        ),
        for (final entry in groups.entries) ...[
          const SizedBox(height: 20),
          MoveraSection(entry.key),
          const SizedBox(height: 6),
          MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              for (final ride in entry.value) _HistoryRideCard(ride: ride),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPeriodSelector() {
    if (_period != _HistoryPeriod.month) return _buildPeriodTabs();
    return Column(
      children: [
        _buildPeriodTabs(),
        const SizedBox(height: 6 - _tabsTouchExtra),
        _buildMonthPicker(),
      ],
    );
  }

  /// D18b: "‹ oktober 2026 ›": back month by month, forward up to the
  /// current month (never a future month).
  Widget _buildMonthPicker() {
    return Row(
      children: [
        IconButton(
          key: const ValueKey('history-month-back'),
          tooltip: tr.historyMonthBack,
          icon: Icon(Icons.chevron_left, color: MoveraTokens.of(context).text),
          onPressed: () => _stepMonth(1),
        ),
        Expanded(
          child: KeepWordsText(
            _periodLabel,
            textAlign: TextAlign.center,
            style: MoveraPageText.style(
              15.6,
              color: MoveraTokens.of(context).text,
              weight: FontWeight.w500,
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('history-month-next'),
          tooltip: tr.historyMonthNext,
          icon: Icon(
            Icons.chevron_right,
            color: _monthsBack == 0
                ? MoveraTokens.of(context).switchOff
                : MoveraTokens.of(context).text,
          ),
          onPressed: _monthsBack == 0 ? null : () => _stepMonth(-1),
        ),
      ],
    );
  }

  TextStyle get _allRidesStyle => MoveraPageText.style(
    15.6,
    weight: FontWeight.w500,
    color: MoveraTokens.of(context).brandText,
  );

  Widget _allRidesButton() => TextButton(
    key: const ValueKey<String>('history-all-rides-button'),
    onPressed: _showAllRides,
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 0),
      foregroundColor: MoveraTokens.of(context).brandText,
    ),
    child: Text(tr.allRides, style: _allRidesStyle),
  );

  Widget _buildPeriodTabs() {
    // Job 35: from text 1.6 the tabs grow with their words.
    final large = isLargeText(context);
    // 3A item 2 (owner 2026-12-23, one hand in a car): the grey box is drawn
    // as in whis1 (34.5 high), but each tab's touch area is the whole 44 high
    // box around it. The 4.75 above and below come from the spacing around
    // it, so nothing moves.
    return Stack(
      children: [
        Positioned.fill(
          top: _tabsTouchExtra,
          bottom: _tabsTouchExtra,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: MoveraTokens.of(context).historyTabs,
              borderRadius: const BorderRadius.all(Radius.circular(99)),
            ),
          ),
        ),
        Container(
          height: large ? null : 34.5 + 2 * _tabsTouchExtra,
          // The 2.6 sides stay on the box (the three pills keep their width).
          padding: const EdgeInsets.symmetric(horizontal: 2.6),
          constraints: large
              ? const BoxConstraints(minHeight: 34.5 + 2 * _tabsTouchExtra)
              : null,
          child: _tabsRow(
            large,
            Row(
              crossAxisAlignment: large
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.center,
              children: [
                _PeriodButton(
                  label: tr.today,
                  selected: _period == _HistoryPeriod.today,
                  onTap: () => _selectPeriod(_HistoryPeriod.today),
                ),
                _PeriodButton(
                  label: tr.week,
                  selected: _period == _HistoryPeriod.week,
                  onTap: () => _selectPeriod(_HistoryPeriod.week),
                ),
                _PeriodButton(
                  label: tr.month,
                  selected: _period == _HistoryPeriod.month,
                  onTap: () => _selectPeriod(_HistoryPeriod.month),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Job 35: from text 1.6 the three tabs take the height of the tallest.
  static Widget _tabsRow(bool large, Widget row) =>
      large ? IntrinsicHeight(child: row) : row;

  /// The white card of whis1: the total, its words and the period, the
  /// "View all … rides" button, the small graph mark and the point below.
  Widget _buildEarningsHero(int visibleRideCount) {
    return KeyedSubtree(
      key: ValueKey<_HistoryPeriod>(_period),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              decoration: BoxDecoration(
                color: MoveraTokens.of(context).surfaceRaised,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Stack(
                children: [
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: ExcludeSemantics(
                      child: Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          color: MoveraTokens.of(context).icon,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Icon(
                          Icons.trending_up_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Column(
                    children: [
                      KeepWordsText(
                        _periodEarnings,
                        textAlign: TextAlign.center,
                        style: MoveraPageText.style(
                          19.5,
                          color: MoveraTokens.of(context).text,
                          weight: FontWeight.w600,
                          line: 24,
                        ),
                      ),
                      KeepWordsText(
                        '$_totalLabel · $_periodLabel',
                        textAlign: TextAlign.center,
                        style: MoveraPageText.style(
                          13,
                          color: MoveraTokens.of(context).text,
                          line: 18,
                        ),
                      ),
                      const SizedBox(height: 14),
                      MoveraButton(
                        key: const ValueKey<String>('history-view-all-rides'),
                        label: tr.viewAllVisibleRideCountRides(
                          visibleRideCount,
                        ),
                        height: 36,
                        onTap: _showAllRides,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            CustomPaint(
              size: const Size(22, 7),
              painter: _CardPoint(MoveraTokens.of(context).surfaceRaised),
            ),
          ],
        ),
      ),
    );
  }

  /// "Online … • N rides" under the card, with the car mark.
  Widget _buildOnlineLine() => Column(
    children: [
      ExcludeSemantics(
        child: MoveraPageIcon(
          MoveraIcon.taxi,
          size: 28,
          color: MoveraTokens.of(context).brand,
        ),
      ),
      const SizedBox(height: 6),
      MoveraInset(
        child: KeepWordsText(
          '${tr.online} $_periodHours  •  $_periodRides ${tr.rides.toLowerCase()}',
          textKey: const ValueKey<String>('history-online-line'),
          textAlign: TextAlign.center,
          style: MoveraPageText.style(
            15.6,
            color: MoveraTokens.of(context).textSecond,
          ),
        ),
      ),
    ],
  );

  Widget _buildBreakdownCard() {
    return MoveraBand(
      separator: MoveraSeparator.text,
      children: [
        MoveraValueRow(
          label: _totalLabel,
          value: _periodEarnings,
          strong: false,
        ),
        _buildOtherEarningsRow(),
        // G28 fix F3: a live total holds tips and fees; the server's sum
        // of them, the row hidden while it is not known.
        if (_live == null)
          MoveraValueRow(
            label: tr.tipsAndFees,
            value: tr.notAvailable,
            strong: false,
          )
        else if (_serverTotals?.tipsAndFees case final tipsAndFees?)
          MoveraValueRow(
            label: tr.tipsAndFees,
            value: tipsAndFees.formatted,
            strong: false,
          ),
        // BQ-V44: the server's bonus line, already inside the total above.
        if (_live != null)
          if (_serverTotals?.bonus case final bonus? when bonus.minorUnits != 0)
            MoveraValueRow(
              label: tr.earningsBonusIncluded,
              value: bonus.formatted,
              strong: false,
            ),
      ],
    );
  }

  /// R8-4: the cash trips' balance; tap for each trip and the total.
  Widget _buildOtherEarningsRow() {
    final trips = _periodCashTrips;
    final balance = _periodCashBalance;
    return MoveraRow(
      key: const ValueKey<String>('history-other-earnings'),
      title: trips.isEmpty
          ? tr.otherEarnings
          : tr.otherEarningsTripsLengthCash(trips.length),
      // Price audit 2026-11-14 gap 13: live, no sum of the trips is worked
      // out on the phone (no server number yet): "—".
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _live != null ? '—' : CashBalance.signedAll(balance),
            style: MoveraPageText.style(
              15,
              color: _live != null
                  ? MoveraTokens.of(context).text
                  : CashBalanceSheet.colorFor(
                      context,
                      balance.first.minorUnits,
                    ),
            ),
          ),
          const SizedBox(width: 8),
          const MoveraStrokeIcon.chevron(),
        ],
      ),
      onTap: () => showCashBalanceSheet(context, trips),
    );
  }
}

/// The small point under the card, towards the car mark.
class _CardPoint extends CustomPainter {
  const _CardPoint(this.color);

  /// The card's ground (MoveraTokens surfaceRaised).
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CardPoint oldDelegate) => oldDelegate.color != color;
}

/// 3A item 2: the tabs' touch area reaches this far above and below the
/// grey box (34.5 + 2 x 4.75 = 44 high).
const double _tabsTouchExtra = 4.75;

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 2.6 + _tabsTouchExtra,
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(99),
              child: AnimatedContainer(
                duration: MediaQuery.of(context).disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                decoration: BoxDecoration(
                  color: selected
                      ? MoveraTokens.of(context).surfaceRaised
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: KeepWordsText(
                  label,
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    15.6,
                    weight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: MoveraTokens.of(context).text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A ride of the list (whis1): the car mark, the route, the time and the
/// ride's words, the amount and a chevron; opens the same trip page.
class _HistoryRideCard extends StatelessWidget {
  const _HistoryRideCard({required this.ride, this.compact = false});

  final _HistoryRide ride;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final line = [
      ride.time,
      categoryNameText(ride.category),
      ride.duration,
      ride.distance,
      // v0.18.223 (cardPayments.driverApp): a card ride names its card
      // method.
      if (ride.record.paidByCard) paymentMethodText(ride.record.paymentMethod),
    ].join(' · ');
    return MoveraRow(
      key: ValueKey<String>(ride.id),
      leading: ExcludeSemantics(
        child: Container(
          width: 51,
          height: 51,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: MoveraTokens.of(context).surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const MoveraPageIcon(MoveraIcon.taxi, size: 27),
        ),
      ),
      title: '${compactAddress(ride.pickup)} → ${compactAddress(ride.dropoff)}',
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          KeepWordsText(
            line,
            style: MoveraPageText.second.copyWith(
              color: MoveraTokens.of(context).textSecond,
            ),
          ),
          // cardPayments.driverApp: the ride list says "Paid by card –
          // collect nothing".
          if (ride.record.paidByCard)
            KeepWordsText(
              collectNothingText(
                ride.record.appPaymentMethod ??
                    PaidInApp.of(ride.record.tripId),
              ),
              textKey: const ValueKey<String>('history-row-paid-by-card'),
              style: MoveraPageText.style(
                13,
                color: MoveraTokens.of(context).success,
              ),
            ),
          if (!compact)
            KeepWordsText(
              tripOutcomeText(ride.status),
              style: MoveraPageText.second.copyWith(
                color: MoveraTokens.of(context).textSecond,
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ride.earnings,
            style: MoveraPageText.style(
              15.6,
              color: MoveraTokens.of(context).text,
            ),
          ),
          const SizedBox(width: 8),
          const MoveraStrokeIcon.chevron(),
        ],
      ),
      onTap: () => pushSingle(
        context,
        MaterialPageRoute<void>(
          builder: (_) => DriverRideHistoryDetail(record: ride.record),
        ),
      ),
    );
  }
}

class _HistoryRide {
  const _HistoryRide({
    required this.record,
    required this.id,
    required this.day,
    required this.time,
    required this.category,
    required this.pickup,
    required this.dropoff,
    required this.distance,
    required this.duration,
    required this.earnings,
    this.completedAt,
    this.status = TripStatus.completed,
    this.fareMoney,
  });

  final TripHistoryRecord record;
  final String id;
  final String day;
  final String time;
  final String category;
  final String pickup;
  final String dropoff;
  final String distance;
  final String duration;
  final String earnings;
  final DateTime? completedAt;
  final TripStatus status;
  final Money? fareMoney;
}
