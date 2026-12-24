part of 'accept_ride.dart';

// Sheet, panel, and rider-contact presentation for AcceptRide.
// Trip lifecycle stays in the trip extension. This file does not change geometry.

extension _AcceptRidePanel on _AcceptRideState {
  void _setMapGesturesBlocked(bool value) {
    if (!mounted || _blockMapGestures == value) {
      return;
    }
    _rebuild(() {
      _blockMapGestures = value;
    });
  }

  Widget _mapOverlay({required Widget child}) {
    return PointerInterceptor(
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _setMapGesturesBlocked(true),
        onPointerUp: (_) => _setMapGesturesBlocked(false),
        onPointerCancel: (_) => _setMapGesturesBlocked(false),
        child: child,
      ),
    );
  }

  TripSheetMotion _newTripMotion() => TripSheetMotion(
    sheet: _snapSheet,
    position: _ridePanelPosition,
    snap: () => _rideSnapPoint(context),
    canDrag: () => !_incomingOfferOpen,
    scrollArea: () => _fullScrollKey.currentContext?.findRenderObject(),
    onRelease: _onRideSheetRelease,
    onOver: _sheet.holdOver,
  );
  void _onRideSheetPointerDown(PointerDownEvent event) {
    _sheetTrace.down();
    _sheet.touched();
    _ridePointerActive = true;
    _rideSheetPositionGuardTimer?.cancel();
    _tripMotion.drag.down(event);
    _setMapGesturesBlocked(true);
  }

  void _onRideSheetPointerMove(PointerMoveEvent event) =>
      _tripMotion.drag.move(event);
  void _onRideSheetPointerEnd(PointerEvent event) {
    _ridePointerActive = false;
    _tripMotion.drag.end(event);
  }

  /// A drag settles at once, toward where the finger went and with its
  /// speed; a tap is left to the buttons it hit.
  void _onRideSheetRelease(double velocity, double start) {
    _sheetTrace.up(velocity);
    // A small vibration when he opens it by hand.
    final open = _rideSnapPoint(context);
    final target = RideSheetRest.target(
      start: start,
      position: _ridePanelController.panelPosition,
      velocity: velocity,
      open: open,
    );
    if (start < .02 && target > 0) HapticFeedback.lightImpact();
    if (_sheet.over.value > 0) {
      _sheet.letGoOver();
      return;
    }
    unawaited(_snapRideSheet(velocity: velocity, start: start));
  }

  void _scheduleRideSheetPositionGuard({
    Duration delay = const Duration(milliseconds: 180),
  }) {
    _rideSheetPositionGuardTimer?.cancel();
    _rideSheetPositionGuardTimer = Timer(delay, () {
      if (!mounted ||
          _ridePointerActive ||
          _snapSheet.isSpringing ||
          !_ridePanelController.isAttached) {
        return;
      }

      final snap = _rideSnapPoint(context);
      final position = _ridePanelController.panelPosition.clamp(0.0, 1.0);
      final nearestDistance = math.min(
        position.abs(),
        math.min((position - snap).abs(), (1 - position).abs()),
      );
      if (nearestDistance <= 0.025) {
        return;
      }
      unawaited(_snapRideSheet(velocity: 0));
    });
  }

  /// As high as the sheet may go: the black top stays free.
  double _rideCap(BuildContext context) =>
      MediaQuery.sizeOf(context).height - RideTop.blackBottom(context) - 8;

  /// Pulled as high as it goes: down to under the waybill.
  double _rideExpandedHeight(BuildContext context) {
    final sizes = RideSheetSizes(context);
    final content = _fullMeasured;
    return _AcceptRideSheet(this)._keptRideExpanded(
      (content == null ? sizes.pulledGuess : sizes.head + content + sizes.foot)
          .clamp(
            sizes.small + 120,
            math.max(sizes.small + 121, _sheet.cap ?? _rideCap(context)),
          ),
    );
  }

  /// The position where the sheet is open.
  double _rideSnapPoint(BuildContext context) {
    final small = RideSheetSizes(context).small;
    final span = _rideExpandedHeight(context) - small;
    final open = (_rideMiddleTotal(context) - small) / span;
    // Nothing to pull out any more (a small phone, large text): one place.
    return open > .96 ? 1 : open.clamp(.08, 1);
  }

  /// The open sheet: down into the white card, which the lower part cuts.
  double _rideMiddleTotal(BuildContext context) {
    final sizes = RideSheetSizes(context);
    final content = _middleMeasured;
    return content == null
        ? sizes.openGuess
        : sizes.head + content + sizes.foot;
  }

  void _showRideMiddle() {
    if (!_ridePanelController.isAttached) {
      return;
    }
    // Same spring as a drag, so a tap and a slide feel the same.
    unawaited(_snapSheet.springTo(_rideSnapPoint(context), noOvershoot: true));
  }

  // The sheet's travel (rangePx) is kept by TripSheetMotion.keep on
  // every layout, so a re-measured sheet never jumps.
  Future<void> _snapRideSheet({double velocity = 0, double? start}) async {
    if (!_ridePanelController.isAttached) {
      return;
    }
    final snap = _rideSnapPoint(context);
    final pos = _ridePanelController.panelPosition.clamp(0.0, 1.0);
    final target = RideSheetRest.target(
      start: start ?? pos,
      position: pos,
      velocity: velocity,
      open: snap,
    );
    // A short way back to its place is soft, as in the approved film.
    final soft = (target - pos).abs() * _snapSheet.rangePx < 60;
    await _snapSheet.springTo(
      target,
      velocityPxPerSec: velocity,
      noOvershoot: !soft || target == 0,
      spring: soft && target > 0 ? RideSheetRest.spring : null,
    );
  }

  /// The trip's step on the island, e.g. "Waiting for Angelica".
  String get _islandStatus {
    final first = _passengerName.split(' ').first;
    return switch (_stage) {
      ActiveRideStage.headingToPickup => tr.headingToPickup,
      ActiveRideStage.waitingForRider => tr.waitingForFirst(first),
      _ => _stopCursor < _stopAddresses.length ? tr.toNextStop : tr.toDropOff,
    };
  }

  /// R13-18: a destination can be set during the trip too; next-trip
  /// offers then follow it. Admin's daily limit applies here as well.
  void _openDestinationPicker() {
    final refusal = OnTripDestination.refusalText();
    if (refusal != null) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(refusal)));
      return;
    }
    // UI-07: one picker per tap burst. UI-08: from the car, so a place
    // opens the confirm map (distance, time) as on Home.
    pushSingle<DriverDestinationResult>(
      context,
      MaterialPageRoute(
        builder: (_) => DriverDestinationPicker(
          origin: _driverPosition,
          routeRepository: _routeService,
        ),
      ),
    ).then((result) {
      if (!mounted || result == null) {
        return;
      }
      OnTripDestination.started(
        address: result.address,
        position: GeoPointMaps.fromLatLng(result.position),
      );
      _rebuild(() {
        _destinationActive = true;
        _destinationAddress = result.address;
        _destinationPosition = result.position;
      });
    });
  }

  void _openWaitingTime() {
    if (!_countingWait) {
      return;
    }
    showWaitingTimeSheet(
      context,
      readSeconds: () => _waitSeconds,
      fullyPaid: _paidStopWait,
      terms: _waitTerms,
      // Q5: the rider's waiting cost so far as the server counts it.
      chargedSoFar: _paidStopWait ? null : _live?.waiting?.chargedSoFar,
      // Q2: the zone's rule, from the trip's terms.
      cancelAfterArrivedIsNoShow:
          !_paidStopWait && (_live?.terms?.cancelAfterArrivedIsNoShow ?? false),
      noShowAt: _paidStopWait ? null : _live?.waiting?.noShowAt,
      noShowDriverShare: _paidStopWait ? null : _noShowDriverShare,
      onNoShow: _paidStopWait
          ? null
          : () {
              if (_waitSeconds < _noShowWaitSeconds || !mounted) {
                return;
              }
              _AcceptRideTripRadar(
                this,
              )._confirmCancellationReason(_AcceptRideState._noShowReason);
            },
    );
  }

  /// G5 re-check 2026-10-30: the trip sheet's "Trip settings" button
  /// opened the car types; it opens the driver's trip settings (the
  /// navigation app, status item 3), which lead to the car types.
  void _openTripSettings() {
    pushSingle(
      context,
      MaterialPageRoute<void>(builder: (_) => const TripSettings()),
    );
  }

  /// The shield: Safety toolkit with Call 112. It is within reach in every
  /// frame of a ride (Fable 3, 2026-12-22), so it has a place for each state
  /// of the page.
  Widget _shieldButton(String key) => tripShieldButton(context, key: key);

  /// The map buttons leave while the sheet opens; the open sheet has its own
  /// safety button. Until that one is whole on the screen (also a small
  /// phone, large text) the shield stays, just above the sheet, never on it.
  Widget _buildShieldAboveSheet({
    required double Function(double pos) bottom,
  }) => ListenableBuilder(
    listenable: Listenable.merge([_ridePanelPosition, _tripMotion.fullScroll]),
    builder: (context, _) {
      final pos = _ridePanelPosition.value.clamp(0.0, 1.0);
      return Positioned(
        right: 14,
        bottom: bottom(pos),
        child:
            _AcceptRideNewSheet(this)._openness(pos) < .5 ||
                _AcceptRideNewSheet(this)._safetyInSight(pos) ||
                _incomingOfferOpen
            ? const SizedBox.shrink()
            : _mapOverlay(
                child: _shieldButton('active-ride-safety-above-sheet'),
              ),
      );
    },
  );

  /// driver-u66: the label is bounded to the screen and lets touches
  /// through to the map; only the buttons are a map overlay.
  Widget _buildMapControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // The demo's own offers only: a live trip (a real rider, offers from
        // movera-server) is never labelled "Demo offers".
        if (!LiveDriverServices.active) ...[
          IgnorePointer(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(0, MediaQuery.sizeOf(context).width - 28),
              ),
              child: Text(
                _freshRadarLocation
                    ? tr.demoOffers
                    : tr.demoOffersLiveLocationUnavailableStale,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        _mapOverlay(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _shieldButton('active-ride-safety-button'),
              if (!_browsing) ...[
                const SizedBox(height: 12),
                // G5 status item 3: the app the driver chose in Trip
                // settings (Google Maps by default), shown as its logo (owner G5-3).
                ValueListenableBuilder<NavigationApp>(
                  valueListenable: NavigationAppSetting.current,
                  builder: (context, app, _) => MapControlButton(
                    key: const ValueKey<String>(
                      'active-ride-navigation-button',
                    ),
                    tooltip: app == NavigationApp.waze
                        ? tr.navigateWithWaze
                        : tr.navigateWithGoogleMaps,
                    size: 56,
                    fill: MapControlButton.googleGrey,
                    onTap: _openNavigationApp,
                    // Owner G5-3: the original look — the chosen app's logo
                    // (Google Maps keeps its logo; Waze its logo), no text.
                    child: SvgPicture.asset(
                      app == NavigationApp.waze
                          ? AppAssets.mapWaze
                          : AppAssets.mapGoogle,
                      key: ValueKey<String>(
                        app == NavigationApp.waze
                            ? 'active-ride-navigation-waze-logo'
                            : 'active-ride-navigation-google-logo',
                      ),
                      width: 26,
                      height: 26,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Browsing: a soft ring grows and fades around recenter.
                  if (_camera.mode == DriverCameraMode.browsing)
                    Positioned(
                      left: -18,
                      right: -18,
                      top: -18,
                      bottom: -18,
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _browsePulse,
                          builder: (context, _) {
                            final t = Curves.easeOutCubic.transform(
                              _browsePulse.value,
                            );
                            const blue = Color(0xFF3B7DD8);
                            final size = 56 + 36 * t;
                            return Center(
                              key: const ValueKey<String>(
                                'active-ride-recenter-pulse',
                              ),
                              child: Container(
                                width: size,
                                height: size,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: blue.withValues(alpha: 0.16 * (1 - t)),
                                  border: Border.all(
                                    color: blue.withValues(
                                      alpha: 0.42 * (1 - t),
                                    ),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  MapControlButton(
                    key: const ValueKey<String>('active-ride-recenter-button'),
                    tooltip: tr.recenter,
                    size: 56,
                    fill: MapControlButton.recenterBlue,
                    // Follows the car again at the locate view and brings the
                    // sheet back; the same quiet window as leaving browse.
                    onTap: () =>
                        _AcceptRideTrip(this)._exitBrowse(locate: true),
                    child: SvgPicture.asset(
                      AppAssets.mapRecenter,
                      width: 24,
                      height: 24,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openNavigationApp() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final target = _approachTarget ?? _dropoffPosition;
    final app = NavigationAppSetting.current.value;
    final uri = app.directionsTo(target.latitude, target.longitude);
    final opened = await _externalMapAction.run(
      context,
      () =>
          widget.launchExternalMap?.call(uri) ??
          launchUrl(uri, mode: LaunchMode.externalApplication),
    );
    if (opened == false &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            app == NavigationApp.waze
                ? tr.wazeIsUnavailable
                : tr.googleMapsIsUnavailable,
          ),
        ),
      );
    }
  }
}
