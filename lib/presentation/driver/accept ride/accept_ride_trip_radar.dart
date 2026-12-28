part of 'accept_ride.dart';

// Rule 25 (2026-12-11): moved word for word out of accept_ride_trip.dart
// (no behaviour change): the on-trip route refresh, the next-trip radar,
// the stop word, the cancel reason and the ride check.
extension _AcceptRideTripRadar on _AcceptRideState {
  Future<void> _refreshOnTripRoute({bool fitCamera = false}) async {
    await _refreshRoadRoute(force: true);
    if (!mounted || _stage != ActiveRideStage.onTrip) {
      return;
    }
    if (fitCamera) {
      await _fitRoute();
    }
  }

  void _toggleOnTripRadar() {
    if (_stage != ActiveRideStage.onTrip) {
      return;
    }
    if (_onTripRadarState == _OnTripRadarState.secured) {
      return;
    }
    if (_onTripRadarOn) {
      _stopOnTripRadar();
      unawaited(_serverNext.tellSwitch(on: false));
      return;
    }
    _onTripRadarDeclined = false;
    // v0.18.181 (owner 2026-11-28 "hold again"): ON also cancels going
    // offline after this trip (the hold's or Trip settings'); never locked.
    // The switch is told first: it clears the plan before the radar starts.
    final told = _serverNext.tellSwitch(on: true);
    _rebuild(() => _onTripRadarState = _OnTripRadarState.off);
    _startOnTripRadar();
    unawaited(_rideLifecycle.persistNow());
    unawaited(told);
  }

  /// R10-2: no next-trip offer while the Ride check is open. One already
  /// up steps back and waits; after the answer a waiting offer comes back
  /// if its time has not passed, otherwise it drops and Radar goes on.
  void _onRideCheckGate() {
    if (!mounted || _stage != ActiveRideStage.onTrip) {
      _nextTripOfferHeldAt = null;
      return;
    }
    if (RideCheckGate.open) {
      if (_onTripRadarState != _OnTripRadarState.offerAvailable) {
        return;
      }
      _nextTripOfferExpiry?.cancel();
      _nextTripOfferHeldAt = DateTime.now();
      _rebuild(() {
        _nextTripRadarOffer = null;
        _onTripRadarState = _OnTripRadarState.scanning;
      });
      _restoreRideSheet();
      return;
    }
    final heldAt = _nextTripOfferHeldAt;
    if (heldAt == null) {
      return;
    }
    _nextTripOfferHeldAt = null;
    if (_onTripRadarState != _OnTripRadarState.scanning ||
        _onTripRadarDeclined) {
      return;
    }
    // driver-45: an offer that was on screen keeps its deadline; only
    // the rest of its time is left.
    final left = _nextTripOfferDeadline?.difference(_offerNow());
    if ((left ??
            _AcceptRideState._onTripOfferLifetime -
                DateTime.now().difference(heldAt)) <=
        Duration.zero) {
      _nextTripOfferDeadline = null;
      _maybeScheduleOnTripRadarDemoOffer();
      return;
    }
    _presentOnTripOffer(left: left);
  }

  void _acceptNextTripRadar() {
    final offer = _nextTripRadarOffer;
    if (offer == null || _stage != ActiveRideStage.onTrip) {
      return;
    }
    if (_onTripRadarState == _OnTripRadarState.secured ||
        _onTripRadarState == _OnTripRadarState.matching) {
      return;
    }
    // On-trip Exclusive (2026-11-08): a server offer is accepted on the
    // server (POST /offers/{offerId}/accept).
    if (offer.serverOfferId != null) {
      unawaited(_serverNext.accept());
      return;
    }
    _rebuild(() => _onTripRadarState = _OnTripRadarState.matching);
    ExclusiveAnswers.instance.accepted();
    _nextTripOfferExpiry?.cancel();
    _restoreRideSheet();
    _nextTripRadarMatchTimer?.cancel();
    _nextTripRadarMatchTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || _stage != ActiveRideStage.onTrip) {
        return;
      }
      _secureNextTrip(offer);
    });
  }

  void _denyNextTripRadar() {
    if (_stage != ActiveRideStage.onTrip) {
      return;
    }
    if (_onTripRadarState == _OnTripRadarState.secured ||
        _onTripRadarState == _OnTripRadarState.matching) {
      return;
    }
    _nextTripRadarDemoTimer?.cancel();
    _nextTripRadarMatchTimer?.cancel();
    _nextTripOfferExpiry?.cancel();
    final server = _nextTripRadarOffer?.serverOfferId;
    _rebuild(() {
      // A server offer's No is for that offer only: the server sends the
      // next one when it has one.
      _onTripRadarDeclined = server == null;
      _nextTripRadarOffer = null;
      _onTripRadarState = _OnTripRadarState.scanning;
    });
    _restoreRideSheet();
    if (server != null) {
      _serverNext.declined(server);
    }
    // Owner 2026-10-27 (contract v0.8.0 §6.7): an Exclusive offer missed or
    // declined while the driver is on a trip never counts toward going
    // offline.
  }

  String _stopWord(int number) {
    return switch (number) {
      1 => tr.stopOrdinal1,
      2 => tr.stopOrdinal2,
      3 => tr.stopOrdinal3,
      4 => tr.stopOrdinal4,
      5 => tr.stopOrdinal5,
      _ => tr.stopOrdinalN(number),
    };
  }

  Future<void> _confirmCancellationReason(
    _TripCancellationReason reason, {
    bool nextTrip = false,
    bool fromReasons = false,
    double corner = 14,
    Future<void> Function()? otherReason,
  }) async {
    final isOnTrip = !nextTrip && _stage == ActiveRideStage.onTrip;
    final noShow =
        !nextTrip && reason.code == CancelReasons.current.noShow.code;

    var change = false;
    final confirmed = await showMoveraModalSheet<bool>(
      context: context,
      barrierColor: cancelBarrier,
      heightFactor: 1,
      fitContent: true,
      builder: (sheetContext) {
        return _cancelConfirmSheet(
          sheetContext,
          reason: reason,
          nextTrip: nextTrip,
          isOnTrip: isOnTrip,
          noShow: noShow,
          corner: corner,
          // Decision 319: "Change" goes back to the reasons.
          onChange: fromReasons
              ? () => change = popOwned(sheetContext, false)
              : null,
        );
      },
    );

    if (change && mounted) {
      if (otherReason != null) return otherReason();
      await _AcceptRideTripOptions(
        this,
      )._showCancellationReasons(nextTrip: nextTrip);
      return;
    }
    if (confirmed != true || !mounted) {
      return;
    }
    if (nextTrip) {
      _AcceptRideSheet(this)._cancelNextTrip(reason);
      return;
    }
    _submitTripCancellation(reason);
  }

  SafetyAlertTrip _safetyAlertTrip() => SafetyAlertTrip(
    tripId: widget.tripId,
    riderName: _riderName,
    riderRating: _riderRating,
    pickup: _pickupAddress,
    dropoff: _dropoffAddress,
    fare: _fare,
    category: widget.category,
    driverName: _driverName,
    vehicle: _vehicleLabel,
    plate: _vehiclePlate,
    position: _rideCheckGpsFresh
        ? GeoPointMaps.fromLatLng(_driverPosition)
        : null,
  );

  /// L-RIDECHECK-WEB-OFFLINE: on the web page with no live connection the
  /// server cannot ask, and the browser sends no position while the car
  /// stands: the app asks about a stop by its own clock. With a connection
  /// (the live stream open) the server asks. iPhone and Android: never.
  bool get _rideCheckByClock {
    if (!kIsWeb) return false;
    final realtime = _realtime;
    return !(realtime is ApiDriverRealtime && realtime.connected);
  }

  /// GPS can stay quiet while the car stands still.
  void _rideCheckTick() {
    if (!_rideCheckWatching || _liveUpdatesPaused) {
      // driver-u45: nobody watched; the stop clock restarts after.
      _rideCheckDetector.unwatched();
      return;
    }
    _openRideCheck(
      _rideCheckWithZone.tick(
        _rideCheckNow,
        gps: _rideCheckGpsFresh,
        atPlannedStop: _rideCheckAtPlannedStop,
        place: _rideCheckPlace,
        clockStop: _rideCheckByClock,
      ),
    );
  }

  /// Possible-crash hook: a very hard stop from a motion sensor adapter.
  void _rideCheckHardStop(DateTime at) {
    if (!_rideCheckWatching) {
      return;
    }
    _openRideCheck(_rideCheckWithZone.hardStop(at, place: _rideCheckPlace));
  }

  /// Demo tools on the island: shows the card for [trigger].
  void _openRideCheckDemo(RideCheckTrigger trigger) {
    if (!mounted || _rideCheck.active || _rideLifecycle.terminal) {
      return;
    }
    // Finished far from drop-off: plays the real Finish, so the card opens
    // right as the trip ends and the trip completes once answered.
    if (trigger == RideCheckTrigger.droppedFar &&
        _stage == ActiveRideStage.onTrip &&
        !_paidStopWait &&
        !_stageTransitioning &&
        _stopCursor >= _stopAddresses.length) {
      _rideCheckFinishDemo = true;
      unawaited(
        _advanceRide().whenComplete(() => _rideCheckFinishDemo = false),
      );
      return;
    }
    _openRideCheck(
      _rideCheckDetector.demo(
        trigger,
        _rideCheckNow,
        place: _rideCheckPlace,
        destination: _dropoffAddress,
      ),
    );
  }
}
