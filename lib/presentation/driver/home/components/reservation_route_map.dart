import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/scheduled/reservation_when.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/geo/geo_point_maps.dart';
import 'package:movera/core/routing/offer_routes.dart';
import 'package:movera/core/routing/road_route_service.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_icons.dart';
import 'package:movera/presentation/driver/home/components/straight_sheet.dart';
import 'package:movera/widgets/booked_route_marks.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:movera/widgets/route_mark_pins.dart';
import 'package:movera/core/geo/driver_distance.dart';

/// Points the reservation passes through, in order: pickup, stops, drop-off.
List<GeoPoint> reservationWaypoints(ReservationRequestPreview request) => [
  request.pickup,
  for (final stop in request.stops) stop.point,
  request.dropoff,
];

/// v0.18.179 (contract.json#reservationRouteLine, owner 2026-11-28): the
/// booked ride's stored Google route (`DriverReservation.routePolyline`),
/// decoded; empty when it has none or it does not decode. A booked ride
/// never asks GET /routes/driving (it answers a straight line for a ride
/// that is not the active trip): empty = the two pins only, never a line.
List<GeoPoint> bookedRoutePoints(ReservationRequestPreview request) {
  final encoded = request.routePolyline;
  if (encoded == null || encoded.isEmpty) return const <GeoPoint>[];
  final points = decodeGooglePolyline(encoded);
  if (points == null || points.length < 2) return const <GeoPoint>[];
  return List<GeoPoint>.unmodifiable(points);
}

/// Road route through every waypoint, one leg at a time.
/// route-eta-2026-12-01 (review: never a straight join): with routing off,
/// a leg without road geometry or a failure there is NO line (empty).
Future<List<GeoPoint>> loadReservationRoute(
  ReservationRequestPreview request,
  RouteRepository? routes,
) async {
  final waypoints = reservationWaypoints(request);
  if (routes == null || !DriverRuntimeConfig.current.externalRouting) {
    return const <GeoPoint>[];
  }
  try {
    final points = <GeoPoint>[];
    for (var i = 0; i < waypoints.length - 1; i++) {
      final leg = await routes.drivingRoute(
        origin: waypoints[i],
        destination: waypoints[i + 1],
      );
      if (leg.points.length <= 2 || leg.approximate) {
        return const <GeoPoint>[];
      }
      points.addAll(i == 0 ? leg.points : leg.points.skip(1));
    }
    return points;
  } catch (_) {
    return const <GeoPoint>[];
  }
}

/// Opens the full route screen of [request] (the Home reservation popup
/// and the Reservation details screen share it). Without [route] the road
/// route loads here. Back returns to the screen that opened it.
void openReservationRoute(
  BuildContext context,
  ReservationRequestPreview request, {
  Future<List<GeoPoint>>? route,
  Widget Function(BuildContext context, List<GeoPoint> route)? mapBuilder,
}) {
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  var roadRoute = route;
  if (roadRoute == null) {
    final routes = DriverRuntimeConfig.current.externalRouting
        ? RoadRouteService(api: LiveDriverServices.instance?.api)
        : null;
    roadRoute = loadReservationRoute(request, routes);
    if (routes != null) {
      unawaited(roadRoute.whenComplete(routes.dispose));
    }
  }
  final opened = roadRoute;
  pushSingle(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ReservationRouteMapPage(
        request: request,
        route: opened,
        mapBuilder: mapBuilder,
      ),
    ),
  );
}

/// Live map of a reservation: route line and classic marks. With
/// [labelled], the marks carry bubbles: pickup time, stop number and
/// arrival time.
class ReservationRouteMap extends StatefulWidget {
  const ReservationRouteMap({
    super.key,
    required this.request,
    required this.route,
    this.labelled = false,
    this.padding = EdgeInsets.zero,
    this.fitPadding = 28,
    this.interactive = false,
    this.markerIcon,
    this.markerAnchor,
    this.tilt = 0,
    this.lineColor,
  });

  /// One colour for the whole route line (the details map of a booked
  /// ride: #058CFF); null keeps the app's route colours.
  final Color? lineColor;

  /// Where a mark of [markerIcon] stands on its point (a pin on its tip);
  /// null keeps the default.
  final Offset Function(RouteMarkKind kind)? markerAnchor;

  final ReservationRequestPreview request;
  final List<GeoPoint> route;
  final bool labelled;

  /// Area covered by other UI; the map keeps the route out of it.
  final EdgeInsets padding;

  /// Space between the route and the visible map edge.
  final double fitPadding;
  final bool interactive;
  final Future<BitmapDescriptor> Function(RouteMarkKind, String, String?)?
  markerIcon;

  /// Camera tilt in degrees after fitting the route; 0 keeps it flat.
  final double tilt;

  @override
  State<ReservationRouteMap> createState() => _ReservationRouteMapState();
}

class _ReservationRouteMapState extends State<ReservationRouteMap> {
  Set<Marker> _markers = const {};
  GoogleMapController? _controller;
  int _markerGeneration = 0;
  Timer? _fitTimer;
  double _routeZoomStep = DriverRouteStyle.defaultZoom;

  @override
  void initState() {
    super.initState();
    unawaited(_buildMarkers());
  }

  @override
  void didUpdateWidget(covariant ReservationRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request != widget.request ||
        oldWidget.labelled != widget.labelled ||
        oldWidget.markerIcon != widget.markerIcon) {
      unawaited(_buildMarkers());
    }
    if (oldWidget.route != widget.route ||
        oldWidget.request != widget.request ||
        oldWidget.padding != widget.padding ||
        oldWidget.fitPadding != widget.fitPadding) {
      _fit();
    }
  }

  Future<void> _buildMarkers() async {
    final generation = ++_markerGeneration;
    final request = widget.request;
    final labelled = widget.labelled;
    final markerIcon = widget.markerIcon;
    final markers = <Marker>{};
    Future<bool> add(
      String id,
      GeoPoint point,
      RouteMarkKind kind,
      String title,
      String? time,
    ) async {
      BitmapDescriptor icon;
      try {
        icon = markerIcon != null
            ? await markerIcon(kind, title, time)
            : labelled
            ? await RouteMarkPins.labelled(kind, title, time)
            : await RouteMarkPins.mark(kind);
      } catch (_) {
        icon = BitmapDescriptor.defaultMarker;
      }
      if (!mounted || generation != _markerGeneration) return false;
      markers.add(
        Marker(
          markerId: MarkerId(id),
          position: point.toLatLng(),
          icon: icon,
          anchor:
              widget.markerAnchor?.call(kind) ??
              (labelled
                  ? RouteMarkPins.labelledAnchor(title, time)
                  : const Offset(0.5, 0.5)),
          zIndexInt: kind == RouteMarkKind.stop ? 1 : 2,
        ),
      );
      return true;
    }

    if (!await add(
      'reservation-pickup',
      request.pickup,
      RouteMarkKind.pickup,
      tr.pickup,
      request.pickupTime,
    )) {
      return;
    }
    for (var i = 0; i < request.stops.length; i++) {
      if (!await add(
        'reservation-stop-$i',
        request.stops[i].point,
        RouteMarkKind.stop,
        tr.stopNumber(i + 1),
        null,
      )) {
        return;
      }
    }
    if (!await add(
      'reservation-dropoff',
      request.dropoff,
      RouteMarkKind.dropoff,
      tr.arrive,
      request.arrivalTime,
    )) {
      return;
    }
    if (mounted) {
      setState(() => _markers = markers);
    }
  }

  LatLngBounds _bounds() {
    final points = [...widget.route, ...reservationWaypoints(widget.request)];
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    }
    return LatLngBounds(
      southwest: LatLng(south, west),
      northeast: LatLng(north, east),
    );
  }

  void _fit() {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    // Let the map lay out before fitting; fitting a 0-size map throws.
    _fitTimer?.cancel();
    _fitTimer = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted) {
        return;
      }
      try {
        await controller.moveCamera(
          CameraUpdate.newLatLngBounds(_bounds(), widget.fitPadding),
        );
        if (widget.tilt > 0 && mounted) {
          final b = _bounds();
          final zoom = await controller.getZoomLevel();
          await controller.moveCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(
                target: LatLng(
                  (b.southwest.latitude + b.northeast.latitude) / 2,
                  (b.southwest.longitude + b.northeast.longitude) / 2,
                ),
                zoom: zoom,
                tilt: widget.tilt,
              ),
            ),
          );
        }
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _markerGeneration++;
    _fitTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = _bounds();
    return CustomGoogleMap(
      initialPosition: CameraPosition(
        target: LatLng(
          (b.southwest.latitude + b.northeast.latitude) / 2,
          (b.southwest.longitude + b.northeast.longitude) / 2,
        ),
        zoom: 12,
        tilt: widget.tilt,
      ),
      markers: _markers,
      // v0.18.179: fewer than two points (a booked ride with no stored
      // route) draws no line at all, only the marks.
      polylines: widget.route.length < 2
          ? const <Polyline>{}
          : {
              for (final line in DriverRouteStyle.polylines(
                id: 'reservation-route',
                points: [for (final p in widget.route) p.toLatLng()],
                zoom: _routeZoomStep,
              ))
                switch (widget.lineColor) {
                  final colour? => line.copyWith(colorParam: colour),
                  null => line,
                },
            },
      padding: widget.padding,
      myLocationEnabled: false,
      scrollGesturesEnabled: widget.interactive,
      zoomGesturesEnabled: widget.interactive,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      webCameraControlEnabled: false,
      onCameraMove: (position) {
        final step = DriverRouteStyle.stepZoom(position.zoom);
        if (step != _routeZoomStep) setState(() => _routeZoomStep = step);
      },
      // TestFlight 123: the map built again (day / night with a Map ID).
      onMapGone: () => _controller = null,
      onMapCreated: (controller) {
        _controller = controller;
        _fit();
      },
    );
  }
}

/// The big map of a booked ride (Scheduled rides, a ride, its small map),
/// in the approved picture of 2026-12-25 (pair-11-booked-route-map.png):
/// the map over a straight sheet, the trip sheet's pins.
class ReservationRouteMapPage extends StatelessWidget {
  const ReservationRouteMapPage({
    super.key,
    required this.request,
    required this.route,
    this.mapBuilder,
  });

  final ReservationRequestPreview request;
  final Future<List<GeoPoint>> route;

  /// Replaces the live map, for tests and previews.
  final Widget Function(BuildContext context, List<GeoPoint> route)? mapBuilder;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: MoveraTokens.of(context).mapWait,
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _map(top)),
                  PositionedDirectional(
                    // 42 to see, 48 to touch.
                    start: 13.2,
                    top: top + 1,
                    child: PointerInterceptor(child: _back(context)),
                  ),
                ],
              ),
            ),
            StraightSheet(
              sheetKey: const ValueKey('reservation-route-details'),
              maxHeight: constraints.maxHeight * .55,
              iconWidth: 21.8,
              gap: 11.4,
              bottom: 5.3,
              head: _head(context),
              rows: _rows(),
            ),
          ],
        ),
      ),
    );
  }

  /// No line before the stored route is there: never a straight join.
  Widget _map(double top) => FutureBuilder<List<GeoPoint>>(
    key: ValueKey(route),
    future: route,
    builder: (context, snapshot) {
      final points = snapshot.data ?? const <GeoPoint>[];
      return mapBuilder?.call(context, points) ??
          ReservationRouteMap(
            key: const ValueKey<String>('booked-route-map'),
            request: request,
            route: points,
            interactive: true,
            fitPadding: 48,
            padding: EdgeInsets.only(top: top + 44),
            lineColor: RideSheet.blue,
            markerIcon: _pin,
            markerAnchor: BookedMapPins.anchorOf,
          );
    },
  );

  /// One function, so the map does not build its pins again.
  static Future<BitmapDescriptor> _pin(
    RouteMarkKind kind,
    String _,
    String? _,
  ) => BookedMapPins.marker(kind);

  Widget _back(BuildContext context) => IconButton(
    key: const ValueKey<String>('reservation-map-close'),
    tooltip: tr.backToRequest,
    onPressed: () => maybePopOwned(context),
    style: IconButton.styleFrom(
      backgroundColor: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x66283750),
      fixedSize: const Size.square(42),
      minimumSize: const Size.square(42),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    ),
    // On the white map button in both modes.
    icon: DestinationIcon.back.draw(20.1, color: MoveraPageColors.ink),
  );

  Widget _head(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(17.5, 8.7, 17.5, 14),
    child: Column(
      children: [
        RideQuestionGrip(36.7, 3.5, MoveraTokens.of(context).startGrip),
        const SizedBox(height: 14.9),
        Semantics(
          header: true,
          child: KeepWordsText(
            tr.tripMinutesMinDistance(
              request.tripMinutes,
              // Large text breaks between the two parts, not before "km".
              isLargeText(context)
                  ? driverDistanceKm(request.tripKm).replaceAll(' ', '\u00A0')
                  : driverDistanceKm(request.tripKm),
            ),
            textAlign: TextAlign.center,
            style: _title(context),
          ),
        ),
        const SizedBox(height: 3.5),
        Text(
          // The day as seen now, not as booked (driver-u142).
          '${ReservationWhen.dayWord(request.pickupDayAt(ScheduledClock.instance.now()))} · ${categoryNameText(request.category)}',
          textAlign: TextAlign.center,
          style: _day(context),
        ),
      ],
    ),
  );

  List<StraightSheetRow> _rows() => [
    StraightSheetRow(
      RideSheet.picture(RideSheet.pinPickup, 19.7),
      request.pickupAddress,
      label: tr.pickup,
      trailing: request.pickupTime,
    ),
    for (final (i, stop) in request.stops.indexed)
      StraightSheetRow(
        const _StopSquare(),
        stop.address,
        label: tr.stopNumber(i + 1),
      ),
    StraightSheetRow(
      RideSheet.picture(RideSheet.pinDropoff, 19.7),
      request.dropoffAddress,
      label: tr.dropOff,
      trailing: request.arrivalTime,
    ),
  ];

  // The picture's px x 402 / 920.
  static TextStyle _title(BuildContext context) => MoveraPageText.style(
    color: MoveraTokens.of(context).text,
    21,
    weight: FontWeight.w700,
    line: 25.4,
    spacing: -.44,
  );
  static TextStyle _day(BuildContext context) => MoveraPageText.style(
    13.5,
    color: MoveraTokens.of(context).askQuiet,
    line: 16.4,
  );
}

/// The picture's mark of a stop in the card.
class _StopSquare extends StatelessWidget {
  const _StopSquare();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('reservation-stop-square'),
    width: 11.4,
    height: 11.4,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(3.5),
      border: Border.all(
        color: MoveraTokens.of(context).stopSquare,
        width: 3.1,
      ),
    ),
  );
}
