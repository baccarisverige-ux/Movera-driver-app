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
    final row = ScheduledRideStore.serverRow(ride.id);
    final head = MoveraPageText.style(
      18.25,
      color: MoveraTokens.of(context).text,
      weight: FontWeight.w700,
      line: 22.2,
      spacing: -.42,
    );
    final grey = MoveraPageText.style(
      13.7,
      color: MoveraTokens.of(context).textSecond,
      line: 18.9,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.4),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(40, 55, 80, .07),
            offset: Offset(0, 2),
            blurRadius: 8.5,
          ),
        ],
      ),
      child: Material(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(12.4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RoutePreview(ride: ride),
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 9.1, 13, 7.2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 10,
                      children: [
                        KeepWordsText(
                          ride.clock,
                          key: ValueKey<String>(
                            'scheduled-booked-${ride.pickup}',
                          ),
                          style: head,
                        ),
                        KeepWordsText(ride.price, style: head),
                      ],
                    ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 3,
                      children: [
                        KeepWordsText(ride.dayText, style: grey),
                        // v0.18.172 (preferredAreas.order): the pickup is
                        // in one of his preferred areas (the server says).
                        if (row?.inPreferredArea == true)
                          const _InYourAreaLabel(),
                        // Admin raised the fare; the price has it.
                        if (ride.route?.fareBoost case final boost?)
                          RidePill(
                            boost,
                            key: ValueKey<String>(
                              'scheduled-boost-${ride.pickup}',
                            ),
                          ),
                      ],
                    ),
                    if (row != null && row.paysInCar) _PayInCarLine(row: row),
                    const SizedBox(height: 5.2),
                    RideRail(
                      edge: 7.2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final address in [ride.pickup, ride.destination])
                            KeepWordsText(
                              address,
                              style: MoveraPageText.style(
                                14.7,
                                color: MoveraTokens.of(context).text,
                                line: 18.9,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4.6),
                    Divider(
                      height: .98,
                      thickness: .98,
                      color: MoveraTokens.of(context).cancelLine,
                    ),
                    const SizedBox(height: 5.2),
                    Row(
                      children: [
                        RideCar(ride.category, width: 38.5),
                        const SizedBox(width: 7.2),
                        Expanded(
                          child: KeepWordsText(
                            ride.facts,
                            style: MoveraPageText.style(
                              13.7,
                              color: MoveraTokens.of(context).notice,
                              line: 18.9,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7.2),
                        if (claiming)
                          Flexible(flex: 0, child: _matching(context))
                        else
                          MoveraStrokeIcon.chevron(
                            color: MoveraTokens.of(context).text,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _matching(BuildContext context) => Row(
    key: const ValueKey<String>('scheduled-ride-matching'),
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(
        dimension: 14,
        child: CircularProgressIndicator(
          strokeWidth: 1.8,
          color: MoveraTokens.of(context).brand,
        ),
      ),
      const SizedBox(width: 6),
      Text(
        tr.islandMatching,
        style: MoveraPageText.style(
          13,
          weight: FontWeight.w600,
          color: MoveraTokens.of(context).notice,
        ),
      ),
    ],
  );
}

/// Decision 122 (contract v0.18.254 `driverBookedRide`): "Pay in car ·
/// 249,00 kr", the server's amount.
class _PayInCarLine extends StatelessWidget {
  const _PayInCarLine({required this.row});

  final ServerReservation row;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey<String>('scheduled-pay-in-car'),
    padding: const EdgeInsets.only(top: 3),
    child: Row(
      children: [
        MoveraPageIcon(
          MoveraIcon.banknote,
          size: 18,
          color: MoveraTokens.of(context).success,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: KeepWordsText(
            [tr.bookedPayInCar, ?row.payInCarAmount?.formatted].join(' · '),
            style: MoveraPageText.style(
              13.7,
              color: MoveraTokens.of(context).text,
              weight: FontWeight.w600,
              line: 18.9,
            ),
          ),
        ),
      ],
    ),
  );
}

class _RoutePreview extends StatelessWidget {
  const _RoutePreview({required this.ride});

  final _ScheduledRide ride;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const ValueKey<String>('scheduled-card-route'),
    height: 94.5,
    child: CustomPaint(
      painter: _BookedRoutePreviewPainter.of(
        ride.route,
        night: Theme.of(context).brightness == Brightness.dark,
      ),
      child: airportWayOf(ride.route) == null
          ? null
          : Align(
              alignment: AlignmentDirectional.topStart,
              child: Padding(
                padding: const EdgeInsets.all(7.8),
                child: AirportPill(airportWayOf(ride.route)!),
              ),
            ),
    ),
  );
}

/// v0.18.179 (contract.json#reservationRouteLine, owner 2026-11-28): the
/// booked ride's REAL road route as a drawn preview (no Google map per
/// card): the stored Google line ([points], decoded
/// `DriverReservation.routePolyline`) in blue and the green pickup and red
/// drop-off pins (approved picture wsch3). No stored route: the two pins
/// only, never a line.
class _BookedRoutePreviewPainter extends CustomPainter {
  const _BookedRoutePreviewPainter({
    required this.points,
    required this.pickup,
    required this.dropoff,
    this.night = false,
  });

  factory _BookedRoutePreviewPainter.of(
    ReservationRequestPreview? route, {
    bool night = false,
  }) => _BookedRoutePreviewPainter(
    points: route == null ? const <GeoPoint>[] : bookedRoutePoints(route),
    pickup: route?.pickup,
    dropoff: route?.dropoff,
    night: night,
  );

  /// Dark mode G7: the night map's land, like the real map (G3).
  final bool night;

  /// The stored road line; empty = no line.
  final List<GeoPoint> points;
  final GeoPoint? pickup;
  final GeoPoint? dropoff;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = night ? MoveraMapPalette.nightLand : MoveraMapPalette.land,
    );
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
      RidePins.size.height + 4,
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
      // Blue with a white edge.
      for (final (color, width) in [(Colors.white, 5.5), (rideLine, 3.6)]) {
        DriverRouteStyle.paintOn(canvas, path, width: width, color: color);
      }
    }
    for (final (point, kind) in [
      (pickup, RouteMarkKind.pickup),
      (dropoff, RouteMarkKind.dropoff),
    ]) {
      RidePins.paint(canvas, at(point), kind);
    }
  }

  @override
  bool shouldRepaint(covariant _BookedRoutePreviewPainter old) =>
      !listEquals(old.points, points) ||
      old.pickup != pickup ||
      old.dropoff != dropoff ||
      old.night != night;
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

  /// An open request: "Today, 07:40 – 07:45", its pickup [window].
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
  /// "Today, 07:40 – 07:45".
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
    return '$time – ${two(end ~/ 60)}:${two(end % 60)}';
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

  /// [when] in its two parts for the card: "07:40 – 07:45" and "Today".
  /// A ride given as text only has it all in [clock].
  String get clock {
    final route = this.route;
    if (route == null) return time;
    final at = when.indexOf(route.pickupTime);
    return at < 0 ? when : when.substring(at);
  }

  String get dayText {
    final route = this.route;
    if (route == null) return '';
    return ReservationWhen.dayWord(
      route.scheduledAt == null
          ? route.pickupDay
          : route.pickupDayAt(ScheduledRideStore._now),
    );
  }

  /// "Comfort · 48 km · 42 min": the driving time only when the ride has it.
  String get facts => [
    categoryNameText(category),
    if (distance.isNotEmpty) distance,
    if (route case final route? when route.tripMinutes > 0)
      tr.rcMinutes(route.tripMinutes),
    if (assigned) tr.assignedByMovera,
  ].join(' · ');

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
  Widget build(BuildContext context) => RidePill(
    tr.schedInYourArea,
    key: const ValueKey('scheduled-in-your-area'),
    grey: true,
    icon: const HouseIcon(size: 14),
  );
}
