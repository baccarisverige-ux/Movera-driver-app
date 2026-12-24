part of 'home.dart';

// Map, location, and sheet presentation for DriverHome.
// Timers and fields stay on the state. Geometry and map controls are unchanged.

/// One size for the floating controls on Home: recenter, safety and the
/// top island.
const double _homeMapButtonSize = 48;

/// Faces of the top island's screen, in tap order.
enum _IslandFace { hidden, lastTrip, today, history }

const Duration _islandIdleTimeout = Duration(seconds: 5);

/// Set once the first-launch hint has been shown.
const String _islandHintSeenKey = 'home_island_hint_seen';

/// How long a just-finished trip's money counts as still updating. The
/// demo has no earnings service; a real one would confirm the amount.
const Duration _lastTripSettleTime = Duration(seconds: 4);

/// How far Home's own content starts below the top edge of the screen.
extension _HomeTop on _DriverHomeState {
  bool get _mapOnScreen => !showRideRequests && !hideMainPanel;

  /// The status bar over Home's map; 0 where a bar stands above Home.
  double get _homeTop => HomeEdgeFrame.topOf(context, map: _mapOnScreen);

  /// The top of the round buttons and the island.
  double get _islandTop => _homeTop + HomeIslandLook.underStatusBar;
}

extension _HomeMapSheet on _DriverHomeState {
  Future<void> _startDriverLocation({bool moveCamera = false}) async {
    final epoch = ++_locationEpoch;
    if (!_liveVisible) {
      return;
    }
    _place.search();
    // driver-u119: a stream already running keeps delivering under the
    // new epoch while the one-shot fix is awaited.
    if (_driverLocationSubscription != null) {
      _listenToDriverLocation();
    }
    try {
      // REMINDERS 144/145: the read started with the intro, else a new one.
      final position =
          await (DriverStartWarmup.take() ??
              _driverLocationService.getCurrentPosition());
      if (!mounted) {
        return;
      }
      if (!_liveVisible || epoch != _locationEpoch) {
        return;
      }
      final validInitial =
          position.isDisplayableAt(DateTime.now()) &&
          position.isUsableAt(DateTime.now());
      _HomeStartPosition(this)._applyDriverLocation(position);
      if (_driverLocationSubscription == null) {
        _listenToDriverLocation();
      }
      if (validInitial && (moveCamera || !_didCenterOnLiveLocation)) {
        _didCenterOnLiveLocation = true;
        await _animateToDriverLocation();
      }
    } catch (error) {
      if (!mounted || !_liveVisible || epoch != _locationEpoch) {
        return;
      }
      _rebuild(() {
        _hasLiveDriverLocation = false;
        _startLocationFailed = true;
      });
      _place.bad();
      // driver-u24, driver-r5-51, decision 2: approximate only, not
      // allowed or location off. The reason card says so above the radar
      // (driver group 3: a snackbar covered Go online).
      _HomeOnlineGate(this)._locationFailed(error);
      // A transient one-shot GPS failure must not leave Home without a
      // location subscription until the next app resume or recenter tap.
      // Continuous updates can recover when permissions/provider return.
      if (_driverLocationSubscription == null) {
        _listenToDriverLocation();
      }
    }
  }

  void _listenToDriverLocation() {
    final epoch = _locationEpoch;
    _driverLocationSubscription?.cancel();
    _driverLocationSubscription = _driverLocationService
        .watchPosition(distanceFilterMeters: 8)
        .listen(
          (location) {
            if (!mounted || !_liveVisible || epoch != _locationEpoch) {
              return;
            }
            final usable =
                location.isDisplayableAt(DateTime.now()) &&
                location.isUsableAt(DateTime.now());
            _HomeStartPosition(this)._applyDriverLocation(location);
            if (usable && !_didCenterOnLiveLocation) {
              _didCenterOnLiveLocation = true;
              unawaited(_animateToDriverLocation());
            }
          },
          onError: (Object error) {
            if (!mounted || !_liveVisible || epoch != _locationEpoch) {
              return;
            }
            _rebuild(() {
              _hasLiveDriverLocation = false;
              _startLocationFailed = true;
            });
            _place.bad();
            _HomeOnlineGate(this)._locationFailed(error);
          },
        );
  }

  /// Driver group 3: a destination picked as a bare point ("59.33,
  /// 18.06") gets its street address from the server's reverse geocode.
  void _nameDestination(String address, LatLng destination) {
    final places = LiveDriverServices.instance?.places;
    if (places == null || !LiveAddressLookup.unnamed(address)) {
      return;
    }
    unawaited(
      places.reverseGeocode(destination.latitude, destination.longitude).then((
        found,
      ) {
        if (found == null ||
            !mounted ||
            !_destinationModeActive ||
            _destinationPosition != destination) {
          return;
        }
        _rebuild(() => _destinationAddress = found);
      }),
    );
  }

  Future<void> _prepareDriverVehicleMarker() async {
    final icon = await MoveraVehicleMarker.createIcon();
    if (!mounted) {
      return;
    }
    _rebuild(() {
      _driverVehicleIcon = icon;
      // No car until the driver's position is known (no city fallback).
      if (_startPositionKnown) {
        _markers = _HomeStartPosition(this)._driverMarkers();
      }
    });
  }

  Future<void> _animateToDriverLocation() async {
    final location = _cameraLocation;
    if (location == null || !_liveVisible) {
      return;
    }
    _camera.update(
      location: location,
      route: _destinationModeActive ? _cameraRoute : null,
      navigating: false,
    );
  }

  Future<void> _zoomToDriverLocation() async {
    // Locate: back to the car at the street view (zoom 15, tilted).
    _camera.locate();
    await _startDriverLocation();
    if (mounted) {
      await _animateToDriverLocation();
    }
  }

  Widget _buildDriverLocationButton() {
    return PointerInterceptor(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          MapControlButton(
            key: const ValueKey<String>('driver-location-zoom'),
            tooltip: tr.recenter,
            size: _homeMapButtonSize,
            onTap: _zoomToDriverLocation,
            // The driver's own arrow, the same as his pin.
            child: const PositionArrowIcon(),
          ),
          // Live GPS indicator.
          Positioned(
            right: 2,
            top: 2,
            child: IgnorePointer(
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: _hasLiveDriverLocation && !_place.old
                      ? const Color(0xFF2F8F55)
                      : const Color(0xFFAAB2B6),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _homeMapObscuredBottom(BuildContext context) {
    // R11-7: the measured top of the offer card or deck, once known.
    final measured = _HomeOfferRoute(this)._offerCardObscured();
    if (measured != null) {
      return measured;
    }
    if (_outsideRadarOffer != null) {
      // The Exclusive sheet, its orb's upper half over the map.
      return MediaQuery.sizeOf(context).height * 0.4 +
          HomeOfferSheet.orbSize / 2;
    }
    if (_isDirectOfferRoutePreview || _radarHomeOffers.isNotEmpty) {
      return 188;
    }
    return MoveraSheetMetrics.collapsedHeight;
  }

  /// R11-7: the offer's whole trip, pickup → drop-off only (no drive to
  /// the pickup), with minute pins, fitted above the card or deck.
  Future<void> _previewDirectOfferRoute(_HomeDirectOffer offer) =>
      _previewTripRoute(
        offer.pickupPosition,
        offer.dropoffPosition,
        () => _HomeOfferRoute(this)._offerRouteMarkers(offer),
        labels: (
          OfferRouteMarks.minutes(offer.pickupMinutes),
          OfferRouteMarks.minutes(offer.tripMinutes),
        ),
        stops: [for (final stop in offer.stops) stop.point.toLatLng()],
      );

  /// A trip's route on the Home map, pickup → drop-off with [pins],
  /// fitted into the free space above the card or sheet: at once on the
  /// pins and [stops], again once the road is in.
  Future<void> _previewTripRoute(
    LatLng pickup,
    LatLng dropoff,
    Future<Set<Marker>> Function() pins, {
    required (String, String) labels,
    List<LatLng> stops = const <LatLng>[],
  }) async {
    if (!mounted) {
      return;
    }
    final generation = _mapPreviews.begin();
    bool isCurrent() =>
        mounted && _mapPreviews.owns(generation) && _isDirectOfferRoutePreview;

    final frame = _offerRouteFrame..stopLine();
    frame
      ..road = const <GeoPoint>[]
      ..framing = <LatLng>[pickup, dropoff, ...stops]
      ..pickupLabel = labels.$1
      ..dropoffLabel = labels.$2
      ..fitted = null;
    _rebuild(() {
      _isDirectOfferRoutePreview = true;
      _directOfferRouteMarkers = {};
      _directOfferRoutePolylines = <Polyline>{};
    });
    unawaited(_HomeOfferRoute(this)._fitOfferRoute());

    final markers = await pins();
    if (!isCurrent()) return;
    _rebuild(() => _directOfferRouteMarkers = markers);

    var roadPoints = const <LatLng>[];
    try {
      roadPoints = await _HomeOfferRoute(
        this,
      )._offerRoad(pickup, stops, dropoff);
      if (!isCurrent()) return;
    } catch (_) {
      if (!isCurrent()) return;
    }

    // The route request crossed an async gap: prove context is still mounted.
    if (!mounted || !isCurrent()) return;

    if (roadPoints.length >= 2) {
      _rebuild(() {
        _directOfferRoutePolylines = OfferRouteLine.polylines(roadPoints);
      });
      _HomeOfferRoute(this)._startRouteLine(roadPoints);
    }

    frame.framing = [
      ...MapPreviewGeneration.framingPoints(pickup, dropoff, roadPoints),
      ...stops,
    ];
    await _HomeOfferRoute(this)._fitOfferRoute();
  }

  /// The whole route between the island and the sheet (web maps ignore
  /// padding), zoomed by its length, like an offer's route. The driver
  /// asked for it, so it takes the map even after a pan.
  Future<void> _fitPoints(List<LatLng> points, {double padding = 80}) async {
    final geo = points.map(GeoPointMaps.fromLatLng).toList();
    final size = MediaQuery.sizeOf(context);
    final insets = _HomeOfferRoute(this)._homeMapInsets(context);
    final fit = fitRouteCamera(
      points: [
        for (var i = 0; i < geo.length; i++)
          // The destination pin stands above its point.
          RouteFitPoint(
            geo[i],
            left: 20,
            right: 20,
            down: 20,
            up: i == geo.length - 1 ? 56 : 20,
          ),
      ],
      free: _HomeOfferRoute(this)._offerFreeArea(size, insets),
      targetAt: kIsWeb
          ? size.center(Offset.zero)
          : insets.edgeInsets.deflateRect(Offset.zero & size).center,
    );
    if (fit == null) {
      return _camera.preview(geo, padding: padding);
    }
    await _camera.previewFit(
      fit,
      points: geo,
      padding: padding,
      takeOver: true,
    );
  }

  void _openDestinationModePicker() {
    // Decision 4: not while a Match or Accept is with dispatch.
    if (_HomeOfferRules(this)._claimInFlight) {
      return;
    }
    // R13-9: admin can switch the mode off per zone and limit it per day.
    final refusal = DestinationModeSession.instance.refusal();
    if (refusal != null) {
      IslandMessages.show(
        refusal == DestinationRefusal.off
            ? HomeIslandNotices.destinationOff
            : HomeIslandNotices.destinationsUsed,
      );
      return;
    }
    _closeHomeFloatingPopupsForSheet();
    if (_mainPanelPosition > 0.001 || isPanelOpen) {
      _panelController.close();
    }
    if (!mounted) {
      return;
    }

    // UI-07: one picker per tap burst, so one pick uses one daily use.
    pushSingle<DriverDestinationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => DriverDestinationPicker(
          // driver-u121: no origin without a real position, so the
          // picker skips its confirm step and invents no figures.
          origin: _knownDriverPosition,
          routeRepository: _roadRouteService,
        ),
      ),
    ).then((result) {
      if (!mounted || result == null) {
        return;
      }
      _activateDestinationMode(result);
    });
  }

  /// driver-u65: a destination set on the trip screen is the driver's
  /// destination here too once Home is visible again. It already counted
  /// for today, so taking it over is not a new use.
  void _adoptSessionDestination() {
    final session = DestinationModeSession.instance;
    final position = session.activePosition;
    if (position == null || session.expired()) {
      return;
    }
    final destination = position.toLatLng();
    if (_destinationModeActive && _destinationPosition == destination) {
      return;
    }
    unawaited(
      _activateDestinationMode(
        DriverDestinationResult(
          position: destination,
          address: session.activeAddress ?? '',
        ),
        adopted: true,
      ),
    );
  }

  /// driver-r5-9: Home is back on screen. The limit's Timer counts on the
  /// monotonic clock, which stops while the phone sleeps, but the limit is
  /// wall-clock time: re-armed from it, a destination whose time passed
  /// meanwhile ends now instead of filtering offers late.
  void _recheckDestinationLimit() {
    if (!_destinationModeActive) {
      return;
    }
    _destinationLimitTimer?.cancel();
    _armDestinationLimit();
  }

  void _clearDemoDestinationTrips() {
    _destinationDemoExclusive = null;
    final demo = _dispatch;
    if (demo is DemoDispatchRepository) {
      demo.clearDestinationTrips();
    }
  }

  /// Account on hold: the same white and grey sheet (owner 2026-12-23),
  /// with what is missing, Documents and My fleet.
  Widget _inactiveSheetFace() {
    final invitations =
        accountSessionOf(context)?.account?.pendingFleetInvitations ?? 0;
    final list = SingleChildScrollView(
      key: const ValueKey('hold-sheet-scroll'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Round 4 (live): the account is on hold with Movera; the
          // driver uploads documents and sees the fleet meanwhile.
          if (_liveHold) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                HomeSheetLook.pad,
                9.8,
                HomeSheetLook.pad,
                0,
              ),
              child: Text(
                _HomeAccount(this)._holdHeadline(),
                key: const ValueKey('hold-being-checked'),
                style: const TextStyle(
                  color: HomeSheetLook.text,
                  fontSize: 13.7,
                  height: 1.38,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            // Owner group 2 item 3 (and group 1): why the account cannot
            // go online yet, each with its fix.
            _HomeAccount(this)._remindersBox(),
            const SizedBox(height: 14.3),
            HomeSheetBand(
              child: Column(
                children: [
                  if (_liveAwaitsFleet) ...[
                    HomeSheetRow(
                      asset: AppAssets.homeBoldTaxi,
                      name: tr.vehicle,
                      status: tr.holdWaitingFleetVehicle,
                      statusKey: const ValueKey('hold-awaiting-fleet'),
                    ),
                    const HomeSheetLine(),
                  ],
                  HomeSheetRow(
                    key: const ValueKey('hold-documents'),
                    asset: AppAssets.homeBoldDocument,
                    name: tr.documents,
                    onTap: _openHoldDocuments,
                    trailing: const [HomeSheetChevron()],
                  ),
                  const HomeSheetLine(),
                  HomeSheetRow(
                    key: const ValueKey('hold-fleet'),
                    asset: AppAssets.homeBoldFleet,
                    name: tr.myFleet,
                    onTap: _openHoldFleet,
                    trailing: [
                      // Round 4b: invitations waiting for an answer.
                      if (invitations > 0) ...[
                        InvitationBadge(invitations),
                        const SizedBox(width: 8),
                      ],
                      const HomeSheetChevron(),
                    ],
                  ),
                ],
              ),
            ),
          ],
          // Owner 2026-11-24: no "Contact support" link here; support
          // stays in the side menu (Support).
          if (!_liveHold)
            TextButton(
              onPressed: _skipActivationDemo,
              child: Text(
                tr.skipDemo,
                style: const TextStyle(
                  color: HomeSheetLook.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
    return _sheetShape(
      // Owner 2026-11-24: scrolled content never passes under the radar
      // HOLD button. The button now stands at the bottom, so the list ends
      // above it wherever the sheet rests.
      ValueListenableBuilder<double>(
        valueListenable: _panelSlidePosition,
        child: Stack(
          children: [
            Positioned.fill(child: list),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 10,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00F1F2F7), HomeSheetLook.body],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        builder: (context, position, child) => Padding(
          padding: EdgeInsets.only(
            bottom:
                _orbTop +
                4 +
                (1 - position.clamp(0.0, 1.0)) *
                    (_homeExpandedHeight(context) -
                        MoveraSheetMetrics.collapsedHeight),
          ),
          child: child,
        ),
      ),
    );
  }

  void openDestinationPanel() {
    if (!mounted) {
      return;
    }
    _destinationOpenTimer?.cancel();
    _homeSheetPositionGuardTimer?.cancel();
    _snapSheet.stopSpring();
    _rebuild(() => hideMainPanel = true);
    _destinationOpenTimer = Timer(const Duration(milliseconds: 100), () {
      if (!mounted) {
        return;
      }
      if (!_driverSession.isOnline || !_destinationPanelController.isAttached) {
        _rebuild(() => hideMainPanel = false);
        return;
      }
      _destinationPanelController.open();
    });
  }

  void _setMapGesturesBlocked(bool value) {
    if (!mounted || _blockMapGestures == value) {
      return;
    }
    _rebuild(() {
      _blockMapGestures = value;
    });
  }

  void _onSheetPointerDown(PointerDownEvent event) {
    _sheetTrace.down();
    _sheetPointerActive = true;
    _sheetPointerLastY = event.position.dy;
    _sheetVelocity = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
    _sheetPointerVelocity = 0;
    _sheetPointerTravel = 0;
    _sheetPointerStartPos = _panelController.isAttached
        ? _panelController.panelPosition
        : 0;
    _homeSheetPositionGuardTimer?.cancel();
    _snapSheet.stopSpring();
    _setMapGesturesBlocked(true);
  }

  void _onSheetPointerMove(PointerEvent event) {
    _trackSheetPointer(event);
  }

  void _onSheetPointerEnd(PointerEvent event) {
    _trackSheetPointer(event);
    // driver-r4-37: the finger's speed over its last moves, by the
    // events' own time stamps. The up event repeats the last position,
    // so measured against it alone a flick read 0.
    _sheetPointerVelocity = event is PointerCancelEvent
        ? 0
        : _sheetVelocity.getVelocity().pixelsPerSecond.dy;
    _sheetTrace.up(_sheetPointerVelocity);
    _sheetPointerActive = false;
    // Resting at middle or fully open cannot suppress gestures on the
    // *exposed* area above the sheet. Its own overlay handles touch blocking.
    _setMapGesturesBlocked(false);
    if (!_panelController.isAttached) {
      return;
    }
    // A drag settles at once toward where the finger went, with the same
    // spring as a tap; no late correction afterwards.
    // An Exclusive card on top holds the sheet closed.
    if (_sheetPointerTravel > 6 && _outsideRadarOffer == null) {
      unawaited(_snapHomeSheet(velocity: _sheetPointerVelocity));
    }
  }

  /// Safety net only: if something outside a drag leaves the sheet
  /// between stages (e.g. a cancelled animation), settle it.
  void _scheduleHomeSheetPositionGuard({
    Duration delay = const Duration(milliseconds: 180),
  }) {
    _homeSheetPositionGuardTimer?.cancel();
    _homeSheetPositionGuardTimer = Timer(delay, () {
      if (!mounted ||
          _outsideRadarOffer != null ||
          _sheetPointerActive ||
          _snapSheet.isSpringing ||
          !_panelController.isAttached) {
        return;
      }

      final position = _panelController.panelPosition.clamp(0.0, 1.0);
      var nearestDistance = math.min(position.abs(), (1 - position).abs());
      if (_homeSheetInactive) {
        nearestDistance = math.min(
          nearestDistance,
          (position - _inactiveSheetStop).abs(),
        );
      }

      if (nearestDistance <= 0.025) {
        return;
      }
      unawaited(_snapHomeSheet(velocity: 0));
    });
  }

  Future<void> _closeDriverSheet() async {
    await _springPanelTo(0);
  }

  /// Owner 2026-11-26: the radar switch (online or offline) brings an open
  /// sheet down in one smooth ease ("Forgot about stop in the way").
  Future<void> _radarSheetDown() async {
    if (!_panelController.isAttached ||
        _panelController.panelPosition <= 0.003) {
      return;
    }
    _snapSheet.rangePx =
        _homeExpandedHeight(context) - MoveraSheetMetrics.collapsedHeight;
    await _snapSheet.easeTo(0);
  }

  /// Account on hold: the sheet still rests a little open to show what is
  /// missing. Every other Home sheet is closed or open, nothing else.
  bool get _homeSheetInactive => _activationHold && !isAccountActivated;

  /// That resting stop. The radar and the icons now stand at the bottom of
  /// this sheet too, so it rests high enough to show 134 pt of the list
  /// above the radar.
  double get _inactiveSheetStop {
    final range =
        _homeExpandedHeight(context) - MoveraSheetMetrics.collapsedHeight;
    const shown = _headHeight + 134 + 4 + _orbTop;
    return range <= 0
        ? 0.28
        : ((shown - MoveraSheetMetrics.collapsedHeight) / range).clamp(
            0.28,
            0.8,
          );
  }

  /// Open, the sheet fills the screen up to the status bar.
  double _homeExpandedHeight(BuildContext context) {
    return MediaQuery.sizeOf(context).height - _homeTop;
  }

  void _trackSheetPointer(PointerEvent event) {
    _sheetVelocity.addPosition(event.timeStamp, event.position);
    _sheetPointerTravel += (event.position.dy - _sheetPointerLastY).abs();
    _sheetPointerLastY = event.position.dy;
  }

  Future<void> _snapHomeSheet({double? velocity}) async {
    if (!_panelController.isAttached) {
      return;
    }
    _snapSheet.rangePx =
        _homeExpandedHeight(context) - MoveraSheetMetrics.collapsedHeight;
    final position = _panelController.panelPosition.clamp(0.0, 1.0);
    final v = velocity ?? _sheetPointerVelocity;
    final target = _homeSheetInactive
        ? MoveraSheetMetrics.directionalTarget(
            start: _sheetPointerStartPos,
            position: position,
            velocityPxPerSec: v,
            snap: _inactiveSheetStop,
          )
        : MoveraSheetMetrics.twoStopTarget(
            start: _sheetPointerStartPos,
            position: position,
            velocityPxPerSec: v,
          );
    if ((target - _lastSnapHapticAt).abs() > 0.04) {
      unawaited(HapticFeedback.lightImpact());
      _lastSnapHapticAt = target;
    }
    await _snapSheet.springTo(
      target,
      velocityPxPerSec: velocity ?? _sheetPointerVelocity,
    );
  }

  void _settleHomeSheet({double? velocity}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_snapHomeSheet(velocity: velocity));
    });
  }

  Future<void> _springPanelTo(double target, {double velocityPxPerSec = 0}) {
    _snapSheet.rangePx =
        _homeExpandedHeight(context) - MoveraSheetMetrics.collapsedHeight;
    return _snapSheet.springTo(target, velocityPxPerSec: velocityPxPerSec);
  }

  Widget _buildRadarMapBackdrop() {
    return SizedBox.expand(
      child: !_HomeStartPosition(this)._mapReady
          ? _HomeStartPosition(this)._locating()
          : CustomGoogleMap(
              key: _homeMapKey,
              initialPosition: _initialPosition,
              markers: _markers,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              webCameraControlEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: false,
              // Owner 24 Dec: the driver's map is flat (no raised
              // buildings, no tilt); two-finger rotation stays.
              buildingsEnabled: false,
              indoorViewEnabled: false,
              scrollGesturesEnabled: true,
              zoomGesturesEnabled: true,
              rotateGesturesEnabled: true,
              tiltGesturesEnabled: false,
              onUserGesture: _camera.userGesture,
              onTouching: (down) => _camera.touching = down,
              onCameraIdle: () {
                _cameraPort?.onIdle();
                _camera.browseSettled();
              },
              onCameraMove: (position) => _cameraPort?.onMove(position),
              mapType: MapType.normal,
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
                _cameraPort = GoogleDriverCameraPort(
                  controller,
                  onStatus: (status) {
                    if (status != null &&
                        mounted &&
                        ModalRoute.of(context)?.isCurrent == true) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(status),
                          action: SnackBarAction(
                            label: tr.retry,
                            onPressed: _camera.recenter,
                          ),
                        ),
                      );
                    }
                  },
                  initialPosition: _initialPosition,
                  reducedMotion: MediaQuery.disableAnimationsOf(context),
                );
                _camera.attach(_cameraPort!);
              },
              onTap: (LatLng position) {},
            ),
    );
  }

  Widget body({bool isDestinationPanel = false}) {
    final viewport = MediaQuery.sizeOf(context);
    final viewportWidth = viewport.width;
    final offerOnScreen = _HomeOfferRoute(this)._offerOnScreen;
    // The line's animated white part, once the route has faded fully in.
    final lightShown =
        offerOnScreen &&
        _exclusive.fade.value >= 1 &&
        _reservation.fade.value >= 1;
    ({Set<Marker> markers, Set<Polyline> polylines}) layersWith(
      Set<Polyline> light,
    ) => homeMapLayers(
      car: _markers,
      destinationMode: _destinationModeActive,
      destinationMarkers: _destinationRouteMarkers,
      destinationPolylines: _destinationRoutePolylines,
      offerMarkers: _directOfferRouteMarkers,
      offerPolylines: lightShown && light.isNotEmpty
          ? {..._directOfferRoutePolylines, ...light}
          : _directOfferRoutePolylines,
      offerOnScreen: offerOnScreen,
    );

    return SizedBox(
      height: viewport.height,
      width: viewportWidth,
      child: Stack(
        children: [
          if (!_HomeStartPosition(this)._mapReady)
            _HomeStartPosition(this)._locating()
          else
            ListenableBuilder(
              // G4-F6: the admin's events, and their icon once painted.
              listenable: Listenable.merge([
                _offerRouteFrame.flowLine,
                DriverEvents.instance,
                MoveraEventMarker.icon,
              ]),
              builder: (context, _) {
                final layers = layersWith(_offerRouteFrame.flowLine.value);
                unawaited(MoveraEventMarker.paintIcon());
                return _HomeOfferRoute(this)._homeMapUnderSheet(
                  (livePadding) => CustomGoogleMap(
                    key: _homeMapKey,
                    livePadding: livePadding,
                    webLegal: _webHomeLegal,
                    initialPosition: _initialPosition,
                    markers: withEventMarkers(
                      _HomeExclusive(this)._exclusiveFadedPins(
                        _HomeReservation(this)._fadedPins(layers.markers),
                      ),
                      DriverEvents.instance,
                      onTap: (event) =>
                          unawaited(showEventDetails(context, event)),
                    ),
                    polylines: _HomeExclusive(this)._exclusiveFadedLines(
                      _HomeReservation(this)._fadedLines(
                        OfferRouteLine.sized(
                          DriverRouteStyle.sized(
                            layers.polylines,
                            _routeZoomStep,
                          ),
                          _routeZoomStep,
                        ),
                      ),
                    ),
                    // Contract v0.7.2 §17: surge zones as colour only.
                    polygons: _isOnline ? _surgePolygons : const {},
                    myLocationEnabled: false,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    webCameraControlEnabled: false,
                    mapToolbarEnabled: false,
                    compassEnabled: false,
                    onUserGesture: _camera.userGesture,
                    onTouching: (down) => _camera.touching = down,
                    onCameraIdle: () {
                      _cameraPort?.onIdle();
                      _camera.browseSettled();
                    },
                    onCameraMove: (position) {
                      _cameraPort?.onMove(position);
                      final step = DriverRouteStyle.stepZoom(position.zoom);
                      if (step != _routeZoomStep) {
                        _rebuild(() => _routeZoomStep = step);
                      }
                    },
                    // Owner 24 Dec: flat, no tilt; rotation stays.
                    buildingsEnabled: false,
                    tiltGesturesEnabled: false,
                    mapType: MapType.normal,
                    padding: _HomeOfferRoute(this)._homeMapPadding(context),
                    onMapCreated: (GoogleMapController controller) {
                      _mapController = controller;
                      _cameraPort = GoogleDriverCameraPort(
                        controller,
                        onStatus: (status) {
                          if (status != null &&
                              mounted &&
                              ModalRoute.of(context)?.isCurrent == true) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(status),
                                action: SnackBarAction(
                                  label: tr.retry,
                                  onPressed: _camera.recenter,
                                ),
                              ),
                            );
                          }
                        },
                        initialPosition: _initialPosition,
                        reducedMotion: MediaQuery.disableAnimationsOf(context),
                      );
                      _camera.attach(_cameraPort!);
                      if (_hasLiveDriverLocation) {
                        unawaited(_animateToDriverLocation());
                      }
                    },
                    onTap: (LatLng position) {},
                  ),
                );
              },
            ),
          if (!isDestinationPanel) const HomeTopFade(),
          isDestinationPanel
              ? Align(
                  alignment: Alignment.center,
                  child: Image.asset(
                    AppAssets.destinationSelected,
                    height: ResSize.h * 241,
                  ),
                )
              : SizedBox(),
          isDestinationPanel
              ? Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 140, right: 30),
                    child: InkWell(
                      onTap: () {
                        showSafetyToolKitSheet(context);
                      },
                      child: Image.asset(
                        AppAssets.direction,
                        height: ResSize.h * 90,
                      ),
                    ),
                  ),
                )
              : SizedBox(),

          Visibility(
            visible: true,
            child: Padding(
              padding:
                  EdgeInsets.symmetric(
                    vertical: ResSize.h * 55,
                    horizontal: screenHorizPadding,
                  ) +
                  EdgeInsets.only(top: _homeTop),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The top island is drawn above the scrim, further down.
                  const SizedBox(height: _homeMapButtonSize),
                  // Destination mode shows on the island (R10-9).
                  // Audit B3: the airport queue is a sample until the real
                  // queue is built (G15 Q5); demo builds only.
                  if (isDestinationPanel && driverDemoFeatures)
                    Padding(
                      padding: EdgeInsets.only(top: ResSize.h * 12),
                      child: InAirportQueue(),
                    ),
                  // Fix job 9 (§60): the real airport queue place (live
                  // builds); shown only while he is in a queue.
                  if (!driverDemoFeatures && LiveDriverServices.active)
                    Padding(
                      padding: EdgeInsets.only(top: ResSize.h * 12),
                      child: const AirportQueueCard(),
                    ),
                ],
              ),
            ),
          ),

          if (!isDestinationPanel)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              right: 16,
              bottom: 138,
              child: _buildDriverLocationButton(),
            ),
          if (!isDestinationPanel)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              left: 16,
              bottom: 138,
              child: MapControlButton(
                key: const ValueKey<String>('home-safety-button'),
                tooltip: tr.safetyToolkit,
                size: _homeMapButtonSize,
                onTap: () => showSafetyToolKitSheet(context),
                // Owner 24 Dec: the rider app's own shield, its own colours.
                child: Image.asset(
                  AppAssets.safetyKitShield,
                  width: 20,
                  height: 24,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          if (!isDestinationPanel &&
              _mainPanelPosition <= 0.04 &&
              _outsideRadarOffer == null &&
              _radarHomeOffers.isNotEmpty)
            Positioned(
              // Keyed so the deck keeps its order when siblings come and go.
              key: const ValueKey<String>('radar-home-deck-slot'),
              left: 14,
              width: math.max(0, viewportWidth - 28),
              // Clears the safety and recenter buttons below it.
              bottom: 138 + _homeMapButtonSize + 12,
              // R10-12: the deck keeps its drags and flings, gaps and
              // peeking cards included; the map moves only outside it.
              // On web the interceptor keeps pointers off the map view.
              child: PointerInterceptor(
                child: GestureDetector(
                  key: const ValueKey<String>('radar-home-deck-guard'),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (_) {},
                  child: _HomeOfferRoute(this)._measureOfferCard(
                    _HomeOfferRadar(this)._buildRadarOffersTray(),
                    (height) =>
                        _HomeOfferRoute(this)._offerCardMeasured(deck: height),
                  ),
                ),
              ),
            ),
          if (!isDestinationPanel) ...[
            // Just under the clock and the notch.
            Positioned(
              left: 0,
              right: 0,
              top: _islandTop - HomeIslandLook.above,
              // Opening the sheet pushes the island off the top; it comes
              // back as the sheet goes down.
              child: ValueListenableBuilder<double>(
                valueListenable: _panelSlidePosition,
                child: _buildTopIsland(viewportWidth),
                builder: (context, panelPosition, island) {
                  final push = Curves.easeIn.transform(
                    ((panelPosition - 0.12) / 0.6).clamp(0.0, 1.0),
                  );
                  final lift = _homeTop + HomeIslandLook.touch + 24;
                  return IgnorePointer(
                    key: const ValueKey<String>('home-island-push'),
                    ignoring: push > 0.5,
                    child: Opacity(
                      opacity: 1 - push,
                      child: Transform.translate(
                        offset: Offset(0, -lift * push),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: island,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// A posted message: show it now if the screen is free, or replace an
  /// outdated one of the same group and ride.
  void _onIslandMessagesChanged() {
    if (!mounted) {
      return;
    }
    final current = _islandMessage;
    final next = IslandMessages.peek();
    if (current != null && next != null && next.replaces(current)) {
      _islandMessageTimer?.cancel();
      _islandMessage = null;
    }
    _showNextIslandMessage();
  }

  /// D3.2 (driver-u110/u126): while a screen covers Home (a trip, a
  /// menu screen) or the app is away, messages wait in the queue; Home
  /// shows them once it is back on top.
  void _showNextIslandMessage() {
    if (!mounted || !_liveVisible || _islandMessage != null) {
      return;
    }
    final next = IslandMessages.take();
    if (next == null) {
      return;
    }
    _islandWakeTimer?.cancel();
    _rebuild(() {
      _islandWake = 2;
      _islandMessage = next;
      _islandMessageSeq++;
    });
    _islandMessageTimer?.cancel();
    _islandMessageTimer = Timer(next.priority.duration, _endIslandMessage);
  }

  /// A saved-trip problem: a heads-up on the island and a sheet that
  /// stays until the driver acts, since a tap only closes the island.
  void _tripProblem(IslandMessage notice, String message, {String? action}) {
    IslandMessages.show(notice);
    unawaited(
      showTripProblemSheet(
        context,
        title: notice.title,
        message: message,
        actionLabel: action ?? tr.retry,
        onAction: () => unawaited(_restoreActiveRideIfNeeded()),
      ),
    );
  }

  /// Launch: small island, it grows after a beat, then its screen turns on.
  void _startIslandWake() {
    _islandWakeTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) {
        return;
      }
      _rebuild(() => _islandWake = 1);
      _islandWakeTimer = Timer(const Duration(milliseconds: 560), () {
        if (!mounted) {
          return;
        }
        _rebuild(() => _islandWake = 2);
        unawaited(_showIslandHintOnce());
      });
    });
    _scheduleLastTripSettle();
    _HomeMapIsland(this)._refreshLastTripTip(auto: true);
  }

  void _onLastTripChanged() {
    if (!mounted) {
      return;
    }
    _rebuild(() {});
    _scheduleLastTripSettle();
  }

  void _closeHomeFloatingPopupsForSheet() {
    if (!showRideRequests && !_isDirectOfferRoutePreview) {
      return;
    }

    _mapPreviews.cancel();
    _camera.endPreview();
    _rebuild(() {
      showRideRequests = false;
      _isDirectOfferRoutePreview = false;
      _directOfferRouteMarkers = {};
      _directOfferRoutePolylines = {};
    });
  }

  Future<void> _maybeShowAppUpdatePrompt() async {
    if (_updatePromptShown ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final update = _adminHomeConfig.update;
    // BQ-V46 (G6): against the real build version, not a hard-coded one.
    if (!appUpdateOffered(update)) {
      return;
    }

    _updatePromptShown = true;

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: !update.mandatory,
      enableDrag: !update.mandatory,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return AppUpdateSheet(update: update);
      },
    );
  }

  /// How far the open sheet has covered the dock's notch: 0 closed,
  /// 1 once the sheet has risen a little. The notch flattens over it.
  static double _notchCover(double position) =>
      (position / 0.10).clamp(0.0, 1.0);

  /// The four dock icons, fixed at the bottom of the sheet from closed to
  /// open. Closed, it carries the notch for the radar; as the sheet opens
  /// over it the notch flattens into plain white.
  Widget _homeDockFooter() {
    return _sheetPointer(
      SizedBox(
        width: MediaQuery.sizeOf(context).width,
        height: MoveraSheetMetrics.collapsedHeight,
        child: AnimatedBuilder(
          animation: _panelSlidePosition,
          builder: (context, _) {
            final position = _panelSlidePosition.value;
            final cover = _notchCover(position);
            return DriverSheetNav.collapsedDock(
              context: context,
              scaffoldKey: _scaffoldKey,
              isOnline: _isOnline,
              hasRideOffers: _hasRideOffers || _radarHomeOffers.isNotEmpty,
              hasScheduledRideOffers: _hasScheduledRideOffers,
              goOnlinePulseController: _goOnlinePulseController,
              onOpenScheduledRides: _openScheduledRides,
              notchDepth: 58 * (1 - cover),
              elevation: 8 * (1 - cover),
              edgeOpacity: 1 - cover,
              openOpacity: cover,
            );
          },
        ),
      ),
    );
  }

  /// The sheet's white head: its height with its line, and the middle of
  /// the line that "Idag" and the arrow share.
  static const double _headHeight = 64;
  static const double _headLine = 40;

  /// The top of the radar orb, from the bottom of the screen.
  static const double _orbTop = MoveraSheetMetrics.collapsedHeight - 50 + 104;

  /// "Idag"'s place in the head: its middle on [_headLine] at normal text
  /// (19 pt x 1.31 high), (40 - 32) / ((64 - 24.89) / 2).
  static const Alignment _todayAlign = Alignment(
    0,
    (_headLine - _headHeight / 2) / ((_headHeight - 19 * 1.31) / 2),
  );

  static const TextStyle _todayStyle = TextStyle(
    color: HomeSheetLook.ink,
    fontSize: 19,
    height: 1.31,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.33,
  );

  /// The sheet position from which "Idag" starts to fade in: before it,
  /// its line would still be behind the fixed radar orb; 4 pt gap. The text
  /// is measured at the phone's own text size, so large text never shows
  /// behind the orb either.
  double _todayShowFrom(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: tr.today, style: _todayStyle),
      textDirection: Directionality.of(context),
      // The phone's own text-size setting (not the app's layout scaling).
      textScaler: MediaQueryData.fromView(
        View.of(context),
      ).textScaler.clamp(maxScaleFactor: 2),
      maxLines: 1,
    )..layout();
    final todayBottom =
        MoveraSheetMetrics.collapsedHeight - _headLine - painter.height / 2;
    painter.dispose();
    final range =
        _homeExpandedHeight(context) - MoveraSheetMetrics.collapsedHeight;
    if (range <= 0) return 0.02;
    final clear = (_orbTop + 4 - todayBottom) / range;
    return clear > 0.02 ? clear : 0.02;
  }

  static const Color _sheetInk = Color(0xFF121619);
  static const Color _sheetSub = Color(0xFF80888E);

  void _openDrivingTime() {
    final clock = DrivingTimeClock.instance;
    unawaited(
      _openDetailsSheet(
        title: tr.drivingTime,
        rows: [
          (last) => _todayRow(
            mark: MoveraMark.timer,
            label: tr.worked,
            value: DrivingTimeClock.hoursMinutes(clock.worked),
            last: last,
          ),
          (last) => _todayRow(
            mark: MoveraMark.route,
            label: switch (clock.restUntil) {
              null => tr.leftBeforeRest,
              _ => tr.restUntil,
            },
            value: switch (clock.restUntil) {
              final until? => clockLabel(until),
              null => DrivingTimeClock.hoursMinutes(clock.left),
            },
            last: last,
          ),
          // SV: the server's limit and offline reset (Driver.drivingTime)
          // once read, and the admin's break (drivingLimits.restMinutes).
          (last) => _todayRow(
            mark: MoveraMark.calendar,
            label: tr.workLimit,
            value: DrivingTimeClock.hoursMinutes(clock.workLimit),
            last: last,
          ),
          (last) => _todayRow(
            mark: MoveraMark.timer,
            label: tr.restAfterIt,
            value: DrivingTimeClock.hoursMinutes(clock.restLength),
            last: last,
          ),
          (last) => _todayRow(
            mark: MoveraMark.timer,
            label: tr.suggestedBreak,
            value: '${clock.rule.breakMinutes} min',
            last: last,
          ),
        ],
        // SV (owner "It's 12 hours driving (mean driving to pickup or on
        // trip) not online time"): only driving counts; the limit and the
        // offline reset are the clock's (the server's once read).
        note: tr.countsOnlyWhileDriving(
          clock.workLimit.inHours,
          clock.restLength.inHours,
        ),
      ),
    );
  }

  /// The white head: the grab handle, the arrow that closes the sheet and
  /// "Idag" on one line.
  Widget _sheetHead() {
    // The arrow's touch area; its middle is 26 pt from the edge.
    const button = 48.0;
    return Container(
      height: _headHeight,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: HomeSheetLook.headLine, width: 1.6),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 9,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 55,
                height: 4,
                decoration: BoxDecoration(
                  color: HomeSheetLook.handle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          Positioned(
            left: 26 - button / 2,
            top: _headLine - button / 2,
            width: button,
            height: button,
            child: Material(
              color: Colors.transparent,
              child: IconButton(
                key: const ValueKey<String>('home-sheet-close'),
                tooltip: tr.closeSheet,
                onPressed: () => unawaited(_closeDriverSheet()),
                padding: EdgeInsets.zero,
                icon: const HomeSheetChevron(
                  quarterTurns: 1,
                  size: 24.8,
                  stroke: 2,
                  color: HomeSheetLook.ink,
                ),
              ),
            ),
          ),
          Positioned(
            left: button + 8,
            right: button + 8,
            top: 0,
            // The whole head: at normal text "Idag" stands on the arrow's
            // line (its middle 40 pt down, [_todayAlign]); larger text
            // moves up inside the head instead of being cut at its foot.
            height: _headHeight,
            // Owner 2026-11-26: never shown while the sheet rests down
            // beside the radar; only once it is raised.
            child: ValueListenableBuilder<double>(
              valueListenable: _panelSlidePosition,
              // Owner 2026-12-03: "Idag" only shows once it is fully above
              // the radar orb, with a small gap (never half behind it).
              builder: (context, position, child) => Opacity(
                opacity: ((position - _todayShowFrom(context)) / 0.1).clamp(
                  0.0,
                  1.0,
                ),
                child: child,
              ),
              child: Align(
                alignment: _todayAlign,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 2,
                  child: KeepWordsText(
                    tr.today,
                    textKey: const ValueKey<String>('home-sheet-today'),
                    from: 1,
                    textAlign: TextAlign.center,
                    style: _todayStyle,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget panelColumn(ScrollController sc) {
    return _sheetShape(
      ListenableBuilder(
        listenable: DriverContentStore.instance,
        builder: (context, _) => ListView(
          key: const PageStorageKey<String>('driver-overview-list'),
          controller: sc,
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            0,
            0,
            0,
            MoveraSheetMetrics.collapsedHeight + 70,
          ),
          children: _todayList(),
        ),
      ),
    );
  }

  /// The sheet: its white head over [list] on the grey body.
  Widget _sheetShape(Widget list) {
    final content = ColoredBox(
      color: HomeSheetLook.body,
      child: Column(
        children: [
          _sheetHead(),
          Expanded(child: list),
        ],
      ),
    );
    // One shape from closed to open: the top notch the radar sits
    // in closed flattens as soon as the sheet rises.
    return ValueListenableBuilder<double>(
      valueListenable: _panelSlidePosition,
      child: content,
      builder: (context, position, child) => PhysicalShape(
        clipper: RadarSheetClipper(
          notchWidth: 126,
          notchDepth: 58 * (1 - _notchCover(position)),
          // The top corners get a little smaller at the top.
          cornerRadius: 24 - 6 * ((position - 0.9) / 0.1).clamp(0.0, 1.0),
        ),
        color: Colors.white,
        elevation: 8,
        shadowColor: const Color(0x3311181C),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}
