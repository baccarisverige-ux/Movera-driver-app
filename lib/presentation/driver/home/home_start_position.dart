part of 'home.dart';

// Where Home's map opens. Owner REMINDERS 144/145: the map is built at
// once (never a hidden wait longer than the intro) at the position known
// now (this run, saved last position, platform last fix), else the zone
// centre without a car, and moves when a position arrives.

/// First start only: longest wait for a position before the map opens.
const Duration _startWaitLimit = Duration(seconds: 8);

extension _HomeStartPosition on _DriverHomeState {
  /// Later starts: at once. The first start ever: once a position is
  /// known or location failed (refused, off), then at the country centre.
  bool get _mapReady =>
      !_firstStart || _startPositionKnown || _startLocationFailed;

  void _restoreStartPosition() {
    final cached = DriverStartPosition.cached;
    if (cached != null) {
      _useStartPosition(cached);
      return;
    }
    // First start: GPS that never answers (no permission answer, no
    // provider) must not keep the map hidden for good.
    if (_firstStart) {
      _startWait = Timer(_startWaitLimit, () {
        if (mounted && !_mapReady) {
          _rebuild(() => _startLocationFailed = true);
        }
      });
    }
    unawaited(
      DriverStartPosition.load().then((point) {
        if (point == null || !mounted || _startPositionKnown) {
          return;
        }
        _rebuild(() => _useStartPosition(point));
        // The map is already up at the zone centre: glide to the position
        // unless live GPS placed it first.
        if (!_didCenterOnLiveLocation) {
          _cameraLocation ??= _startTarget(point);
          unawaited(_HomeMapSheet(this)._animateToDriverLocation());
        }
      }),
    );
  }

  /// A camera target for a start position (saved, or a rough first fix):
  /// stamped now so the camera, which follows accurate fixes only, moves.
  DriverLocation _startTarget(GeoPoint point) => DriverLocation(
    point: point,
    measuredAt: DateTime.now(),
    accuracyMeters: 0,
  );

  void _useStartPosition(GeoPoint point) {
    _driverPosition = point.toLatLng();
    _startPositionKnown = true;
    _markers = _driverMarkers();
  }

  Set<Marker> _driverMarkers() => {
    Marker(
      markerId: const MarkerId('driver_location'),
      position: _driverPosition,
      infoWindow: InfoWindow(title: MoveraVehicleMarker.ownTitle),
      icon: _driverVehicleIcon,
      // Compass heading; CustomGoogleMap draws the position arrow for the
      // camera (flat or tilted) with its halo.
      flat: false,
      anchor: MoveraVehicleMarker.anchor,
      rotation: _driverHeading,
      alpha: _place.old ? HomePlace.oldAlpha : 1,
      zIndexInt: 12,
    ),
  };

  void _applyDriverLocation(DriverLocation location) {
    // TestFlight 123: dark mode Auto reads the sun here before the driver
    // goes online (told only; nothing kept or saved).
    DriverStartPosition.seen(location.point);
    _HomeOfferRadar(this)._feedMotion(location); // §3.3 Radar limits
    if (!mounted || !_liveVisible) {
      return;
    }
    _HomeOnlineGate(this)._locationWorks();
    if (!location.isDisplayableAt(DateTime.now())) {
      final offline = !_driverSession.isOnline && !_isGoingOnline;
      if (offline && location.isStartHintAt(DateTime.now())) {
        _applyOfflinePlace(location);
        return;
      }
      _place.bad(location);
      // Driver group 3 (live test: the map stayed on a zoomed-out
      // Stockholm): a fresh fix too rough for the car (a laptop's Wi-Fi
      // position) still opens the map where the driver is.
      if (!_didCenterOnLiveLocation && location.isStartHintAt(DateTime.now())) {
        _didCenterOnLiveLocation = true;
        // The map is already up (REMINDERS 145): the camera takes the
        // rough fix as a start target (it follows accurate fixes only).
        _cameraLocation = _startTarget(location.point);
        _rebuild(() {
          _driverPosition = location.point.toLatLng();
          _hasLiveDriverLocation = false;
          _startPositionKnown = true;
          _markers = _driverMarkers();
        });
        unawaited(_HomeMapSheet(this)._animateToDriverLocation());
        return;
      }
      _rebuild(() => _hasLiveDriverLocation = false);
      return;
    }

    final next = location.point.toLatLng();
    _cameraLocation = location;
    final heading = location.courseOr(_driverHeading);
    _rebuild(() {
      _driverPosition = next;
      _driverHeading = heading;
      _hasLiveDriverLocation = location.isUsableAt(DateTime.now());
      _startPositionKnown = true;
      _markers = _driverMarkers();
    });
    if (_hasLiveDriverLocation) {
      _place.good(location.point, measuredAt: location.measuredAt);
      unawaited(DriverStartPosition.save(location.point));
    }

    // Only leaving the route or a slow refresh asks for a new one.
    if (_destinationModeActive &&
        (!_hasLiveDriverLocation ||
            _destinationRouteRefetch.due(
              position: location.point,
              route: _cameraRoute,
              now: DateTime.now(),
            ))) {
      _HomeMapDestination(this)._refreshDestinationRoadRoute();
    }
    unawaited(_HomeMapSheet(this)._animateToDriverLocation());
  }

  /// Offline, a place too rough for a trip: only the car on his own map uses
  /// it. It is not saved, never sent, and no offer or route is asked with it
  /// ([_hasLiveDriverLocation] stays false).
  void _applyOfflinePlace(DriverLocation location) {
    final goes = _place.near(
      location,
      car: _startPositionKnown
          ? GeoPointMaps.fromLatLng(_driverPosition)
          : null,
    );
    _rebuild(() {
      _hasLiveDriverLocation = false;
      if (!goes) return;
      _cameraLocation = _startTarget(location.point);
      _driverPosition = location.point.toLatLng();
      _startPositionKnown = true;
      _markers = _driverMarkers();
    });
    if (!goes) return;
    _didCenterOnLiveLocation = true;
    unawaited(_HomeMapSheet(this)._animateToDriverLocation());
  }

  /// Decision 274: the car fades while its place is old, and is itself
  /// again with the first good fix.
  void _placeChanged() {
    if (!mounted) return;
    _rebuild(() {
      if (_startPositionKnown) _markers = _driverMarkers();
    });
  }

  /// "Location updating…" above the radar; not when location is off, not
  /// allowed or only approximate (the reason card says so).
  bool get _tellsOldPlace =>
      _place.tells &&
      _mapReady &&
      _gate.locationBlock == null &&
      _gate.location == null;

  /// Soft neutral surface while the first position is found.
  Widget _locating(BuildContext context) => ColoredBox(
    key: ValueKey<String>('home-map-locating'),
    color: MoveraTokens.of(context).locatingGround,
    child: Align(
      alignment: Alignment(0, -0.35),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Static on purpose: no endless animation on the map surface.
          DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0x1F2B3036),
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: EdgeInsets.all(7),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: MoveraTokens.of(context).locatingDot,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(dimension: 10),
              ),
            ),
          ),
          SizedBox(height: 12),
          Text(
            tr.findingYourLocation,
            style: TextStyle(
              color: MoveraTokens.of(context).locatingText,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}
