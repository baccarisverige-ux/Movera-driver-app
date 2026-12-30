import 'package:flutter/material.dart';
import 'package:movera/core/events/driver_events.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/navigation_app.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/home/components/event_icons.dart';
import 'package:movera/presentation/driver/home/components/straight_sheet.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:url_launcher/url_launcher.dart';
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
  bool drive = true,
  Future<bool> Function(Uri uri)? launch,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0xAD05080B),
  builder: (_) =>
      EventDetailsSheet(event: event, now: now, drive: drive, launch: launch),
);

class EventDetailsSheet extends StatefulWidget {
  const EventDetailsSheet({
    super.key,
    required this.event,
    this.now,
    this.drive = true,
    this.launch,
  });

  final DriverEvent event;

  /// "Now" for the status line; the phone's clock by default.
  final DateTime? now;

  /// "Drive there": the way to the event's point in the driver's own map
  /// app (Trip settings), as the trip's map button; false during a trip.
  /// It changes neither his online state nor his Destination.
  final bool drive;
  final Future<bool> Function(Uri uri)? launch;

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
  State<EventDetailsSheet> createState() => _EventDetailsSheetState();
}

class _EventDetailsSheetState extends State<EventDetailsSheet> {
  bool _busy = false;
  NavigationApp? _failed;

  Future<void> _drive() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = null;
    });
    // Read at the tap: no trip screen may have read it since the start.
    final app = await NavigationAppSetting.load();
    final to = widget.event.location;
    final uri = app.directionsTo(to.latitude, to.longitude);
    var opened = false;
    try {
      opened =
          await (widget.launch?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = opened ? null : app;
    });
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final at = widget.now ?? DateTime.now();
    final running = event.runningAt(at);
    final status = running
        ? tr.eventRunning
        : EventDetailsSheet._sameDay(event.startsAt.toLocal(), at.toLocal())
        ? tr.eventStartAt(EventDetailsSheet.clock(event.startsAt))
        : tr.eventStarts(EventDetailsSheet.startLabel(event.startsAt, at));
    final note = event.pickupNote;
    return StraightSheet(
      sheetKey: ValueKey<String>('event-details-${event.eventId}'),
      maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      bottom: 2.7,
      footer: widget.drive ? _button() : null,
      head: _head(status),
      rows: [
        StraightSheetRow(
          EventIcon.time.draw(),
          EventDetailsSheet.timeRange(event),
        ),
        if (event.name != event.title)
          StraightSheetRow(EventIcon.place.draw(), event.name),
        if (event.description.isNotEmpty)
          StraightSheetRow(EventIcon.people.draw(), event.description),
        if (note != null)
          StraightSheetRow(
            EventIcon.pickup.draw(),
            note,
            label: tr.eventPickupNote,
            key: const ValueKey<String>('event-details-pickup'),
          ),
      ],
    );
  }

  Widget _button() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_failed case final app?)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            app == NavigationApp.waze
                ? tr.wazeIsUnavailable
                : tr.googleMapsIsUnavailable,
            key: const ValueKey<String>('event-details-drive-failed'),
            textAlign: TextAlign.center,
            style: StraightSheet.label(
              context,
            ).copyWith(color: MoveraTokens.of(context).contentRed),
          ),
        ),
      RideQuestionPill(
        key: const ValueKey<String>('event-details-drive'),
        label: tr.eventDriveThere,
        color: RideSheet.blue,
        fontSize: 16.2,
        weight: FontWeight.w700,
        onTap: _busy ? null : _drive,
      ),
    ],
  );

  Widget _head(String status) => Padding(
    padding: const EdgeInsets.fromLTRB(17.5, 8.7, 17.5, 15.7),
    child: Column(
      children: [
        RideQuestionGrip(36.7, 3.5, MoveraTokens.of(context).startGrip),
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
                    child: KeepWordsText(
                      widget.event.title,
                      style: StraightSheet.title(context),
                    ),
                  ),
                  const SizedBox(height: 6.1),
                  DecoratedBox(
                    key: const ValueKey<String>('event-details-status'),
                    decoration: BoxDecoration(
                      color: MoveraTokens.of(context).greyButton,
                      borderRadius: BorderRadius.circular(13.1),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10.5,
                        vertical: 4.4,
                      ),
                      child: KeepWordsText(status, style: _status(context)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );

  static TextStyle _status(BuildContext context) => MoveraPageText.style(
    13.1,
    weight: FontWeight.w700,
    color: MoveraTokens.of(context).rideInk,
    line: 15.8,
  );
}
