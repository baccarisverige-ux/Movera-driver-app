part of 'accept_ride.dart';

/// A live build (`MOVERA_AUTH_REQUIRED`): each trip step is the server's
/// command first (`POST /trips/{tripId}/arrive`, `board` + `start`,
/// `complete`, `no-show`, `cancel`), and the screen moves only once the
/// server took it. A refusal or no connection is shown to the driver and
/// the trip stays where it was. The demo has no [LiveDriverServices]: every
/// step there is local, as before.
extension _AcceptRideLive on _AcceptRideState {
  LiveTripCommands? get _liveTrips => LiveDriverServices.instance?.trips;

  /// `pickupWaiting.follow` (moved out of accept_ride_trip.dart, Rule 25).
  /// S6 I-3 (2026-11-07): the read also moves the trip, the same way as
  /// a stream event (arrived, on board, a cancel, a no-show, the trip
  /// given back), not only the ETA and the waiting; 403/404 is the trip
  /// taken from this driver, as on the stream.
  /// [always]: also with the stream open (a step got no answer).
  Future<void> _followTickMoved({bool always = false}) async {
    if (!mounted || _rideLifecycle.terminal || _liveUpdatesPaused) return;
    final realtime = _realtime;
    if (!always && realtime is ApiDriverRealtime && realtime.connected) return;
    final trips = _liveTrips;
    if (trips == null) return;
    final read = await trips.follow(widget.tripId);
    if (!mounted || _rideLifecycle.terminal) return;
    final projection = read.trip;
    if (projection == null) {
      if (read.gone && !trips.isOwnEcho(widget.tripId, 'searching')) {
        _pollMoved(TripStatus.searching, null);
      }
      return;
    }
    _AcceptRideTrip(
      this,
    )._applyLive(TripLiveDetails.fromProjection(projection));
    final wire = projection['status'];
    final status = wire is String ? TripStatusWire.tryParse(wire) : null;
    final version = projection['version'];
    if (status == null ||
        trips.isOwnEcho(
          widget.tripId,
          wire as String,
          version: version is num ? version.toInt() : null,
          finish: projection['finish'],
        )) {
      return;
    }
    _pollMoved(status, projection);
  }

  /// The poll saw [status]: a status ahead of the screen goes through the
  /// projection drain like a stream event (the sequence gate is the
  /// stream's: this read has no sequence).
  void _pollMoved(TripStatus status, Map<String, dynamic>? projection) {
    final ahead = switch (status) {
      _ when status.isTerminal || status.isReleasedToDispatch => true,
      TripStatus.arrived => _stage == ActiveRideStage.headingToPickup,
      TripStatus.riderOnboard ||
      TripStatus.inTrip ||
      TripStatus.approachingDropoff => _stage != ActiveRideStage.onTrip,
      _ => false,
    };
    if (!ahead || _pendingProjection != null) return;
    final now = DateTime.now().toUtc();
    final version = projection?['version'];
    _pendingProjection = DriverRealtimeEvent(
      eventId: 'poll-${widget.tripId}-${status.wireName}',
      tripId: widget.tripId,
      kind: DriverRealtimeKind.tripProjection,
      sequence: 0,
      version: version is num ? version.toInt() : 0,
      at: now,
      serverTime: now,
      status: status,
      projection: projection,
    );
    unawaited(_drainProjection());
  }

  /// The trip screen opened on an accepted trip: on the way to the pickup.
  void _beginLiveTrip() {
    final trips = _liveTrips;
    if (trips == null) {
      return;
    }
    unawaited(() async {
      final begun = await trips.begin(widget.tripId);
      if (_startRefusedForLater(trips, begun) ||
          (begun.ok && keptForLater(trips.projectionOf(widget.tripId)))) {
        await _leaveForScheduledRides(begun.message);
      }
    }());
  }

  bool _startRefusedForLater(LiveTripCommands trips, LiveTripOutcome outcome) {
    final error = outcome.error;
    return !outcome.ok &&
        startRefusedForLater(
          trips.projectionOf(widget.tripId),
          error is ApiError ? error.detail : null,
        );
  }

  /// W1-14: this booked ride does not start now. It stays the driver's, so
  /// nothing ends on the server: the page lets go of it and Scheduled rides
  /// › Accepted opens in its place, with [why] when the server said so.
  Future<void> _leaveForScheduledRides(String? why) async {
    if (!mounted || _rideLifecycle.terminal) return;
    // Leaves also when the phone's storage failed: the page has no ride.
    await _rideLifecycle.leaveForLater();
    if (!mounted) return;
    _AcceptRideTrip(this)._letTripGo();
    final navigator = _AcceptRideTrip(this)._navigatorAtTripRoute();
    if (why != null) _showServerRefusal(why);
    unawaited(
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ScheduledRidesScreen(
            dispatchRepository: widget.dispatchRepository,
            accepted: true,
          ),
        ),
      ),
    );
  }

  /// True when the step may go on here: the server recorded it (or this is
  /// the demo; call sites only await it in a live build, so the demo's
  /// steps stay synchronous). Otherwise the driver reads why.
  Future<bool> _serverStep(
    Future<LiveTripOutcome> Function(LiveTripCommands trips) step,
  ) async {
    final trips = _liveTrips;
    if (trips == null) {
      return true;
    }
    final LiveTripOutcome outcome;
    try {
      outcome = await step(trips);
    } catch (error, stack) {
      DriverLog.error('Trip step failed', error, stack);
      _showServerRefusal(liveTripErrorMessage(error));
      return false;
    }
    if (outcome.ok) {
      // G5 live test: the answer's projection (after `arrive`: the
      // server's `waiting.freeUntil` / `noShowAt`) reaches the screen
      // here; its echo on the stream is this phone's own and is dropped.
      if (trips.projectionOf(widget.tripId) case final known?) {
        _AcceptRideTrip(this)._applyLive(TripLiveDetails.fromProjection(known));
      }
      return true;
    }
    if (_startRefusedForLater(trips, outcome)) {
      await _leaveForScheduledRides(outcome.message);
      return false;
    }
    // A: a payment change shows the new collect step, not a refusal.
    if (!trips.paymentChangedOn(widget.tripId)) {
      _applyRefused(trips, outcome);
      _showServerRefusal(outcome.message!);
    }
    return false;
  }

  /// "Start trip" on the server (`board` then `start`). Contract v0.18.8
  /// (owner G6 decision 2): a trip with `pinRequired` first asks the
  /// driver for the rider's 4-digit code; a `pin_required` / `pin_wrong` /
  /// `pin_locked` answer opens the same step. True once started.
  Future<bool> _startOnServer() async {
    final trips = _liveTrips;
    if (trips == null) return true;
    if (trips.needsPin(widget.tripId)) return _startWithPin(trips);
    final LiveTripOutcome outcome;
    try {
      outcome = await trips.start(widget.tripId);
    } catch (error, stack) {
      DriverLog.error('Trip step failed', error, stack);
      _showServerRefusal(liveTripErrorMessage(error));
      return false;
    }
    if (outcome.ok) {
      _applyKnown(trips);
      return true;
    }
    _applyRefused(trips, outcome);
    final pin = PickupPinOutcome.fromError(outcome.error);
    if (pin.aboutPin) return _startWithPin(trips, first: pin);
    _showServerRefusal(outcome.message!);
    return false;
  }

  Future<bool> _startWithPin(
    LiveTripCommands trips, {
    PickupPinOutcome? first,
  }) async {
    if (!mounted) return false;
    return showPickupPinSheet(
      context,
      first: first,
      submit: (pin) async {
        final LiveTripOutcome outcome;
        try {
          outcome = await trips.start(widget.tripId, pin: pin);
        } catch (error, stack) {
          DriverLog.error('Trip step failed', error, stack);
          return PickupPinOutcome(
            PickupPinResult.failed,
            message: liveTripErrorMessage(error),
          );
        }
        if (outcome.ok) {
          _applyKnown(trips);
          // Owner 2026-11-29: the ride-start chime, once, after start.
          unawaited(OnlineSwitchSound.rideStarted());
          return const PickupPinOutcome.ok();
        }
        _applyRefused(trips, outcome);
        return PickupPinOutcome.fromError(
          outcome.error,
          fallback: outcome.message,
        );
      },
    );
  }

  void _applyKnown(LiveTripCommands trips) {
    if (trips.projectionOf(widget.tripId) case final known?) {
      _AcceptRideTrip(this)._applyLive(TripLiveDetails.fromProjection(known));
    }
  }

  /// A refused step can bring the trip back, and the store keeps it: the
  /// screen shows what it says now (the waiting stopped, an alert, a new
  /// price), because the stream event with the same content that comes later
  /// equals the stored trip and is dropped as an echo. Only while that trip
  /// is at the step on the screen: an ended trip, one back in the queue or
  /// one at another step keeps its own path. Never moves the trip a step.
  void _applyRefused(LiveTripCommands trips, LiveTripOutcome outcome) {
    final error = outcome.error;
    if (!mounted || _rideLifecycle.terminal) return;
    if (error is! ApiError || error.projection == null) return;
    final status = trips.projectionOf(widget.tripId)?['status'];
    if (LiveActiveTrip.stageOf(status) != _stage) return;
    _applyKnown(trips);
  }

  /// The server's final money for this trip once it is completed (the
  /// answer to `complete`, or the completed event), else null: the demo,
  /// a projection without the money, or a trip not completed.
  LiveTripMoney? _settledMoney() {
    final projection = _liveTrips?.projectionOf(widget.tripId);
    if (projection == null || projection['status'] != 'completed') {
      return null;
    }
    return LiveTripMoney.tryParse(projection);
  }

  /// Owner N11 (live test 2026-10-26): a rider app that could not name its
  /// pickup sends the coordinates as the address ("59.195885, 17.597423").
  /// The trip then asks the server for the address at that point
  /// (`POST /locations/reverse-geocode`); the waybill, the trip and its
  /// save show it. A named address is never looked up; the demo has none.
  Future<void> _resolvePickupAddress() async {
    final places = LiveDriverServices.instance?.places;
    if (places == null || !LiveAddressLookup.unnamed(widget.pickupAddress)) {
      return;
    }
    final found = await places.reverseGeocode(
      _pickupPosition.latitude,
      _pickupPosition.longitude,
    );
    if (!mounted || found == null) {
      return;
    }
    _rebuild(() => _resolvedPickup = found);
    final current = _waybills.current;
    if (current != null && current.tripId == widget.tripId) {
      _waybills.beginCurrent(current.copyWith(pickup: found));
    }
    await _rideLifecycle.persistNow();
  }

  void _showServerRefusal(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _AcceptRideState._ink,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  /// G7 live fix 3 (round 2 item 2): a still car's position stream goes
  /// quiet (a browser with a fixed position gives one fix, then nothing,
  /// and its one-shot read never answers once that fix is 30 s old). The
  /// last real fix, accurate and at most 2 min old, within the trip's
  /// arrive distance of the target counts for the arrival tap at once.
  bool get _nearByHeldFix {
    final target = _arrivalTarget, fix = _lastLocation;
    if (target == null || fix == null) return false;
    final at = fix.measuredAt, accuracy = fix.accuracyMeters;
    if (at == null || accuracy == null || !accuracy.isFinite) return false;
    if (accuracy < 0 || accuracy > 50) return false;
    final age = DateTime.now().difference(at);
    if (age < -gpsClockSkewTolerance || age > const Duration(minutes: 2)) {
      return false;
    }
    return fix.point.distanceMetersTo(GeoPointMaps.fromLatLng(target)) <=
        _AcceptRidePickup(this)._arriveMeters;
  }

  /// LOC-3: in a garage or under a roof every fix is wide. Such a fix never
  /// moves the car on the map, but the Arrived tap may go to the server with
  /// it: the server is the judge, by its age. Without a clock it stays here.
  void _keepForArrival(DriverLocation fix) {
    if (RunClock.now() == null) return;
    final at = fix.measuredAt, had = _arrivalFix?.measuredAt;
    if (at == null || had != null && at.isBefore(had)) return;
    _arrivalFix = fix;
  }

  /// The newest fix is too wide for the map (over 50 m) and as young as a
  /// good one must be. A newer good fix is judged as before, alone.
  bool get _wideFixNow {
    final fix = _arrivalFix, at = fix?.measuredAt;
    final accuracy = fix?.accuracyMeters;
    if (!LiveDriverServices.active || fix == null || at == null) return false;
    if (accuracy == null || !accuracy.isFinite || accuracy <= 50) return false;
    // The server judges a rough place by its age: without one it does not go.
    if (fix.zeroAtRunMs == null) return false;
    final age = DateTime.now().difference(at);
    return fix.point.isValid &&
        age >= -gpsClockSkewTolerance &&
        age <= const Duration(seconds: 30);
  }

  /// The circle of a wide fix counts for at most this much (boss,
  /// 2026-12-24): a fix 1,000 m wide would reach everything.
  static const double _wideFixCountsMeters = 300;

  bool get _wideFixReachesTarget {
    final target = _arrivalTarget;
    if (target == null || !_wideFixNow) return false;
    final fix = _arrivalFix!;
    final reach = math.min(fix.accuracyMeters!, _wideFixCountsMeters);
    return fix.point.distanceMetersTo(GeoPointMaps.fromLatLng(target)) -
            reach <=
        _AcceptRidePickup(this)._arriveMeters;
  }
}
