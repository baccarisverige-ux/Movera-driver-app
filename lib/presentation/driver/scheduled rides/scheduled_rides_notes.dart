part of 'scheduled_rides.dart';

// Notes on the Scheduled rides screen: paused or off (Q11), clashing rides
// left out (Q9), reminders and backup (Q10), and the cancel rules (Q11).

/// "22 Oct" ("22 oct.", "22 okt.").
String _dayMonth(DateTime time) => DriverDates.dayMonth(time);

/// "07:15", "tomorrow 07:15" or "22 Oct 07:15", seen from [now].
@visibleForTesting
String scheduledTimeFrom(DateTime time, DateTime now) => _timeFrom(time, now);

String _timeFrom(DateTime time, DateTime now) {
  // Calendar days, counted in UTC: a local day can be 23 h (spring DST).
  final days = DateTime.utc(
    time.year,
    time.month,
    time.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final clock = clockLabel(time);
  return days == 0
      ? clock
      : days == 1
      ? tr.tomorrowAtClock(clock)
      : '${_dayMonth(time)} $clock';
}

/// The late-cancel window in hours as the language writes it: "1", "1.5"
/// ("1,5" in French and Swedish).
String _lateCancelHours() {
  final hours = ScheduledRideRules.current.driverLateCancelHours;
  if (hours == hours.roundToDouble()) return '${hours.round()}';
  return '$hours'.replaceAll('.', tr.navDecimalMark);
}

/// "Free cancel until 06:40." or "Late cancel: under 1 h to pickup."
String _freeCancelLine(ReservationRequestPreview? ride) {
  final until = ScheduledRideStore.freeCancelUntil(ride);
  final hours = _lateCancelHours();
  if (until == null) {
    return tr.schedFreeCancelHoursBefore(hours);
  }
  if (ScheduledRideStore.isLateCancel(ride)) {
    return tr.schedLateCancelUnder(hours);
  }
  return tr.schedFreeCancelUntil(_timeFrom(until, ScheduledRideStore._now));
}

/// A short note with an icon, in the card style of the list.
class _ScheduledNote extends StatelessWidget {
  const _ScheduledNote({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.warn = false,
  });

  final MoveraIcon icon;
  final String title;
  final String body;

  /// Something stops him: the icon is amber.
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(12.4),
      ),
      child: _NoteWords(icon: icon, title: title, body: body, warn: warn),
    );
  }
}

/// An icon, a title and a grey text under it.
class _NoteWords extends StatelessWidget {
  const _NoteWords({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.warn = false,
  });

  final MoveraIcon icon;
  final String title;
  final String body;
  final bool warn;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      MoveraPageIcon(
        icon,
        color: warn
            ? MoveraTokens.of(context).warning
            : MoveraTokens.of(context).icon,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeepWordsText(
              title,
              style: MoveraPageText.row.copyWith(
                color: MoveraTokens.of(context).text,
              ),
            ),
            const SizedBox(height: 1),
            KeepWordsText(
              body,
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

/// Scheduled rides are paused by the late-cancel rule, or admin turned
/// them off for this driver or the whole zone: no requests are listed.
class _BlockNotice extends StatelessWidget {
  const _BlockNotice({required this.block});

  final ScheduledRidesBlock block;

  @override
  Widget build(BuildContext context) {
    final until = block.until;
    final rules = ScheduledRideRules.current;
    final title = block.byAdmin
        ? until == null
              ? tr.schedRidesAreOff
              : tr.schedRidesOffUntil(_dayMonth(until))
        : tr.schedRidesPausedUntil(until == null ? '' : _dayMonth(until));
    final body = block.zoneOff
        ? tr.schedOffInYourArea
        : block.byAdmin
        ? tr.schedTurnedOffByMovera
        : tr.schedLateCancelsInDays(
            '${rules.lateCancelLimit}',
            '${rules.lateCancelPeriodDays}',
          );
    return _ScheduledNote(
      key: const ValueKey<String>('scheduled-block-notice'),
      icon: block.byAdmin ? MoveraIcon.closeCircle : MoveraIcon.moonSleep,
      title: title,
      body: body,
      warn: true,
    );
  }
}

/// driver-r5-46: builds [child] again when [ride]'s free cancel ends, so a
/// sheet opened just before shows the late-cancel terms the confirmation
/// will count (they were read once, at the first build).
class _AtFreeCancelEnd extends StatefulWidget {
  const _AtFreeCancelEnd({required this.ride, required this.child});

  final ReservationRequestPreview? ride;
  final Widget Function() child;

  @override
  State<_AtFreeCancelEnd> createState() => _AtFreeCancelEndState();
}

class _AtFreeCancelEndState extends State<_AtFreeCancelEnd> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final until = ScheduledRideStore.freeCancelUntil(widget.ride);
    if (until != null && !ScheduledRideStore.isLateCancel(widget.ride)) {
      _timer = Timer(ScheduledClock.instance.realUntil(until), () {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child();
}

/// In the cancel sheet: until when it is free and that a late cancel
/// counts. Drivers never pay.
class _CancelRulesBox extends StatelessWidget {
  const _CancelRulesBox({this.ride});

  final ReservationRequestPreview? ride;

  @override
  Widget build(BuildContext context) {
    final late = ScheduledRideStore.isLateCancel(ride);
    final hours = _lateCancelHours();
    return _NoteWords(
      key: const ValueKey<String>('scheduled-cancel-rules'),
      icon: MoveraIcon.clockCircle,
      warn: late,
      title: _freeCancelLine(ride).replaceAll(RegExp(r'\.$'), ''),
      body: late
          ? tr.schedNeverPayLateCounts
          : tr.schedNeverPayUnderHours(hours),
    );
  }
}

/// In the confirmation: this cancel is late, and whether it pauses
/// Scheduled rides.
class _LateCancelWarning extends StatelessWidget {
  const _LateCancelWarning({this.ride});

  final ReservationRequestPreview? ride;

  @override
  Widget build(BuildContext context) {
    final rules = ScheduledRideRules.current;
    final count = ScheduledRideStore.lateCancelsInPeriod() + 1;
    // Admin's "on" for this driver skips the pause (driver-r5-41).
    final pauses =
        count >= rules.lateCancelLimit &&
        !ScheduledRideStore._driverAccess.onAt(ScheduledRideStore._now) &&
        ScheduledRideStore.pausedUntil(ScheduledRideStore._now) == null;
    final until = ScheduledRideStore._now.add(Duration(days: rules.pauseDays));
    return Text(
      pauses
          ? tr.schedLateCancelPauses(
              '$count',
              '${rules.lateCancelPeriodDays}',
              _dayMonth(until),
            )
          : tr.schedLateCancelCounts,
      key: const ValueKey<String>('scheduled-late-cancel'),
      style: MoveraPageText.style(
        14,
        weight: FontWeight.w500,
        color: MoveraTokens.of(context).warning,
        line: 19.7,
      ),
    );
  }
}
