import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/trip_picker_logic.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// The support trip picker, driver new design P2 (wtrip5; calendar wtrip3,
/// right). The driver's recent trips, the week before this one, or chosen
/// days; "Choose" closes the page with that trip (null: closed without a
/// trip; owner 24 Dec: the trip itself, not only its id). It only picks: "Problem with a ride" (C) opens it and sends the
/// id with the ticket (POST /support/tickets tripId, contract 0.18.226).
/// Sizes: wtrip5.cjs / wtrip3.cjs, px / 3.069.
class TripPickerPage extends StatefulWidget {
  const TripPickerPage({super.key, this.clock, this.load, this.server});

  /// Today's clock; tests give a fixed one.
  final DateTime Function()? clock;

  /// The trips kept on this phone (default: this phone's trip history).
  final Future<List<TripHistoryRecord>> Function()? load;

  /// SC-5 (owner 24 Dec 12:38): the driver's rides from the server, `GET
  /// /driver/trips` as Ride history reads them, so an old ride is pickable
  /// on a new phone. Null: the live build's (none in a build without a
  /// server).
  final LiveTripHistory? server;

  /// Pages read: the recent trips, last week and the calendar's weeks.
  static const maxServerPages = 10;

  @override
  State<TripPickerPage> createState() => _TripPickerPageState();
}

/// The days a list covers: one day, a few days, or a week.
typedef PickedDays = ({DateTime from, DateTime to});

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// "14 Dec" or "14 Dec – 20 Dec" in the driver's language.
String pickedDaysText(PickedDays days) => _day(days.from) == _day(days.to)
    ? DriverDates.dayMonth(days.from)
    : '${DriverDates.dayMonth(days.from)} – ${DriverDates.dayMonth(days.to)}';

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
  List<TripHistoryRecord>? _all;

  /// Null: the recent trips.
  PickedDays? _days;
  bool _previousWeek = false;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _read();
  }

  /// The server's list could not be read: said so, with Try again.
  bool _failed = false;

  Future<void> _read() async {
    final phone = await (widget.load ?? PrefsTripHistoryRepository().list)();
    final live = widget.server ?? LiveDriverServices.instance?.tripHistory;
    var server = const <TripHistoryRecord>[];
    var failed = false;
    if (live != null) {
      final rows = <TripHistoryRecord>[];
      final since = DateTime(_now.year, _now.month, _now.day - 35);
      try {
        String? cursor;
        for (var i = 0; i < TripPickerPage.maxServerPages; i++) {
          final page = await live.page(cursor: cursor);
          rows.addAll(page.items);
          cursor = page.nextCursor;
          final oldest = page.items.isEmpty
              ? null
              : page.items.last.completedAt;
          if (cursor == null || (oldest != null && oldest.isBefore(since))) {
            break;
          }
        }
      } catch (_) {
        failed = true;
      }
      server = rows;
    }
    if (!mounted) return;
    setState(() {
      _failed = failed;
      _all = LiveTripHistory.merge(server: server, phone: phone);
    });
  }

  void _readAgain() {
    setState(() {
      _all = null;
      _failed = false;
    });
    unawaited(_read());
  }

  PickedDays get _lastWeek {
    final monday = _monday(_day(_now));
    return (
      from: DateTime(monday.year, monday.month, monday.day - 7),
      to: DateTime(monday.year, monday.month, monday.day - 1),
    );
  }

  void _togglePreviousWeek() => setState(() {
    _previousWeek = !_previousWeek;
    _days = null;
  });

  Future<void> _pickDate() async {
    final all = _all ?? const <TripHistoryRecord>[];
    final days = await showMoveraSheet<PickedDays>(
      context: context,
      title: tr.acctPickDate,
      builder: (_) => TripPickerCalendar(
        trips: all,
        now: _now,
        initial: _days ?? (_previousWeek ? _lastWeek : null),
      ),
    );
    if (days == null || !mounted) return;
    setState(() {
      _days = days;
      _previousWeek = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final now = _now;
    final days = _days ?? (_previousWeek ? _lastWeek : null);
    final trips = all == null
        ? const <TripHistoryRecord>[]
        : days == null
        ? tripsForPicker(all, const RecentTrips(), now: now)
        : _previousWeek
        ? tripsForPicker(all, const PreviousWeek(), now: now)
        : tripsOnDays(all, days, now: now);
    final buttons = [
      _PillButton(
        key: const ValueKey('trip-picker-previous-week'),
        label: tr.payoutPrevWeek,
        selected: _previousWeek,
        onTap: _togglePreviousWeek,
      ),
      _PillButton(
        key: const ValueKey('trip-picker-pick-date'),
        label: tr.acctPickDate,
        icon: MoveraIcon.calendar,
        selected: _days != null,
        onTap: _pickDate,
      ),
    ];
    return MoveraPage(
      title: tr.tripPickerTitle,
      white: true,
      onBack: () => Navigator.of(context).maybePop(),
      body: ListView(
        padding: EdgeInsets.only(
          top: 15.64,
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15.64),
            // Job 35: from text 1.6 the two buttons go under each other.
            child: isLargeText(context)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      buttons[0],
                      const SizedBox(height: 7.82),
                      buttons[1],
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: buttons[0]),
                      const SizedBox(width: 7.82),
                      Expanded(child: buttons[1]),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15.64, 13, 15.64, 2),
            child: Semantics(
              header: true,
              child: KeepWordsText(
                days == null
                    ? tr.tripPickerLatest
                    : tr.tripPickerRange(pickedDaysText(days), trips.length),
                textKey: const ValueKey('trip-picker-label'),
                style: MoveraPageText.style(
                  13.36,
                  line: 19,
                  color: MoveraPageColors.label,
                ),
              ),
            ),
          ),
          if (all == null) const MoveraLoadingLine(),
          if (_failed)
            Padding(
              padding: const EdgeInsets.fromLTRB(15.64, 12, 15.64, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    tr.couldNotLoadRideHistory,
                    style: MoveraPageText.style(
                      15,
                      color: MoveraPageColors.red,
                    ),
                  ),
                  MoveraTextButton(
                    key: const ValueKey('trip-picker-try-again'),
                    label: tr.gateTryAgain,
                    onTap: _readAgain,
                  ),
                ],
              ),
            )
          else if (all != null && trips.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(15.64, 12, 15.64, 4),
              child: KeepWordsText(
                tr.noCompletedRidesInThisPeriod,
                style: MoveraPageText.style(15, color: MoveraPageColors.second),
              ),
            ),
          for (final (i, trip) in trips.indexed)
            TripPickerRow(
              key: ValueKey('trip-picker-row-${trip.tripId}'),
              trip: trip,
              now: now,
              last: i == trips.length - 1,
              onChoose: () => Navigator.of(context).pop(trip),
            ),
        ],
      ),
    );
  }
}

/// wtrip5: "Previous week" and "Pick a date", grey pills.
class _PillButton extends StatelessWidget {
  const _PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.selected = false,
  });

  final String label;
  final VoidCallback onTap;
  final MoveraIcon? icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Colors.white : MoveraPageColors.ink;
    return Semantics(
      selected: selected,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: selected
              ? MoveraPageColors.ink
              : MoveraPageColors.body,
          foregroundColor: ink,
          elevation: 0,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final icon?) ...[
              MoveraPageIcon.thin(icon, size: 18.9, color: ink),
              const SizedBox(width: 5.9),
            ],
            Flexible(
              child: KeepWordsText(
                label,
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  15,
                  weight: FontWeight.w600,
                  spacing: -.16,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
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

/// wtrip5: one trip; the car, where it ended, the day and time, the fare
/// and the trip (or how it ended), and "Choose".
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

  String get _when {
    final at = trip.completedAt;
    if (at == null) return trip.whenLabel;
    final local = at.toLocal();
    final day = switch (tripPickerDay(at, now: now)) {
      TripPickerDay.today => tr.today,
      TripPickerDay.yesterday => tr.yesterday,
      TripPickerDay.earlier => DriverDates.dayMonth(local),
    };
    return '$day • ${DriverDates.time(local)}';
  }

  String get _fareLine => trip.status == TripStatus.completed
      ? '${trip.fare} • ${trip.tripId}'
      : '${trip.fare} • ${tripOutcomeText(trip.status)}';

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final sub = MoveraPageText.style(
      13.36,
      line: 20.2,
      color: MoveraPageColors.label,
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KeepWordsText(
          trip.dropoff,
          style: MoveraPageText.style(
            15.64,
            weight: FontWeight.w500,
            line: 20.2,
            spacing: -.23,
          ),
        ),
        KeepWordsText(_when, style: sub),
        KeepWordsText(_fareLine, style: sub),
      ],
    );
    final choose = FilledButton(
      key: ValueKey('trip-picker-choose-${trip.tripId}'),
      onPressed: onChoose,
      style: FilledButton.styleFrom(
        backgroundColor: MoveraPageColors.body,
        foregroundColor: MoveraPageColors.ink,
        elevation: 0,
        minimumSize: const Size(44, 35.2),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: const StadiumBorder(),
      ),
      child: KeepWordsText(
        tr.tripPickerChoose,
        style: MoveraPageText.style(14.3, weight: FontWeight.w600),
      ),
    );
    final car = Container(
      width: 62.56,
      height: 62.56,
      decoration: const BoxDecoration(
        color: Color(0xFFEEF0F4),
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
              : const Border(
                  bottom: BorderSide(color: Color(0xFFE9EBEF), width: .98),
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

  final List<TripHistoryRecord> trips;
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

  void _setMode(TripPickerMode mode) => setState(() {
    _mode = mode;
    _from = _to = null;
  });

  PickedDays? get _picked =>
      _from == null ? null : (from: _from!, to: _to ?? _from!);

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    final count = picked == null
        ? 0
        : tripsOnDays(widget.trips, picked, now: widget.now).length;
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
                    selected: _mode == mode,
                    onTap: () => _setMode(mode),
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
                icon: const MoveraStrokeIcon(
                  MoveraStroke.back,
                  size: 20.5,
                  color: MoveraPageColors.ink,
                ),
              ),
              Expanded(
                child: KeepWordsText(
                  DriverDates.monthNameYear(_month),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(16.3, weight: FontWeight.w600),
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
                  color: canNext ? MoveraPageColors.ink : MoveraPageColors.off,
                ),
              ),
            ],
          ),
          Row(
            children: [
              for (final l in letters)
                Expanded(
                  child: ExcludeSemantics(
                    child: SizedBox(
                      height: 22.8,
                      child: Center(
                        child: Text(
                          l,
                          style: MoveraPageText.style(
                            12,
                            color: MoveraPageColors.second,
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
              tr.tripPickerRange(pickedDaysText(picked), count),
              textAlign: TextAlign.center,
              style: MoveraPageText.style(14.3, color: MoveraPageColors.label),
            ),
          const SizedBox(height: 18),
          MoveraButton(
            key: const ValueKey('trip-picker-show'),
            label: tr.tripPickerShow(count),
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
    const band = Color(0xFFE1F0FF);
    final ink = future
        ? const Color(0xFFB9BEC7)
        : (isFrom || isTo)
        ? Colors.white
        : MoveraPageColors.ink;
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
                  decoration: const BoxDecoration(
                    color: MoveraPageColors.blue,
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
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Colors.white : MoveraPageColors.ink;
    return Semantics(
      selected: selected,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: selected
              ? MoveraPageColors.ink
              : MoveraPageColors.body,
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
