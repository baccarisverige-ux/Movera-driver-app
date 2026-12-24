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
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/earnings/cash_balance.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/presentation/driver/ride%20history/cash_balance_sheet.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/core/payments/paid_in_app.dart';

Widget _solarIcon(
  String asset, {
  double size = 18,
  Color color = const Color(0xFF1F2933),
}) => SvgPicture.asset(
  asset,
  width: size,
  height: size,
  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
);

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
  static const Color _ink = Color(0xFF1F2933);
  static const Color _muted = Color(0xFF7C868D);
  static const Color _subtle = Color(0xFF5F6B72);
  static const Color _tile = Color(0xFFF4F5F6);
  static const Color _line = Color(0xFFECEEF0);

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

  String get _periodHours => '—';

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
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final slide = Tween<Offset>(
                      begin: const Offset(0.025, 0),
                      end: Offset.zero,
                    ).animate(animation);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(position: slide, child: child),
                    );
                  },
                  child: _loading || _loadFailed
                      ? _buildLoadState()
                      : _view == _HistoryView.overview
                      ? _buildOverview()
                      : _buildAllRides(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadState() => ListView(
    key: ValueKey<String>(_loading ? 'history-loading' : 'history-load-error'),
    padding: const EdgeInsets.all(24),
    children: [
      if (_loading) const LinearProgressIndicator(),
      const SizedBox(height: 16),
      Semantics(
        liveRegion: true,
        child: Text(
          _loading ? tr.loadingRideHistoryEllipsis : tr.couldNotLoadRideHistory,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 14),
        ),
      ),
      if (!_loading)
        Center(
          child: TextButton(
            key: const ValueKey<String>('history-retry'),
            onPressed: _retry,
            child: Text(tr.retry),
          ),
        ),
    ],
  );

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
      child: Row(
        children: [
          Material(
            color: Colors.white,
            shape: const CircleBorder(side: BorderSide(color: _line)),
            child: IconButton(
              tooltip: tr.back,
              onPressed: _view == _HistoryView.rides
                  ? _showOverview
                  : _closeHistory,
              icon: _solarIcon(AppAssets.solarAltArrowLeft, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Column(
                key: ValueKey<_HistoryView>(_view),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    _view == _HistoryView.overview
                        ? tr.earningsHistory
                        : tr.allRides,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.45,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _view == _HistoryView.overview
                        ? tr.yourMoveraActivity
                        : _periodLabel,
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_view == _HistoryView.rides)
            Container(
              height: 36,
              width: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _tile,
                borderRadius: BorderRadius.circular(12),
              ),
              child: _solarIcon(AppAssets.solarTuning2),
            ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    final visibleRideCount = _periodRideCount;

    return ListView(
      key: const ValueKey<String>('history-overview'),
      padding: const EdgeInsets.fromLTRB(14, 7 - _tabsTouchExtra, 14, 28),
      physics: const ClampingScrollPhysics(),
      children: [
        _buildPeriodSelector(),
        const SizedBox(height: 14 - _tabsTouchExtra),
        _buildEarningsHero(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: AppAssets.solarClockCircle,
                label: tr.online,
                value: _periodHours,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                icon: AppAssets.solarCar,
                label: tr.rides,
                value: _periodRides,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          tr.earningsBreakdown,
          style: TextStyle(
            color: _ink,
            fontSize: 15,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 9),
        _buildBreakdownCard(),
        const SizedBox(height: 18),
        // Job 35: from text 1.6 "All rides" goes under a title that does
        // not fit beside it.
        LabelBesideOrUnder(
          label: tr.latestRides,
          labelStyle: _latestStyle,
          besideWidth:
              16 +
              14 +
              3 +
              textWidth(
                context,
                tr.allRides,
                const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
          under: Align(
            alignment: AlignmentDirectional.centerStart,
            child: _allRidesButton(),
          ),
          beside: Row(
            children: [
              Expanded(
                child: KeepWordsText(
                  tr.latestRides,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              _allRidesButton(),
            ],
          ),
        ),
        const SizedBox(height: 3),
        // driver-85: the 'Rides' metric and this note count completed
        // trips; the cards and the counts next to them count every
        // finished trip listed, cancelled ones included.
        if (_localCompletedRides == 0)
          Padding(
            padding: EdgeInsets.all(18),
            child: Text(tr.noCompletedRidesInThisPeriod),
          ),
        for (final ride in _periodRidesList.take(2)) ...[
          _HistoryRideCard(ride: ride, compact: true),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 10),
        HeightOrMore(
          height: 48,
          child: OutlinedButton.icon(
            key: const ValueKey<String>('history-view-all-rides'),
            onPressed: _showAllRides,
            icon: _solarIcon(AppAssets.solarList),
            label: KeepWordsText(
              tr.viewAllVisibleRideCountRides(visibleRideCount),
              textAlign: TextAlign.center,
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: _ink,
              side: const BorderSide(color: _line),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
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
      padding: const EdgeInsets.fromLTRB(14, 7 - _tabsTouchExtra, 14, 28),
      physics: const ClampingScrollPhysics(),
      children: [
        _buildPeriodSelector(),
        const SizedBox(height: 12 - _tabsTouchExtra),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _line),
          ),
          child: Row(
            children: [
              _solarIcon(AppAssets.solarBillList),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr.periodRidesRidesInPeriodLabel(
                    '${_periodRidesList.length}',
                    _periodLabel,
                  ),
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                _periodEarnings,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
            child: Text(
              entry.key,
              style: const TextStyle(
                color: _muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (final ride in entry.value) ...[
            _HistoryRideCard(ride: ride),
            const SizedBox(height: 9),
          ],
          const SizedBox(height: 5),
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
          icon: const Icon(Icons.chevron_left, color: _ink),
          onPressed: () => _stepMonth(1),
        ),
        Expanded(
          child: Text(
            _periodLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('history-month-next'),
          tooltip: tr.historyMonthNext,
          icon: Icon(
            Icons.chevron_right,
            color: _monthsBack == 0 ? _line : _ink,
          ),
          onPressed: _monthsBack == 0 ? null : () => _stepMonth(-1),
        ),
      ],
    );
  }

  static const _latestStyle = TextStyle(
    color: _ink,
    fontSize: 15,
    fontWeight: FontWeight.w900,
    letterSpacing: -0.2,
  );

  Widget _allRidesButton() => TextButton(
    key: const ValueKey<String>('history-all-rides-button'),
    onPressed: _showAllRides,
    style: TextButton.styleFrom(
      foregroundColor: _ink,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            tr.allRides,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 3),
        _solarIcon(AppAssets.solarAltArrowRight, size: 14),
      ],
    ),
  );

  Widget _buildPeriodTabs() {
    // Job 35: from text 1.6 the tabs grow with their words.
    final large = isLargeText(context);
    // 3A item 2 (owner 2026-12-23, one hand in a car): the grey box is drawn
    // as before (40 high, 2 px in from top and bottom), but each tab's touch
    // area is the whole 44 high box around it. The 2 px above and below come
    // from the spacing around it, so nothing moves.
    return Stack(
      children: [
        Positioned.fill(
          top: _tabsTouchExtra,
          bottom: _tabsTouchExtra,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        Container(
          height: large ? null : 40 + 2 * _tabsTouchExtra,
          // The 3 px sides stay on the box (the three pills keep their width).
          padding: const EdgeInsets.symmetric(horizontal: 3),
          constraints: large
              ? const BoxConstraints(minHeight: 40 + 2 * _tabsTouchExtra)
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

  Widget _buildEarningsHero() {
    return TweenAnimationBuilder<double>(
      key: ValueKey<_HistoryPeriod>(_period),
      tween: Tween<double>(begin: 0.96, end: 1),
      duration: const Duration(milliseconds: 330),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _line),
        ),
        child: Row(
          children: [
            Container(
              height: 48,
              width: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _tile,
                borderRadius: BorderRadius.circular(16),
              ),
              child: _solarIcon(AppAssets.solarWallet, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _periodLabel,
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  KeepWordsText(
                    _periodEarnings,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 27,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 5),
                  KeepWordsText(
                    _totalLabel,
                    style: TextStyle(
                      color: _subtle,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 38,
              width: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _line),
              ),
              child: _solarIcon(AppAssets.solarGraphUp),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _line),
      ),
      child: Column(
        children: [
          _BreakdownRow(
            label: _totalLabel,
            value: _periodEarnings,
            strong: true,
          ),
          const SizedBox(height: 10),
          _buildOtherEarningsRow(),
          // G28 fix F3: a live total holds tips and fees; the server's sum
          // of them, the row hidden while it is not known.
          if (_live == null) ...[
            const SizedBox(height: 10),
            _BreakdownRow(label: tr.tipsAndFees, value: tr.notAvailable),
          ] else if (_serverTotals?.tipsAndFees case final tipsAndFees?) ...[
            const SizedBox(height: 10),
            _BreakdownRow(label: tr.tipsAndFees, value: tipsAndFees.formatted),
          ],
          // BQ-V44: the server's bonus line, already inside the total above.
          if (_live != null)
            if (_serverTotals?.bonus case final bonus?
                when bonus.minorUnits != 0) ...[
              const SizedBox(height: 10),
              _BreakdownRow(
                label: tr.earningsBonusIncluded,
                value: bonus.formatted,
              ),
            ],
        ],
      ),
    );
  }

  /// R8-4: the cash trips' balance; tap for each trip and the total.
  Widget _buildOtherEarningsRow() {
    final trips = _periodCashTrips;
    final balance = _periodCashBalance;
    return InkWell(
      key: const ValueKey<String>('history-other-earnings'),
      onTap: () => showCashBalanceSheet(context, trips),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          Expanded(
            child: _BreakdownRow(
              label: trips.isEmpty
                  ? tr.otherEarnings
                  : tr.otherEarningsTripsLengthCash(trips.length),
              // Price audit 2026-11-14 gap 13: live, no sum of the trips
              // is worked out on the phone (no server number yet): "—".
              value: _live != null ? '—' : CashBalance.signedAll(balance),
              valueColor: _live != null
                  ? null
                  : CashBalanceSheet.colorFor(balance.first.minorUnits),
            ),
          ),
          const SizedBox(width: 4),
          _solarIcon(AppAssets.solarAltArrowRight, size: 14, color: _muted),
        ],
      ),
    );
  }
}

/// 3A item 2: the tabs' touch area reaches this far above and below the
/// grey box (40 + 2 x 2 = 44 high).
const double _tabsTouchExtra = 2;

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
    // The tap reaches the whole height of the box and its 3 px inner edge;
    // the white pill is drawn where it was.
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3 + _tabsTouchExtra),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 7,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: KeepWordsText(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFF1F2933)
                      : const Color(0xFF7C868D),
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final String icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFECEEF0)),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFF4F5F6),
              borderRadius: BorderRadius.circular(11),
            ),
            child: _solarIcon(icon),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KeepWordsText(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF7C868D),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF1F2933),
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.strong = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: KeepWordsText(
            label,
            style: TextStyle(
              color: strong ? const Color(0xFF1F2933) : const Color(0xFF7C868D),
              fontSize: strong ? 12.5 : 11.5,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? const Color(0xFF1F2933),
            fontSize: strong ? 13 : 11.5,
            fontWeight: strong ? FontWeight.w900 : FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _HistoryRideCard extends StatelessWidget {
  const _HistoryRideCard({required this.ride, this.compact = false});

  final _HistoryRide ride;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          pushSingle(
            context,
            MaterialPageRoute<void>(
              builder: (_) => DriverRideHistoryDetail(record: ride.record),
            ),
          );
        },
        borderRadius: BorderRadius.circular(17),
        child: Container(
          key: ValueKey<String>(ride.id),
          padding: EdgeInsets.fromLTRB(
            12,
            compact ? 10 : 12,
            12,
            compact ? 10 : 12,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFECEEF0)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    height: compact ? 34 : 38,
                    width: compact ? 34 : 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4F5F6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _solarIcon(AppAssets.solarCar),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${compactAddress(ride.pickup)} → ${compactAddress(ride.dropoff)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF1F2933),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          // v0.18.223 (cardPayments.driverApp): a card
                          // ride names its card method.
                          '${categoryNameText(ride.category)} · ${ride.duration} · ${ride.distance}'
                          '${ride.record.paidByCard ? ' · ${paymentMethodText(ride.record.paymentMethod)}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF7C868D),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        // cardPayments.driverApp: the ride list says
                        // "Paid by card – collect nothing".
                        if (ride.record.paidByCard) ...[
                          const SizedBox(height: 2),
                          Text(
                            collectNothingText(
                              ride.record.appPaymentMethod ??
                                  PaidInApp.of(ride.record.tripId),
                            ),
                            key: const ValueKey<String>(
                              'history-row-paid-by-card',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1C7C54),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        ride.earnings,
                        style: const TextStyle(
                          color: Color(0xFF1F2933),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        ride.time,
                        style: const TextStyle(
                          color: Color(0xFF7C868D),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 9),
                Row(
                  children: [
                    const SizedBox(
                      height: 6,
                      width: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xFF9AA3A8),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      tripOutcomeText(ride.status),
                      style: TextStyle(
                        color: Color(0xFF5F6B72),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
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
