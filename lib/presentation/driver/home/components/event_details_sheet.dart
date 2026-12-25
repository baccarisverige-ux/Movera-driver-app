import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/core/events/driver_events.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/home/components/event_icons.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// G4-F6 (owner "when clic see all details"): what a tap on an event's
/// icon on the Home map shows: the title, whether it is on now or when it
/// starts, the time on the phone's clock, the place, the description and
/// the pickup note. The texts come from the server in the driver's
/// language; the labels are the app's (sv / fr / en, contract v0.18.6
/// `dispatchTools.events.texts`).
Future<void> showEventDetails(
  BuildContext context,
  DriverEvent event, {
  DateTime? now,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0xAD05080B),
  builder: (_) => EventDetailsSheet(event: event, now: now),
);

class EventDetailsSheet extends StatelessWidget {
  const EventDetailsSheet({super.key, required this.event, this.now});

  final DriverEvent event;

  /// "Now" for the status line; the phone's clock by default.
  final DateTime? now;

  /// "18:00" on the phone's clock.
  static String clock(DateTime time) => DriverDates.time(time.toLocal());

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// "18:00" today, else "Fri 31 Oct 18:00" in the app's language.
  static String startLabel(DateTime start, DateTime now) {
    final local = start.toLocal();
    if (_sameDay(local, now.toLocal())) return clock(local);
    return '${DriverDates.weekdayDayMonth(local)} ${clock(local)}';
  }

  /// "Fri 31 Oct · 18:00–22:30" (both days when it ends on another day).
  static String timeRange(DriverEvent event) {
    final start = event.startsAt.toLocal();
    final end = event.endsAt.toLocal();
    final from = '${DriverDates.weekdayDayMonth(start)} · ${clock(start)}';
    return _sameDay(start, end)
        ? '$from–${clock(end)}'
        : '$from – ${DriverDates.weekdayDayMonth(end)} · ${clock(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final at = now ?? DateTime.now();
    final running = event.runningAt(at);
    final status = running
        ? tr.eventRunning
        : tr.eventStarts(startLabel(event.startsAt, at));
    final note = event.pickupNote;
    final rows = [
      _row(EventIcon.time, timeRange(event)),
      if (event.name != event.title) _row(EventIcon.place, event.name),
      if (event.description.isNotEmpty)
        _row(EventIcon.people, event.description),
      if (note != null)
        _row(
          EventIcon.pickup,
          note,
          label: tr.eventPickupNote,
          key: const ValueKey<String>('event-details-pickup'),
        ),
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: RideLetters(
        child: Material(
          key: ValueKey<String>('event-details-${event.eventId}'),
          color: RideSheet.grey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _head(status),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16.2,
                    14.9,
                    16.2,
                    14 + math.max(6, MediaQuery.paddingOf(context).bottom),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, row) in rows.indexed) ...[
                          if (i > 0)
                            const Padding(
                              padding: EdgeInsetsDirectional.only(start: 48),
                              child: SizedBox(
                                height: .7,
                                child: ColoredBox(color: Color(0xFFECEEF2)),
                              ),
                            ),
                          row,
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(String status) => ColoredBox(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(17.5, 8.7, 17.5, 15.7),
      child: Column(
        children: [
          const RideQuestionGrip(36.7, 3.5, Color(0xFFDDE0E6)),
          const SizedBox(height: 17.5),
          Row(
            children: [
              const EventSheetMark(),
              const SizedBox(width: 14.9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: KeepWordsText(event.title, style: _title),
                    ),
                    const SizedBox(height: 6.1),
                    DecoratedBox(
                      key: const ValueKey<String>('event-details-status'),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE3F1FF),
                        borderRadius: BorderRadius.circular(13.1),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.5,
                          vertical: 4.4,
                        ),
                        child: KeepWordsText(status, style: _status),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _row(EventIcon icon, String text, {String? label, Key? key}) =>
      Padding(
        key: key,
        padding: const EdgeInsets.fromLTRB(15.7, 12.2, 14.9, 12.2),
        child: Row(
          children: [
            icon.draw(),
            const SizedBox(width: 12.2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (label != null) ...[
                    Text(label, style: _label),
                    const SizedBox(height: 1.7),
                  ],
                  KeepWordsText(text, style: _text),
                ],
              ),
            ),
          ],
        ),
      );

  // The picture's px x 402 / 920.
  static final _title = MoveraPageText.style(
    19.7,
    weight: FontWeight.w700,
    line: 22.7,
    spacing: -.44,
  );
  static final _status = MoveraPageText.style(
    13.1,
    weight: FontWeight.w700,
    color: const Color(0xFF0576DB),
    line: 15.8,
  );
  static final _text = MoveraPageText.style(
    15.3,
    weight: FontWeight.w500,
    line: 19.7,
    spacing: -.13,
  );
  static final _label = MoveraPageText.style(
    12.2,
    color: const Color(0xFF737984),
    line: 14.8,
  );
}
