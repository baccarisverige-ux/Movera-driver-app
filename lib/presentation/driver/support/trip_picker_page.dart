import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/geo/street_without_number.dart';
import 'package:movera/core/history/short_trip_id.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/core/support/support_trips.dart';
import 'package:movera/core/support/trip_picker_logic.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/presentation/driver/support/support_top_bar.dart';
import 'package:movera/widgets/movera_page.dart';

/// What the trip picker closes with: the chosen trip, or no trip because
/// there is none to choose (or none could be read). Closing it by hand
/// gives nothing at all.
typedef TripPick = ({TripHistoryRecord? trip});

/// Which of his trips the list holds.
enum TripPickerStatus { all, finished, cancelled }

/// The support trip picker (driver-support-2, picture 1; calendar wtrip3).
/// One row of filters: the days, and all, finished or cancelled trips; they
/// work together. "Choose" closes the page with that trip. A driver without
/// trips is not stopped here: the page closes itself.
/// Sizes: d2.cjs px / 2.341; the rows wtrip5.cjs px / 3.069.
class TripPickerPage extends StatefulWidget {
  const TripPickerPage({
    super.key,
    this.clock,
    this.load,
    this.server,
    this.withoutTrip = false,
  });

  /// Today's clock; tests give a fixed one.
  final DateTime Function()? clock;

  /// The trips kept on this phone (default: its own), for when the server
  /// cannot be read.
  final Future<List<TripHistoryRecord>> Function()? load;

  /// The driver's trips from the server (default: the live build's).
  final LiveTripHistory? server;

  /// "Write without a trip" under the list (Safety: a trip that is going on
  /// is not in it).
  final bool withoutTrip;

  @override
  State<TripPickerPage> createState() => _TripPickerPageState();
}

/// The days a list covers: one day, a few days, or a week.
typedef PickedDays = ({DateTime from, DateTime to});

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// "14 Dec", "14–20 Dec" or "28 Nov – 4 Dec" in the driver's language.
String pickedDaysText(PickedDays days) {
  final (:from, :to) = days;
  if (_day(from) == _day(to)) return DriverDates.dayMonth(from);
  return from.year == to.year && from.month == to.month
      ? '${from.day}–${DriverDates.dayMonth(to)}'
      : '${DriverDates.dayMonth(from)} – ${DriverDates.dayMonth(to)}';
}

/// The trips of [days], newest first (C's [tripsForPicker] day by day).
List<TripHistoryRecord> tripsOnDays(
  List<TripHistoryRecord> all,
  PickedDays days, {
  required DateTime now,
}) {
  final from = _day(days.from);
  return [
    for (
      var d = _day(days.to);
      !d.isBefore(from);
      d = DateTime(d.year, d.month, d.day - 1)
    )
      ...tripsForPicker(all, OnDay(d), now: now),
  ];
}

/// Monday of the week of [day].
DateTime _monday(DateTime day) =>
    DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));

class _TripPickerPageState extends State<TripPickerPage> {
  late final _trips = SupportTrips(phone: widget.load, server: widget.server);
  List<TripHistoryRecord>? _all;

  /// The trips read for [_days]; null while they are read.
  List<TripHistoryRecord>? _ofDays;

  /// Said over the list, with "Try again".
  bool _failed = false;

  /// Null: the newest trips.
  PickedDays? _days;
  TripPickerStatus _status = TripPickerStatus.all;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final all = await _trips.newest();
    if (!mounted) return;
    if (all.isNotEmpty) {
      setState(() {
        _all = all;
        _failed = _trips.failed;
      });
    } else if (ModalRoute.of(context)?.isCurrent == true) {
      // Nothing to choose: he writes without a trip.
      Navigator.of(context).pop<TripPick>((trip: null));
    }
  }

  Future<void> _readDays(PickedDays days) async {
    setState(() {
      _days = days;
      _ofDays = null;
      _failed = false;
    });
    final trips = await _trips.on(days.from, days.to);
    if (!mounted || _days != days) return;
    setState(() {
      _ofDays = trips;
      _failed = _trips.failed;
    });
  }

  void _readAgain() {
    if (_days case final days?) {
      unawaited(_readDays(days));
      return;
    }
    setState(() {
      _all = null;
      _failed = false;
    });
    unawaited(_read());
  }

  Future<void> _pickDate() async {
    if (_all == null) return;
    final days = await showMoveraSheet<PickedDays>(
      context: context,
      title: tr.acctPickDate,
      builder: (_) => TripPickerCalendar(
        trips: (days) async => tripsOnDays(
          _ofStatus(await _trips.on(days.from, days.to)),
          days,
          now: _now,
        ),
        now: _now,
        initial: _days,
      ),
    );
    if (days == null || !mounted) return;
    await _readDays(days);
  }

  List<TripHistoryRecord> _ofStatus(List<TripHistoryRecord> all) => [
    for (final trip in all)
      if (switch (_status) {
        TripPickerStatus.all => true,
        TripPickerStatus.finished => trip.status == TripStatus.completed,
        TripPickerStatus.cancelled => trip.status != TripStatus.completed,
      })
        trip,
  ];

  @override
  Widget build(BuildContext context) {
    final days = _days;
    final all = days == null ? _all : _ofDays;
    final now = _now;
    final some = _ofStatus(all ?? const []);
    final trips = days == null
        ? tripsForPicker(some, const RecentTrips(), now: now)
        : tripsOnDays(some, days, now: now);
    final chips = [
      _FilterChip(
        key: const ValueKey('trip-picker-pick-date'),
        label: days == null ? tr.rcDateLabel : pickedDaysText(days),
        icon: MoveraIcon.calendar,
        selected: days != null,
        onTap: _pickDate,
        onClear: days == null
            ? null
            : () => setState(() {
                _days = null;
                _failed = false;
              }),
      ),
      for (final (status, label) in [
        (TripPickerStatus.all, tr.filterAll),
        (TripPickerStatus.finished, tr.tripPickerFinished),
        (TripPickerStatus.cancelled, tr.tripPickerCancelled),
      ])
        _FilterChip(
          key: ValueKey('trip-picker-status-${status.name}'),
          label: label,
          selected: _status == status,
          onTap: () => setState(() => _status = status),
        ),
    ];
    return MoveraPage(
      title: tr.tripPickerTitle,
      white: true,
      onBack: () => Navigator.of(context).maybePop(),
      onClose: () => closeSupport(context),
      body: _overLine(
        ListView(
          padding: EdgeInsets.only(
            top: 12.5,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Job 35: from text 1.6 the filters go under each other; below it
            // they are one row, which scrolls on a small phone.
            if (isLargeText(context))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15.64),
                child: Wrap(spacing: 5.1, runSpacing: 2, children: chips),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 15.64),
                child: Row(
                  children: [
                    for (final (i, chip) in chips.indexed) ...[
                      if (i > 0) const SizedBox(width: 5.1),
                      chip,
                    ],
                  ],
                ),
              ),
            if (all == null) const MoveraLoadingLine(),
            if (_failed)
              Padding(
                key: const ValueKey('trip-picker-not-read'),
                padding: const EdgeInsets.fromLTRB(15.64, 14, 15.64, 0),
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    KeepWordsText(
                      tr.couldNotLoadRideHistory,
                      style: MoveraPageText.style(
                        14.3,
                        color: MoveraTokens.of(context).label,
                      ),
                    ),
                    MoveraTextButton(
                      key: const ValueKey('trip-picker-try-again'),
                      label: tr.gateTryAgain,
                      onTap: _readAgain,
                    ),
                  ],
                ),
              ),
            if (all != null && trips.isEmpty)
              Padding(
                key: const ValueKey('trip-picker-none'),
                padding: const EdgeInsets.fromLTRB(15.64, 24, 15.64, 0),
                child: KeepWordsText(
                  tr.tripPickerNone,
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    14.3,
                    color: MoveraTokens.of(context).label,
                  ),
                ),
              ),
            for (final (i, trip) in trips.indexed)
              TripPickerRow(
                key: ValueKey('trip-picker-row-${trip.tripId}'),
                trip: trip,
                now: now,
                last: i == trips.length - 1,
                onChoose: () =>
                    Navigator.of(context).pop<TripPick>((trip: trip)),
              ),
          ],
        ),
      ),
    );
  }

  /// "Write without a trip" stays in sight under the list, however long.
  Widget _overLine(Widget list) => !widget.withoutTrip
      ? list
      : Column(
          children: [
            Expanded(child: list),
            Divider(
              height: 1,
              thickness: 1,
              color: SupportColours.of(context).pickerLine,
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15.64, 4, 15.64, 4),
                child: MoveraTextButton(
                  key: const ValueKey('trip-picker-without-trip'),
                  label: tr.supportWriteWithoutTrip,
                  onTap: () =>
                      Navigator.of(context).pop<TripPick>((trip: null)),
                ),
              ),
            ),
          ],
        );
}

/// driver-support-2 (1): one filter; 33 high in the picture, 44 to tap. The
/// chosen days have a cross that takes them away.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.onTap,
    required this.selected,
    this.icon,
    this.onClear,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final MoveraIcon? icon;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final ink = selected
        ? SupportColours.of(context).onPickerChosen
        : MoveraTokens.of(context).text;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Stack(
        children: [
          Positioned.fill(
            top: 5.5,
            bottom: 5.5,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: selected
                    ? MoveraTokens.of(context).text
                    : MoveraTokens.of(context).surface,
                shape: const StadiumBorder(),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Semantics(
                  button: true,
                  selected: selected,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: 44,
                        minWidth: 44,
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          12.8,
                          10,
                          onClear == null ? 12.8 : 0,
                          10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (icon case final icon?) ...[
                              MoveraPageIcon.thin(icon, size: 16.2, color: ink),
                              const SizedBox(width: 5.1),
                            ],
                            Flexible(
                              child: KeepWordsText(
                                label,
                                style: MoveraPageText.style(
                                  13.7,
                                  weight: FontWeight.w500,
                                  color: ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (onClear case final onClear?)
                Semantics(
                  button: true,
                  label: tr.clear,
                  child: GestureDetector(
                    key: const ValueKey('trip-picker-clear-date'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onClear,
                    child: SizedBox.square(
                      dimension: 44,
                      child: Icon(Icons.close_rounded, size: 16, color: ink),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The plain car of a trip (no colour: a trip does not hold it): the van
/// for XL, else the sedan.
String tripCarAsset(String category) =>
    RegExp(r'\bxl\b', caseSensitive: false).hasMatch(category)
    ? 'assets/images/cars/car_van.webp'
    : 'assets/images/cars/car_sedan.webp';

/// wtrip5: one trip; the car, where it ended, the day and time, the trip
/// (and how it ended), and "Choose".
class TripPickerRow extends StatelessWidget {
  const TripPickerRow({
    super.key,
    required this.trip,
    required this.now,
    required this.onChoose,
    this.last = false,
  });

  final TripHistoryRecord trip;
  final DateTime now;
  final VoidCallback onChoose;
  final bool last;

  String get _when => switch (trip.completedAt?.toLocal()) {
    null => trip.whenLabel,
    final at => '${supportDay(at, now)} • ${DriverDates.time(at)}',
  };

  /// No money: the server's row has only his earnings, not the trip's total
  /// (owner 2026-12-24: "write only the total").
  String get _tripLine => [
    shortTripId(trip.tripId),
    if (trip.status != TripStatus.completed) tripOutcomeText(trip.status),
  ].join(' • ');

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final sub = MoveraPageText.style(
      13.36,
      line: 20.2,
      color: MoveraTokens.of(context).label,
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KeepWordsText(
          streetWithoutNumber(trip.dropoff),
          style: MoveraPageText.style(
            15.64,
            weight: FontWeight.w500,
            color: MoveraTokens.of(context).text,
            line: 20.2,
            spacing: -.23,
          ),
        ),
        KeepWordsText(_when, style: sub),
        KeepWordsText(_tripLine, style: sub),
      ],
    );
    final choose = FilledButton(
      key: ValueKey('trip-picker-choose-${trip.tripId}'),
      onPressed: onChoose,
      style: FilledButton.styleFrom(
        backgroundColor: MoveraTokens.of(context).surface,
        foregroundColor: MoveraTokens.of(context).text,
        elevation: 0,
        minimumSize: const Size(44, 35.2),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: const StadiumBorder(),
      ),
      child: KeepWordsText(
        tr.tripPickerChoose,
        style: MoveraPageText.style(
          14.3,
          weight: FontWeight.w600,
          color: MoveraTokens.of(context).text,
        ),
      ),
    );
    final car = Container(
      width: 62.56,
      height: 62.56,
      decoration: BoxDecoration(
        color: SupportColours.of(context).pickerTile,
        borderRadius: BorderRadius.all(Radius.circular(9.1)),
      ),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: ExcludeSemantics(
        child: Image.asset(tripCarAsset(trip.category), width: 56),
      ),
    );
    return Semantics(
      container: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 86),
        margin: const EdgeInsets.only(left: 15.64),
        padding: const EdgeInsets.only(right: 15.64, top: 10, bottom: 10),
        decoration: BoxDecoration(
          border: last
              ? null
              : Border(
                  bottom: BorderSide(
                    color: SupportColours.of(context).pickerLine,
                    width: .98,
                  ),
                ),
        ),
        // Job 35: from text 1.6 "Choose" goes under the words.
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  car,
                  const SizedBox(height: 8),
                  words,
                  const SizedBox(height: 6),
                  choose,
                ],
              )
            : Row(
                children: [
                  car,
                  const SizedBox(width: 15),
                  Expanded(child: words),
                  const SizedBox(width: 8),
                  choose,
                ],
              ),
      ),
    );
  }
}

/// How the calendar picks: one day, a few days, or a whole week.
enum TripPickerMode { oneDay, severalDays, wholeWeek }

/// wtrip3 (right): the calendar sheet. It closes with the chosen days.
class TripPickerCalendar extends StatefulWidget {
  const TripPickerCalendar({
    super.key,
    required this.trips,
    required this.now,
    this.initial,
  });

  /// The trips of the picked days, for their number.
  final Future<List<TripHistoryRecord>> Function(PickedDays days) trips;
  final DateTime now;
  final PickedDays? initial;

  @override
  State<TripPickerCalendar> createState() => _TripPickerCalendarState();
}

class _TripPickerCalendarState extends State<TripPickerCalendar> {
  TripPickerMode _mode = TripPickerMode.oneDay;
  DateTime? _from;
  DateTime? _to;
  late DateTime _month;

  /// How many trips [_counted] hold; null while it is not known.
  int? _count;
  PickedDays? _counted;

  void _countAgain() {
    final days = _picked;
    if (days == _counted) return;
    _counted = days;
    _count = null;
    if (days == null) return;
    unawaited(() async {
      final trips = await widget.trips(days);
      if (mounted && _counted == days) setState(() => _count = trips.length);
    }());
  }

  DateTime get _today => _day(widget.now);

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _from = initial?.from;
    _to = initial?.to;
    if (initial != null && _day(initial.from) != _day(initial.to)) {
      _mode = TripPickerMode.severalDays;
    }
    final shown = initial?.to ?? _today;
    _month = DateTime(shown.year, shown.month);
  }

  void _tap(DateTime day) => setState(() {
    switch (_mode) {
      case TripPickerMode.oneDay:
        _from = _to = day;
      case TripPickerMode.severalDays:
        if (_from == null || _to != null) {
          _from = day;
          _to = null;
        } else if (day.isBefore(_from!)) {
          _to = _from;
          _from = day;
        } else {
          _to = day;
        }
      case TripPickerMode.wholeWeek:
        final monday = _monday(day);
        final sunday = DateTime(monday.year, monday.month, monday.day + 6);
        _from = monday;
        _to = sunday.isAfter(_today) ? _today : sunday;
    }
  });

  /// Last week is one tap.
  PickedDays get _lastWeek {
    final monday = _monday(_today);
    return (
      from: DateTime(monday.year, monday.month, monday.day - 7),
      to: DateTime(monday.year, monday.month, monday.day - 1),
    );
  }

  bool get _isLastWeek => _picked == _lastWeek;

  void _pickLastWeek() => setState(() {
    _mode = TripPickerMode.wholeWeek;
    final week = _lastWeek;
    _from = week.from;
    _to = week.to;
    _month = DateTime(week.to.year, week.to.month);
  });

  void _setMode(TripPickerMode mode) => setState(() {
    _mode = mode;
    _from = _to = null;
  });

  PickedDays? get _picked =>
      _from == null ? null : (from: _from!, to: _to ?? _from!);

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    _countAgain();
    final count = _count;
    final canNext = DateTime(
      _month.year,
      _month.month + 1,
    ).isBefore(DateTime(_today.year, _today.month + 1));
    final first = DateTime(_month.year, _month.month);
    final lead = first.weekday - DateTime.monday;
    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = <DateTime?>[
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= daysIn; d++) DateTime(_month.year, _month.month, d),
    ];
    // The week's first letters, Monday first, in the driver's language.
    final letters = [
      for (var i = 0; i < 7; i++)
        DriverDates.weekdayShort(
          DateTime(2026, 12, 14 + i),
        ).characters.first.toUpperCase(),
    ];
    // The day grid uses 4 pt sides, so a day is 44 wide even on a 320
    // phone; the rest keeps the page's 15.64.
    const side = EdgeInsets.symmetric(horizontal: 11.64);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: side,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 5.9,
              runSpacing: 5.9,
              children: [
                for (final (mode, label) in [
                  (TripPickerMode.oneDay, tr.tripPickerOneDay),
                  (TripPickerMode.severalDays, tr.tripPickerSeveralDays),
                  (TripPickerMode.wholeWeek, tr.tripPickerWholeWeek),
                ])
                  _ModeChip(
                    label: label,
                    selected: _mode == mode && !_isLastWeek,
                    onTap: () => _setMode(mode),
                  ),
                _ModeChip(
                  key: const ValueKey('trip-picker-previous-week'),
                  label: tr.payoutPrevWeek,
                  selected: _isLastWeek,
                  onTap: _pickLastWeek,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              IconButton(
                tooltip: tr.back,
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                ),
                icon: MoveraStrokeIcon(
                  MoveraStroke.back,
                  size: 20.5,
                  color: MoveraTokens.of(context).text,
                ),
              ),
              Expanded(
                child: KeepWordsText(
                  DriverDates.monthNameYear(_month),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    16.3,
                    weight: FontWeight.w600,
                    color: MoveraTokens.of(context).text,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('trip-picker-next-month'),
                tooltip: MaterialLocalizations.of(context).nextMonthTooltip,
                onPressed: canNext
                    ? () => setState(
                        () => _month = DateTime(_month.year, _month.month + 1),
                      )
                    : null,
                icon: MoveraStrokeIcon.chevron(
                  size: 20.5,
                  color: canNext
                      ? MoveraTokens.of(context).text
                      : MoveraTokens.of(context).textMuted,
                ),
              ),
            ],
          ),
          Row(
            children: [
              for (final l in letters)
                Expanded(
                  child: ExcludeSemantics(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 22.8),
                      child: Center(
                        heightFactor: 1,
                        child: Text(
                          l,
                          style: MoveraPageText.style(
                            12,
                            color: MoveraTokens.of(context).textSecond,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          for (var row = 0; row * 7 < cells.length; row++)
            Padding(
              padding: const EdgeInsets.only(top: .3),
              child: Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: _dayCell(
                        row * 7 + col < cells.length
                            ? cells[row * 7 + col]
                            : null,
                        col,
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 13),
          if (picked != null)
            KeepWordsText(
              count == null
                  ? pickedDaysText(picked)
                  : tr.tripPickerRange(pickedDaysText(picked), count),
              textAlign: TextAlign.center,
              style: MoveraPageText.style(
                14.3,
                color: MoveraTokens.of(context).label,
              ),
            ),
          const SizedBox(height: 18),
          MoveraButton(
            key: const ValueKey('trip-picker-show'),
            label: picked != null && count == null
                ? tr.tripPickerChoose
                : tr.tripPickerShow(count ?? 0),
            onTap: picked == null
                ? null
                : () => Navigator.of(context).pop(picked),
          ),
        ],
      ),
    );
  }

  Widget _dayCell(DateTime? day, int col) {
    if (day == null) return const SizedBox(height: 44);
    final future = day.isAfter(_today);
    final from = _from == null ? null : _day(_from!);
    final to = _to == null ? from : _day(_to!);
    final isFrom = from != null && day == from;
    final isTo = to != null && day == to;
    final inside =
        from != null &&
        to != null &&
        !day.isBefore(from) &&
        !day.isAfter(to) &&
        from != to;
    final band = SupportColours.of(context).pickerBand;
    final ink = future
        ? SupportColours.of(context).pickerDayOff
        : (isFrom || isTo)
        ? SupportColours.of(context).onBrand
        : MoveraTokens.of(context).text;
    return Semantics(
      button: !future,
      selected: isFrom || isTo || inside,
      label: DriverDates.dayMonthYear(day),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey(
          'trip-picker-day-${day.year}-'
          '${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}',
        ),
        onTap: future ? null : () => _tap(day),
        child: SizedBox(
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (inside)
                Positioned.fill(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ColoredBox(
                          color: isFrom ? Colors.transparent : band,
                        ),
                      ),
                      Expanded(
                        child: ColoredBox(
                          color: isTo ? Colors.transparent : band,
                        ),
                      ),
                    ],
                  ),
                ),
              if (isFrom || isTo)
                Container(
                  width: 37.8,
                  height: 37.8,
                  decoration: BoxDecoration(
                    color: MoveraTokens.of(context).brand,
                    shape: BoxShape.circle,
                  ),
                ),
              Text(
                '${day.day}',
                style: MoveraPageText.style(
                  14.66,
                  weight: FontWeight.w500,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// wtrip3: "One day", "Several days", "Whole week"; the chosen one dark.
class _ModeChip extends StatelessWidget {
  const _ModeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = selected
        ? SupportColours.of(context).onPickerChosen
        : MoveraTokens.of(context).text;
    return Semantics(
      selected: selected,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: selected
              ? MoveraTokens.of(context).text
              : MoveraTokens.of(context).surface,
          foregroundColor: ink,
          elevation: 0,
          minimumSize: const Size(44, 30),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: const StadiumBorder(),
        ),
        child: KeepWordsText(
          label,
          style: MoveraPageText.style(
            13.36,
            weight: FontWeight.w500,
            color: ink,
          ),
        ),
      ),
    );
  }
}
