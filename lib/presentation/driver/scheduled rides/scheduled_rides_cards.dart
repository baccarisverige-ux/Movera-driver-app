part of 'scheduled_rides.dart';

// Base job B8 (2026-11-04): moved word for word out of scheduled_rides.dart
// (no behaviour change).

class _ScheduledRideCard extends StatelessWidget {
  const _ScheduledRideCard({
    required this.ride,
    required this.onTap,
    this.claiming = false,
  });

  final _ScheduledRide ride;
  final VoidCallback? onTap;

  /// Its claim is with the server: tr.islandMatching until the answer comes.
  final bool claiming;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 14, 13),
              child: WholeBadgesFromLarge(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                ride.price,
                                style: const TextStyle(
                                  color: Color(0xFF252E3A),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              // Owner 2026-11-03: a booked ride always
                              // shows its badge, here too.
                              OfferBadge.reservation(
                                RegExp(
                                  r'\d{1,2}:\d{2}',
                                ).firstMatch(ride.time)?.group(0),
                                key: ValueKey<String>(
                                  'scheduled-booked-${ride.pickup}',
                                ),
                              ),
                              // Admin raised the fare; the price has it.
                              if (ride.route?.fareBoost case final boost?)
                                OfferBadge.boost(
                                  boost,
                                  key: ValueKey<String>(
                                    'scheduled-boost-${ride.pickup}',
                                  ),
                                ),
                              // v0.18.172 (preferredAreas.order): the pickup is
                              // in one of his preferred areas (the server says).
                              if (ScheduledRideStore.serverRow(
                                    ride.id,
                                  )?.inPreferredArea ==
                                  true)
                                const _InYourAreaLabel(),
                            ],
                          ),
                        ),
                        if (claiming)
                          Row(
                            key: ValueKey<String>('scheduled-ride-matching'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.6,
                                  color: Color(0xFF4E5A61),
                                ),
                              ),
                              SizedBox(width: 6),
                              Text(
                                tr.islandMatching,
                                style: TextStyle(
                                  color: Color(0xFF4E5A61),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          )
                        else
                          _solar(
                            AppAssets.solarAltArrowRight,
                            const Color(0xFFA3ADB2),
                            18,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _solar(
                          AppAssets.solarClockCircle,
                          const Color(0xFF19865C),
                          17,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            ride.when,
                            maxLines: oneLineBelowLarge(context),
                            overflow: dotsBelowLarge(context),
                            style: const TextStyle(
                              color: Color(0xFF4E5A61),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (ScheduledRideStore.serverRow(ride.id) case final row?
                        when row.paysInCar)
                      _PayInCarLine(row: row, size: 12),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Flexible(
                          child: _RideMeta(
                            icon: AppAssets.solarCar,
                            label: categoryNameText(ride.category),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: _RideMeta(
                            icon: AppAssets.solarRoute,
                            label: ride.distance,
                          ),
                        ),
                        if (ride.assigned) ...[
                          const SizedBox(width: 12),
                          Flexible(
                            child: _RideMeta(
                              icon: AppAssets.solarBolt,
                              label: tr.assignedByMovera,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            _RoutePreview(ride: ride),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 17),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: Column(
                      children: [
                        const BookedRouteMarkIcon(RouteMarkKind.pickup),
                        const SizedBox(
                          height: 23,
                          child: VerticalDivider(
                            color: Color(0xFFCAD2D6),
                            thickness: 1.4,
                          ),
                        ),
                        const BookedRouteMarkIcon(RouteMarkKind.dropoff),
                      ],
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        KeepWordsText(
                          ride.pickup,
                          style: const TextStyle(
                            color: Color(0xFF344047),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          ride.destination,
                          style: const TextStyle(
                            color: Color(0xFF344047),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Decision 122 (contract v0.18.254 `driverBookedRide`): "Pay in car ·
/// 249,00 kr", the server's amount.
class _PayInCarLine extends StatelessWidget {
  const _PayInCarLine({required this.row, required this.size});

  final ServerReservation row;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey<String>('scheduled-pay-in-car'),
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          _solar(AppAssets.solarWadOfMoney, const Color(0xFF19865C), size + 5),
          const SizedBox(width: 6),
          Expanded(
            child: KeepWordsText(
              [tr.bookedPayInCar, ?row.payInCarAmount?.formatted].join(' · '),
              style: TextStyle(
                color: const Color(0xFF252E3A),
                fontSize: size,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RideMeta extends StatelessWidget {
  const _RideMeta({required this.icon, required this.label});

  final String icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _solar(icon, const Color(0xFF89949B), 15),
        const SizedBox(width: 4),
        Flexible(
          child: KeepWordsText(
            label,
            style: const TextStyle(
              color: Color(0xFF89949B),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _RoutePreview extends StatelessWidget {
  const _RoutePreview({required this.ride});

  final _ScheduledRide ride;

  @override
  Widget build(BuildContext context) {
    final accepted = ride.accepted;
    return SizedBox(
      key: const ValueKey<String>('scheduled-card-route'),
      height: 118,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _BookedRoutePreviewPainter.of(ride.route)),
          Positioned(
            left: 12,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: accepted
                    ? const Color(0xFF252E3A)
                    : const Color(0xFF19865C),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1A2730).withValues(alpha: 0.16),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                accepted ? tr.schedAcceptedBadge : tr.scheduled,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// v0.18.179 (contract.json#reservationRouteLine, owner 2026-11-28): the
/// booked ride's REAL road route as a drawn preview (no Google map per
/// card): the stored Google line ([points], decoded
/// `DriverReservation.routePolyline`) in the app's route style
/// ([DriverRouteStyle.paintOn]) and the black and white pickup and
/// drop-off pins. No stored route: the two pins only, never a line.
class _BookedRoutePreviewPainter extends CustomPainter {
  const _BookedRoutePreviewPainter({
    required this.points,
    required this.pickup,
    required this.dropoff,
  });

  factory _BookedRoutePreviewPainter.of(ReservationRequestPreview? route) =>
      _BookedRoutePreviewPainter(
        points: route == null ? const <GeoPoint>[] : bookedRoutePoints(route),
        pickup: route?.pickup,
        dropoff: route?.dropoff,
      );

  /// The stored road line; empty = no line.
  final List<GeoPoint> points;
  final GeoPoint? pickup;
  final GeoPoint? dropoff;

  static const double _pinScale = 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = MoveraMapPalette.land);
    final pickup = this.pickup;
    final dropoff = this.dropoff;
    if (pickup == null || dropoff == null) return;
    final all = [...points, pickup, dropoff];
    var south = all.first.latitude, north = south;
    var west = all.first.longitude, east = west;
    for (final p in all) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    // Equirectangular: a longitude degree is cos(lat) of a latitude one.
    final k = math.cos((south + north) / 2 * math.pi / 180);
    final spanX = math.max((east - west) * k, 1e-6);
    final spanY = math.max(north - south, 1e-6);
    // Room for the pins above their points and the badge on the left.
    final box = Rect.fromLTRB(
      size.width * 0.2,
      BookedRouteMarks.pinSize.height * _pinScale + 4,
      size.width * 0.8,
      size.height - 12,
    );
    final scale = math.min(box.width / spanX, box.height / spanY);
    final ox = box.center.dx - (west + (east - west) / 2 - west) * k * scale;
    final oy = box.center.dy;
    final midLat = (south + north) / 2;
    Offset at(GeoPoint p) => Offset(
      ox + (p.longitude - west) * k * scale,
      oy - (p.latitude - midLat) * scale,
    );
    // route-eta-2026-12-01 (review round 2): two points is a straight line,
    // never drawn.
    if (points.length > 2) {
      final path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
      for (final p in points.skip(1)) {
        final o = at(p);
        path.lineTo(o.dx, o.dy);
      }
      DriverRouteStyle.paintOn(canvas, path);
    }
    for (final (point, kind) in [
      (pickup, RouteMarkKind.pickup),
      (dropoff, RouteMarkKind.dropoff),
    ]) {
      final tip = at(point);
      const pin = BookedRouteMarks.pinSize;
      canvas
        ..save()
        ..translate(
          tip.dx - pin.width * _pinScale * BookedRouteMarks.pinAnchor.dx,
          tip.dy - pin.height * _pinScale * BookedRouteMarks.pinAnchor.dy,
        )
        ..scale(_pinScale);
      BookedRouteMarks.paintPin(canvas, pin, kind);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BookedRoutePreviewPainter old) =>
      !listEquals(old.points, points) ||
      old.pickup != pickup ||
      old.dropoff != dropoff;
}

class _ScheduledRide {
  const _ScheduledRide({
    required this.price,
    required this.time,
    required this.category,
    this.fixedDistance,
    required this.pickup,
    required this.destination,
    this.accepted = false,
    this.assigned = false,
    this.route,
    this.window,
  });

  /// An accepted ride built from its route details. Its price is the
  /// driver's share of the fare (owner decision 2026-10-26).
  factory _ScheduledRide.fromRoute(
    ReservationRequestPreview route, {
    bool assigned = false,
  }) => _ScheduledRide(
    price: route.driverPayLabel,
    time: _timeOf(route, ReservationWhen.dayWord(route.pickupDay), null),
    category: route.category,
    pickup: route.pickupAddress,
    destination: route.dropoffAddress,
    accepted: true,
    assigned: assigned,
    route: route,
  );

  /// An open request: "Today, 07:40–07:45", its pickup [window].
  factory _ScheduledRide.request(
    ReservationRequestPreview route, {
    Duration window = const Duration(minutes: 5),
    String? distance,
  }) {
    return _ScheduledRide(
      price: route.driverPayLabel,
      time: _timeOf(route, ReservationWhen.dayWord(route.pickupDay), window),
      window: window,
      category: route.category,
      fixedDistance: distance,
      pickup: route.pickupAddress,
      destination: route.dropoffAddress,
      route: route,
    );
  }

  /// "Today, 07:40", with the pickup [window] when there is one:
  /// "Today, 07:40–07:45".
  static String _timeOf(
    ReservationRequestPreview route,
    String day,
    Duration? window,
  ) {
    final start = route.minuteOfDay;
    final time = tr.schedSeedTime(day, route.pickupTime);
    if (start == null || window == null) {
      return time;
    }
    final end = (start + window.inMinutes) % (24 * 60);
    String two(int v) => v.toString().padLeft(2, '0');
    return '$time–${two(end ~/ 60)}:${two(end % 60)}';
  }

  /// Movera assigned it to this driver (Q29).
  final bool assigned;

  final String price;

  /// The card's time as written when the ride was booked; see [when].
  final String time;

  /// The pickup window of an open request, else null.
  final Duration? window;

  /// The card's time seen now, in the driver's language now
  /// (driver-u145): a ride booked for a date says "Today" once its
  /// "Tomorrow" has come (driver-u142).
  String get when {
    final route = this.route;
    if (route == null) {
      return time;
    }
    final day = route.scheduledAt == null
        ? route.pickupDay
        : route.pickupDayAt(ScheduledRideStore._now);
    return _timeOf(route, ReservationWhen.dayWord(day), window);
  }

  final String category;

  /// A distance given as text ("12 km"); null: the route's.
  final String? fixedDistance;

  /// "9.4 km" ("9,4 km" in French and Swedish), written when shown.
  String get distance =>
      fixedDistance ?? (route == null ? '' : driverDistanceKm(route!.tripKm));
  final String pickup;
  final String destination;
  final bool accepted;

  /// Route details for the full route screen, when known.
  final ReservationRequestPreview? route;

  /// Dispatch id of an open reservation; empty for a sample ride.
  String get id => route?.id ?? '';

  _ScheduledRide copyWith({bool? accepted, String? price}) {
    return _ScheduledRide(
      price: price ?? this.price,
      time: time,
      category: category,
      fixedDistance: fixedDistance,
      pickup: pickup,
      destination: destination,
      accepted: accepted ?? this.accepted,
      assigned: assigned,
      route: route,
      window: window,
    );
  }
}

enum _ScheduledRideAction { accepted, cancelled }

/// v0.18.172: the small "I ditt område" label on a preferred booked ride.
class _InYourAreaLabel extends StatelessWidget {
  const _InYourAreaLabel();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('scheduled-in-your-area'),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFF3F5F6),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFDCE1E3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.home_work_outlined,
          size: 13,
          color: Color(0xFF12201C),
        ),
        const SizedBox(width: 4),
        Text(
          tr.schedInYourArea,
          style: const TextStyle(
            color: Color(0xFF12201C),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
