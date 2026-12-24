part of 'scheduled_rides.dart';

// Base job B8 (2026-11-04): moved word for word out of scheduled_rides.dart
// (no behaviour change).

class _CancelReasonSheet extends StatefulWidget {
  const _CancelReasonSheet({this.ride});

  /// The ride being cancelled, for its free-cancel time.
  final ReservationRequestPreview? ride;

  @override
  State<_CancelReasonSheet> createState() => _CancelReasonSheetState();
}

class _CancelReasonSheetState extends State<_CancelReasonSheet> {
  CancelReason? _selected;

  /// Q21: from the admin's list for this country and language.
  List<CancelReason> get _reasons =>
      CancelReasons.current.of(CancelReasonGroup.scheduled);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MoveraNotice(tr.chooseBestReason),
      const SizedBox(height: 11),
      MoveraInset(
        child: _AtFreeCancelEnd(
          ride: widget.ride,
          child: () => _CancelRulesBox(ride: widget.ride),
        ),
      ),
      const SizedBox(height: 12),
      MoveraBand(
        separator: MoveraSeparator.text,
        bottomLine: false,
        children: [
          for (final reason in _reasons)
            MoveraCheckRow(
              title: reason.title,
              selected: reason == _selected,
              onTap: () => setState(() => _selected = reason),
            ),
        ],
      ),
      const SizedBox(height: 8),
      MoveraButtons([
        MoveraButton(
          label: tr.navContinue,
          onTap: _selected == null
              ? null
              : () => _popScheduledRoute(context, _selected),
        ),
      ]),
    ],
  );
}

class _CancelConfirmationSheet extends StatelessWidget {
  const _CancelConfirmationSheet({required this.reason, this.ride});

  final CancelReason reason;
  final ReservationRequestPreview? ride;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MoveraInset(
        child: KeepWordsText(reason.title, style: MoveraPageText.row),
      ),
      if (ScheduledRideStore.isLateCancel(ride)) ...[
        const SizedBox(height: 10),
        MoveraInset(child: _LateCancelWarning(ride: ride)),
      ],
      if ((ride?.id ?? '').isEmpty) ...[
        const SizedBox(height: 8),
        MoveraNotice(tr.schedRemovesSample),
      ],
      const SizedBox(height: 18),
      MoveraButtons([
        MoveraButton.red(
          label: tr.schedCancelReservation,
          onTap: () => _popScheduledRoute(context, true),
        ),
        MoveraButton.white(
          label: tr.schedKeepReservation,
          onTap: () => _popScheduledRoute(context, false),
        ),
      ]),
    ],
  );
}

/// The real map of a live booking (v0.18.179, owner 2026-11-28): the
/// ride's stored Google route (`DriverReservation.routePolyline`) in the
/// app's route style, with the green pickup and red drop-off pins (wsd1).
/// No route request (GET /routes/driving answers a straight line for a
/// ride that is not the active trip): with no stored route, the two pins
/// only, never a line.
class _RealReservationMap extends StatelessWidget {
  const _RealReservationMap({required this.request});

  final ReservationRequestPreview request;

  @override
  Widget build(BuildContext context) => ReservationRouteMap(
    key: const ValueKey<String>('booked-route-map'),
    request: request,
    route: bookedRoutePoints(request),
    fitPadding: 36,
    // Join (ANSWERS-G 02:17): the details map's route line is blue.
    lineColor: const Color(0xFF058CFF),
    markerIcon: _pin,
    markerAnchor: RidePins.anchor,
  );

  /// One function, so the map does not build its pins again.
  static Future<BitmapDescriptor> _pin(
    RouteMarkKind kind,
    String _,
    String? _,
  ) => RidePins.marker(kind);
}

/// The booked ride's map: [route] (stored, or empty) and black and white
/// pins: the full route screen of Bokningsdetaljer.
Widget bookedRouteMap(
  ReservationRequestPreview request,
  List<GeoPoint> route, {
  double fitPadding = 36,
  bool interactive = false,
  EdgeInsets padding = EdgeInsets.zero,
}) => ReservationRouteMap(
  key: const ValueKey<String>('booked-route-map'),
  request: request,
  route: route,
  fitPadding: fitPadding,
  interactive: interactive,
  padding: padding,
  markerIcon: (kind, _, _) => BookedRouteMarks.pin(kind),
  markerAnchor: BookedRouteMarks.pinAnchor,
);
