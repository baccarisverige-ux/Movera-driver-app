import 'package:movera/core/l10n/driver_l10n.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/core/geo/driver_distance.dart';
import 'package:movera/core/geo/geo_point_maps.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/presentation/driver/accept%20ride/bottom_ask_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_icons.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/movera_destination_marker.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// "38.1 km · 34 min" (confirm sheet); "38,1 km" in French and Swedish.
String destinationDistanceTimeLabel(double meters, double seconds) =>
    '${driverDecimal(meters / 1000, 1)} km · ${_minutes(seconds)} min';

/// "35 min · 35 km" (Home bar once Destination mode is on).
String destinationTimeDistanceLabel(double meters, double seconds) =>
    '${_minutes(seconds)} min · ${(meters / 1000).round()} km';

int _minutes(double seconds) => math.max(1, (seconds / 60).round());

/// Choose-destination step: a black arc draws from the car (the driver's
/// real position, [DestinationConfirmScreen.origin]) to the destination over
/// a faint straight line, the place chip stands on the blue pin, and the
/// sheet (owner 2026-12-25, pair-1-destination-confirm.png) ends in
/// tr.destConfirm. Arc, car, pin and chip are map
/// objects, so they stay on their places when the map is dragged. Pops the
/// destination with its distance and time, or null on close.
class DestinationConfirmScreen extends StatefulWidget {
  const DestinationConfirmScreen({
    super.key,
    required this.origin,
    required this.destination,
    this.routeRepository,
    this.now,
  });

  final LatLng origin;
  final DriverDestinationResult destination;
  final RouteRepository? routeRepository;
  final DateTime Function()? now;

  @override
  State<DestinationConfirmScreen> createState() =>
      _DestinationConfirmScreenState();
}

class _DestinationConfirmScreenState extends State<DestinationConfirmScreen> {
  static const double _sheetOverlap = 300;

  /// Job 18: the sheet is taller than [_sheetOverlap], more so with large
  /// text; the map's padding keeps the Google logo above it.
  final GlobalKey _sheetKey = GlobalKey();
  double _sheetHeight = _sheetOverlap;

  void _measureSheet() {
    final height = _sheetKey.currentContext?.size?.height;
    if (!mounted || height == null || height == _sheetHeight) return;
    setState(() => _sheetHeight = height);
  }

  BitmapDescriptor? _carIcon;
  BitmapDescriptor? _pinIcon = MoveraDestinationMarker.cachedPin;
  BitmapDescriptor? _chipIcon;
  late double _meters;
  late double _seconds;
  bool _done = false;

  String get _place =>
      widget.destination.name ?? widget.destination.address.split(',').first;

  @override
  void initState() {
    super.initState();
    // route-eta-2026-12-01 (review round 2): no guessed time or distance
    // (was: straight line x1.3 at 40 km/h); only the road route's numbers.
    _meters = 0;
    _seconds = 0;
    unawaited(_loadRoute());
    unawaited(_loadIcons());
    // Fable round 4: the arc animation is gone with the arc (no road).
  }

  Future<void> _loadIcons() async {
    try {
      final icons = await Future.wait([
        MoveraDestinationMarker.car(),
        MoveraDestinationMarker.pin(),
        MoveraDestinationMarker.chip(_place),
      ]);
      if (!mounted) {
        return;
      }
      setState(() {
        _carIcon = icons[0];
        _pinIcon = icons[1];
        _chipIcon = icons[2];
      });
    } catch (_) {}
  }

  Future<void> _loadRoute() async {
    final repo = widget.routeRepository;
    if (repo == null) {
      return;
    }
    try {
      final route = await repo
          .drivingRoute(
            origin: GeoPointMaps.fromLatLng(widget.origin),
            destination: GeoPointMaps.fromLatLng(widget.destination.position),
          )
          .timeout(const Duration(seconds: 6));
      if (!mounted || route.distanceMeters <= 0) {
        return;
      }
      setState(() {
        _meters = route.distanceMeters;
        _seconds = route.durationSeconds;
        // Review round 3: the road line itself (no stylised arc).
        _roadPoints = [for (final p in route.points) p.toLatLng()];
      });
    } catch (_) {
      // Keep the estimate.
    }
  }

  /// Both ends and the road route (once it answered), so the chip fits too.
  LatLngBounds get _bounds {
    final all = [widget.origin, widget.destination.position, ..._roadPoints];
    final lats = all.map((p) => p.latitude);
    final lngs = all.map((p) => p.longitude);
    return LatLngBounds(
      southwest: LatLng(lats.reduce(math.min), lngs.reduce(math.min)),
      northeast: LatLng(lats.reduce(math.max), lngs.reduce(math.max)),
    );
  }

  Future<void> _onMapCreated(GoogleMapController controller) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) {
      return;
    }
    try {
      await controller.moveCamera(CameraUpdate.newLatLngBounds(_bounds, 80));
    } catch (_) {}
  }

  /// The road route only. route-eta-2026-12-01 (review: never a straight
  /// line, no stylised arc).
  @visibleForTesting
  Set<Polyline> get polylines => {
    // Review round 3 (route-eta-2026-12-01; owner OK): the stylised 48-point
    // arc is not a road and is no longer drawn; only the road route, once it
    // answers (DriverRouteStyle draws nothing for a non-road line).
    ...DriverRouteStyle.polylines(
      id: 'destination-road',
      points: _roadPoints,
      zoom: 15,
    ),
  };

  /// Review round 3: the road route's points (empty until it answers).
  List<LatLng> _roadPoints = const <LatLng>[];

  /// The car on the driver's position, the blue pin and its name chip on
  /// the destination.
  @visibleForTesting
  Set<Marker> get markers {
    final to = widget.destination.position;
    final fallback = BitmapDescriptor.defaultMarkerWithHue(
      BitmapDescriptor.hueAzure,
    );
    return {
      Marker(
        markerId: const MarkerId('destination-confirm-car'),
        position: widget.origin,
        icon: _carIcon ?? fallback,
        anchor: MoveraDestinationMarker.carAnchor,
        zIndexInt: 3,
        consumeTapEvents: true,
      ),
      if (_chipIcon != null)
        Marker(
          markerId: const MarkerId('destination-confirm-chip'),
          position: to,
          icon: _chipIcon!,
          anchor: MoveraDestinationMarker.chipAnchor,
          zIndexInt: 4,
          consumeTapEvents: true,
        ),
      Marker(
        markerId: const MarkerId('destination-confirm-pin'),
        position: to,
        icon: _pinIcon ?? fallback,
        anchor: MoveraDestinationMarker.pinAnchor,
        zIndexInt: 5,
        consumeTapEvents: true,
      ),
    };
  }

  void _confirm() {
    if (_done || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _done = true;
    final d = widget.destination;
    Navigator.of(context).pop(
      DriverDestinationResult(
        position: d.position,
        address: d.address,
        name: d.name,
        distanceMeters: _meters,
        durationSeconds: _seconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureSheet());
    final now = (widget.now ?? DateTime.now)();
    final arrive = clockLabel(now.add(Duration(seconds: _seconds.round())));
    return Scaffold(
      backgroundColor: MoveraTokens.of(context).surfaceRaised,
      body: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: _sheetOverlap,
            child: CustomGoogleMap(
              initialPosition: CameraPosition(
                target: LatLng(
                  (widget.origin.latitude +
                          widget.destination.position.latitude) /
                      2,
                  (widget.origin.longitude +
                          widget.destination.position.longitude) /
                      2,
                ),
                zoom: 10,
              ),
              markers: markers,
              polylines: polylines,
              padding: EdgeInsets.only(
                bottom: math.max(0, _sheetHeight - _sheetOverlap) + 10,
              ),
              myLocationEnabled: false,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              onMapCreated: _onMapCreated,
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PointerInterceptor(child: _sheet(arrive)),
          ),
        ],
      ),
    );
  }

  Widget _sheet(String arrive) => BottomAskSheet(
    key: _sheetKey,
    sheetKey: const ValueKey<String>('destination-confirm-sheet'),
    title: _place,
    titleKey: const ValueKey<String>('destination-confirm-title'),
    // Empty until the road route answered; the line keeps its place.
    // Too long for one line, it breaks between the two parts.
    under: _seconds > 0
        ? [
            destinationDistanceTimeLabel(_meters, _seconds),
            tr.destArriveBy(arrive),
          ].map((part) => part.replaceAll(' ', '\u00A0')).join(' · ')
        : '',
    underKey: const ValueKey<String>('destination-confirm-summary'),
    closeKey: const ValueKey<String>('destination-confirm-close'),
    onClose: () => Navigator.of(context).maybePop(),
    bodyHeight: 220,
    // Large text on a small phone: some map stays in sight.
    maxHeight:
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).top -
        72,
    rows: [
      Padding(
        key: const ValueKey<String>('destination-confirm-option'),
        padding: const EdgeInsets.symmetric(
          horizontal: BottomAskSheet.inside,
          vertical: 14,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 22.7,
              child: Center(child: DestinationIcon.way.draw(19.2)),
            ),
            const SizedBox(width: 12.2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(tr.destFastestRoute, style: _name),
                  const SizedBox(height: 2.6),
                  KeepWordsText(tr.destOnlyTripsYourWay(_place), style: _words),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
    buttons: SizedBox(
      width: double.infinity,
      child: RideQuestionPill(
        key: const ValueKey<String>('destination-confirm'),
        label: tr.destConfirm,
        color: RideSheet.blue,
        fontSize: 15.3,
        weight: FontWeight.w700,
        onTap: _confirm,
      ),
    ),
  );

  TextStyle get _name => MoveraPageText.style(
    15.3,
    color: MoveraTokens.of(context).text,
    weight: FontWeight.w500,
    line: 19.2,
    spacing: -.09,
  );
  static final _words = MoveraPageText.style(
    12.2,
    color: BottomAskSheet.quiet,
    line: 16.6,
  );
}
