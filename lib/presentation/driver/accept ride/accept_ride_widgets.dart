part of 'accept_ride.dart';

/// The ride on the map: its id, and whether it is over or cancelled (the
/// rider's place is then forgotten).
typedef _MapRide = ({String id, bool ended});

extension on _AcceptRideState {
  _MapRide get _mapRide => (id: widget.tripId, ended: _rideLifecycle.terminal);
}

/// Web: Google's legal text over its logo, left of our round buttons.
const _webRideLegal = WebMapLegal(textRight: 14 + 56 + 10, textAbove: 36);

class _ThrottledVehicleMap extends StatefulWidget {
  const _ThrottledVehicleMap({
    super.key,
    required this.ride,
    required this.vehicle,
    required this.vehicleIcon,
    required this.stage,
    required this.pickupPosition,
    required this.dropoffPosition,
    required this.pickupAddress,
    required this.stopPositions,
    required this.stopCursor,
    required this.pinIcons,
    required this.dropoffAddress,
    required this.routeLines,
    required this.padding,
    required this.sheet,
    required this.place,
    required this.cameraAnchor,
    required this.blockGestures,
    required this.initialTarget,
    required this.onMapCreated,
    this.onMapGone,
    required this.onCameraMove,
    required this.onCameraIdle,
    required this.onUserGesture,
  });

  final _MapRide ride;
  final LiveVehicleAnimator vehicle;
  final BitmapDescriptor vehicleIcon;
  final ActiveRideStage stage;
  final LatLng pickupPosition;
  final LatLng dropoffPosition;
  final String pickupAddress;
  final String dropoffAddress;
  final List<LatLng> stopPositions;
  final int stopCursor;
  final Map<RouteMarkKind, BitmapDescriptor> pinIcons;
  final TripRouteLines routeLines;
  final EdgeInsets padding;

  /// Job 18: the sheet over the map, and where the map stands under it.
  final Listenable sheet;
  final SheetMapPlace Function() place;
  final double cameraAnchor;
  final bool blockGestures;
  final LatLng initialTarget;
  final void Function(GoogleMapController) onMapCreated;

  /// TestFlight 123: see [CustomGoogleMap.onMapGone].
  final VoidCallback? onMapGone;
  final void Function(CameraPosition) onCameraMove;
  final VoidCallback onCameraIdle;
  final VoidCallback onUserGesture;

  @override
  State<_ThrottledVehicleMap> createState() => _ThrottledVehicleMapState();
}

class _ThrottledVehicleMapState extends State<_ThrottledVehicleMap>
    with WidgetsBindingObserver {
  Timer? _ticker;
  late LiveVehiclePose _pose;

  /// D-08: the moving car goes to the map on its own; the map widget (and
  /// with it every line and pin) is not rebuilt for it.
  late final ValueNotifier<Marker?> _car;

  @override
  void initState() {
    super.initState();
    // v0.18.144: the rider's live point (when the rider shares).
    LiveLocationHub.riderDot.addListener(_syncRider);
    WidgetsBinding.instance.addObserver(this);
    _pose = widget.vehicle.current;
    _car = ValueNotifier<Marker?>(_carMarker);
    if (!DriverRuntimeConfig.current.liveMapTicker) {
      return;
    }
    _ticker = Timer.periodic(const Duration(milliseconds: 33), (_) {
      // driver-u59: a route covering the trip turns tickers off here.
      if (!mounted || !TickerMode.valuesOf(context).enabled) {
        return;
      }
      final next = widget.vehicle.current;
      if (next.position.latitude == _pose.position.latitude &&
          next.position.longitude == _pose.position.longitude &&
          next.headingDegrees == _pose.headingDegrees) {
        return;
      }
      _pose = next;
      _car.value = _carMarker;
    });
  }

  /// Also when a page covers the trip and when reduced motion changes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRider();
  }

  @override
  void didUpdateWidget(covariant _ThrottledVehicleMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ride.id != widget.ride.id) _lastRider = null;
    _syncRider();
    if (!identical(oldWidget.vehicle, widget.vehicle)) {
      _pose = widget.vehicle.current;
    }
    if (!identical(oldWidget.vehicle, widget.vehicle) ||
        oldWidget.vehicleIcon != widget.vehicleIcon) {
      _car.value = _carMarker;
    }
  }

  @override
  void dispose() {
    LiveLocationHub.riderDot.removeListener(_syncRider);
    _riderDotExpiry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _rider.dispose();
    _ticker?.cancel();
    _car.dispose();
    super.dispose();
  }

  Marker get _carMarker => Marker(
    markerId: const MarkerId('driver'),
    position: _pose.position,
    // Compass heading; CustomGoogleMap draws the position arrow for the
    // camera (flat or tilted) with its halo.
    rotation: _pose.headingDegrees,
    flat: false,
    anchor: MoveraVehicleMarker.anchor,
    zIndexInt: 12,
    icon: widget.vehicleIcon,
    // No default map bubble on the car.
    consumeTapEvents: true,
    infoWindow: InfoWindow(title: MoveraVehicleMarker.ownTitle),
  );

  Timer? _riderDotExpiry;

  /// In the background the rider's wave rests (no timer).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncRider();

  /// Job 16 (owner 2026-12-22): the rider until pickup. Blue at the rider
  /// while the rider shares the location, gliding to each new place. No live
  /// location any more (sharing stopped, or no point for
  /// [LiveLocationHub.staleAfter]): grey at the last known place. Never one:
  /// grey at the pickup point, in place of the green pickup pin.
  late final _rider = RiderPinMarkers(onDrawn: _syncRider);
  bool _greenPickup = true;

  /// In memory only, for this ride, until pickup, its end or a cancel.
  LatLng? _lastRider;

  void _syncRider() {
    if (!mounted) return;
    final dot = LiveLocationHub.freshFor(widget.ride.id);
    _riderDotExpiry?.cancel();
    if (widget.ride.ended || widget.stage == ActiveRideStage.onTrip) {
      _lastRider = null;
      LiveLocationHub.forgetPlace(widget.ride.id);
      _rider.hide();
    } else {
      if (dot != null) {
        // It turns grey when it gets old, also with no new frame.
        final age = DateTime.now().difference(dot.at);
        _riderDotExpiry = Timer(
          LiveLocationHub.staleAfter - age + const Duration(milliseconds: 50),
          _syncRider,
        );
      }
      // A trip screen built again: the place seen before, if any.
      _lastRider ??= LiveLocationHub.lastPlaceOf(widget.ride.id)?.toLatLng();
      final known = _lastRider != null;
      if (dot != null) LiveLocationHub.rememberPlace(widget.ride.id, dot.point);
      _lastRider = dot?.point.toLatLng() ?? _lastRider;
      final app = WidgetsBinding.instance.lifecycleState;
      _rider.show(
        at: _lastRider ?? widget.pickupPosition,
        shared: dot != null,
        glide: known,
        // Nobody sees it, or reduced motion: it stands still, no timer.
        moving:
            DriverRuntimeConfig.current.liveMapTicker &&
            TickerMode.valuesOf(context).enabled &&
            !MediaQuery.disableAnimationsOf(context) &&
            (app == null ||
                app == AppLifecycleState.resumed ||
                app == AppLifecycleState.inactive),
        info: dot == null
            ? InfoWindow.noText
            : InfoWindow(title: tr.liveRiderLive(LiveLocationHub.riderLabel)),
      );
    }
    // The green pin also stands in while the grey one is being painted.
    final green = _lastRider != null || !_rider.shown;
    if (green == _greenPickup) return;
    setState(() => _greenPickup = green);
  }

  /// The pins; they change only with the trip's step.
  Set<Marker> get _pins {
    final markers = <Marker>{};
    Marker pin(String id, LatLng at, RouteMarkKind kind) => Marker(
      markerId: MarkerId(id),
      position: at,
      icon: widget.pinIcons[kind] ?? BitmapDescriptor.defaultMarker,
      anchor: RouteMarkPins.pinAnchor,
      zIndexInt: 8,
      consumeTapEvents: true,
    );

    // Pins in the colour of what they mark: green pickup, orange stops,
    // black drop-off.
    if (widget.stage != ActiveRideStage.onTrip) {
      if (_greenPickup) {
        markers.add(pin('pickup', widget.pickupPosition, RouteMarkKind.pickup));
      }
    } else {
      for (var i = widget.stopCursor; i < widget.stopPositions.length; i++) {
        markers.add(
          pin('stop-$i', widget.stopPositions[i], RouteMarkKind.stop),
        );
      }
      markers.add(
        pin('dropoff', widget.dropoffPosition, RouteMarkKind.dropoff),
      );
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<Polyline>>(
      valueListenable: widget.routeLines,
      builder: (context, lines, _) => RepaintBoundary(
        child: SheetMapFrame(
          sheet: widget.sheet,
          place: widget.place,
          builder: (livePadding) => CustomGoogleMap(
            key: const ValueKey<String>('active-ride-map'),
            livePadding: livePadding,
            webLegal: _webRideLegal,
            initialPosition: CameraPosition(
              target: widget.initialTarget,
              zoom: DriverCameraPolicy.guidanceStartZoom,
              // Flat like every driver map (owner 2026-12-14).
              tilt: DriverCameraPolicy.tiltForZoom(
                DriverCameraPolicy.guidanceStartZoom,
              ),
            ),
            markers: _pins,
            liveMarker: _car,
            liveMarkers: _rider,
            polylines: lines,
            cameraAnchor: widget.cameraAnchor,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            webCameraControlEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            buildingsEnabled: false,
            indoorViewEnabled: false,
            scrollGesturesEnabled: !widget.blockGestures,
            zoomGesturesEnabled: !widget.blockGestures,
            rotateGesturesEnabled: !widget.blockGestures,
            tiltGesturesEnabled: false,
            mapType: MapType.normal,
            padding: widget.padding,
            onCameraMove: widget.onCameraMove,
            onCameraIdle: widget.onCameraIdle,
            onUserGesture: widget.onUserGesture,
            onMapCreated: widget.onMapCreated,
            onMapGone: widget.onMapGone,
          ),
        ),
      ),
    );
  }
}
