part of 'accept_ride.dart';

// Trip, realtime, and navigation orchestration for AcceptRide.
// The state object still owns timers, subscriptions, and the stage.
// This extension is the only place that advances that lifecycle.

extension _AcceptRideTrip on _AcceptRideState {
  // Rule 25 split (fix job 5): these live in accept_ride_trip_cover.dart;
  // accept_ride.dart still calls them through this extension.
  void _pauseLiveUpdates() =>
      _AcceptRideTripCover(this)._pauseLiveUpdatesMoved();
  void _resumeLiveUpdates() =>
      _AcceptRideTripCover(this)._resumeLiveUpdatesMoved();
  void _coverTrip() => _AcceptRideTripCover(this)._coverTripMoved();
  void _uncoverTrip() => _AcceptRideTripCover(this)._uncoverTripMoved();
  void _menuChanged(bool open) =>
      _AcceptRideTripCover(this)._menuChangedMoved(open);
  void _hideTrip() => _AcceptRideTripCover(this)._hideTripMoved();
  void _showTrip() => _AcceptRideTripCover(this)._showTripMoved();
  Future<void> _loadVehicleIdentity() =>
      _AcceptRideTripCover(this)._loadVehicleIdentityMoved();

  /// Closes whatever this trip opened on top of it (chat, preferences, a
  /// sheet, the side menu) so a trip exit pops or replaces the trip
  /// screen itself.
  NavigatorState _navigatorAtTripRoute() {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    if (route != null && route.isActive && !route.isCurrent) {
      navigator.popUntil((r) => r == route);
    }
    // The open drawer is local history on this route: a pop would only
    // close it and leave the driver on the trip screen.
    while (route != null && route.isCurrent && route.willHandlePopInternally) {
      navigator.pop();
    }
    return navigator;
  }

  PersistedActiveRide _buildSnapshot(ActiveRideStage stage) {
    _syncWaitClock();
    final offer = _nextTripRadarOffer;
    final securedOffer = _onTripRadarState == _OnTripRadarState.secured
        ? offer
        : null;
    // driver-r5-39: the Start-trip save is the trip as it starts, with
    // the pickup's paid wait in: a kill before the next save keeps it.
    final starting =
        stage == ActiveRideStage.onTrip &&
        _stage == ActiveRideStage.waitingForRider;
    return PersistedActiveRide(
      tripId: widget.tripId,
      stage: stage,
      destinationModeActive: _destinationActive,
      destinationAddress: _destinationAddress,
      destinationPoint: _destinationPosition == null
          ? null
          : GeoPointMaps.fromLatLng(_destinationPosition!),
      scheduledPickupAt: widget.scheduledPickupAt,
      scheduledRideId: widget.scheduledRideId,
      bookedTime: widget.bookedTime,
      pickupKm: widget.pickupKm,
      bags: widget.bags,
      rideCheckFired: _rideCheckDetector.firedNames,
      nextOffersStopped:
          _sheet.radarOff || _onTripRadarState == _OnTripRadarState.stopped,
      nextTripId: securedOffer?.id,
      riderName: _riderName,
      guestName: _guestName,
      riderRating: _riderRating,
      riderTrips: widget.riderTrips,
      fare: _fare,
      paidByCash: _AcceptRidePayment(this)._paidByCashNow,
      paymentMethod: _AcceptRidePayment(this)._paymentMethodNow,
      cashToCollect: _AcceptRidePayment(this)._paidByCashNow
          ? _AcceptRideStateGetters(
                  this,
                )._serverMoney?.cashToCollect?.formatted ??
                widget.cashToCollect
          : null,
      riderFare: _changedRoute?.riderFare ?? widget.riderFare,
      driverBonus: widget.driverBonus,
      pickupPay: widget.pickupPay,
      category: widget.category,
      matchedVia: widget.matchedVia,
      pickupAddress: _pickupAddress,
      pickupArea: widget.pickupArea,
      dropoffAddress: _dropoffAddress,
      stopAddresses: _stopAddresses,
      stopPoints: _stopPositions.map(GeoPointMaps.fromLatLng).toList(),
      pickupLat: _pickupPosition.latitude,
      pickupLng: _pickupPosition.longitude,
      dropoffLat: _dropoffPosition.latitude,
      dropoffLng: _dropoffPosition.longitude,
      waitSeconds: _waitSeconds,
      paidWaitSeconds: _paidWaitSeconds + (starting ? _paidWaitNow : 0),
      acceptedAt: _acceptedAt,
      stopIndex: _stopCursor,
      paidStopWait: _paidStopWait,
      startedAt: _onTripStartedAt,
      next: securedOffer == null
          ? null
          : PersistedQueuedTrip(
              tripId: securedOffer.id,
              riderName: securedOffer.riderName,
              // The driver's pay, as the live ride's fare is.
              fare: securedOffer.driverPay,
              pickupPay: securedOffer.securedPickupPay,
              driverTotal: securedOffer.serverDriverTotal,
              driverBonus: securedOffer.serverDriverBonus,
              category: securedOffer.category,
              pickup: securedOffer.pickup,
              dropoff: securedOffer.dropoff,
              pickupLat: securedOffer.pickupPosition.latitude,
              pickupLng: securedOffer.pickupPosition.longitude,
              dropoffLat: securedOffer.dropoffPosition.latitude,
              dropoffLng: securedOffer.dropoffPosition.longitude,
              rating: securedOffer.rating,
              pickupMinutes: securedOffer.pickupMinutes,
              tripMinutes: securedOffer.tripMinutes,
            ),
    );
  }

  /// Q42: paid seconds of the wait running now. Contract v0.18.8: a stop
  /// wait is paid after the trip's `terms.stopFreeWaitMin` (0 = from its
  /// first second).
  int get _paidWaitNow => !_countingWait
      ? 0
      : _paidStopWait
      ? math.max(0, _waitSeconds - _stopFreeSeconds)
      : math.max(0, _waitSeconds - _includedWaitSeconds);
  int get _paidWaitTotal => _paidWaitSeconds + _paidWaitNow;

  /// Q43: the fare with the driver's waiting fee in it, for the earnings.
  /// Live (price audit 2026-11-14 gap 11, never worked out on the phone):
  /// the server's `driverTotal`; the booked pay while no paid wait ran;
  /// else "—". The demo adds its own waiting fee.
  String get _fareWithWaiting {
    if (_liveTrips != null) {
      return _AcceptRideStateGetters(this)._serverDriverTotal?.formatted ??
          (_paidWaitTotal == 0 ? _fare : '—');
    }
    return WaitingTerms.addFee(
      _fare,
      _waitTerms.driverWaitingFee(_paidWaitTotal),
    );
  }

  /// The cash of a cash trip saved before the trip's fare became the
  /// driver's own pay (owner decision 2026-10-26): the fare without
  /// Movera's bonus, which the rider never pays (driver-u61). Trips
  /// accepted since carry the rider's cash in `cashToCollect`
  /// (`RideOffer.riderCash`).
  String get _riderFare {
    final bonus = widget.driverBonus;
    if (bonus == null || bonus.minorUnits <= 0) {
      return _fare;
    }
    final fare = Money.parseLabel(_fare, currency: bonus.currency);
    if (fare == null || fare.minorUnits < bonus.minorUnits) {
      return _fare;
    }
    return (fare - bonus).formatted;
  }

  /// This trip's waybill: the current one only when it is this trip's.
  /// Live G8 fix 2 (re-check 2026-11-02): an earlier trip's waybill was
  /// still the current one (beginCurrent keeps an active record of another
  /// trip), so this trip's finished screen showed that trip's old fee
  /// ("Tidigare obetald avgift −35,00 kr", commission "+2,78 kr").
  WaybillRecord _ownWaybill() {
    final current = _waybills.current;
    return current != null && current.tripId == widget.tripId
        ? current
        : _buildCurrentWaybill();
  }

  /// Makes [paid] (this trip's, finished on the server) the current
  /// waybill. An earlier trip's record still held as current is dropped
  /// first: beginCurrent kept it, and completeCurrent then made it the
  /// finished screen's record (live G8 fix 2).
  void _setOwnWaybill(WaybillRecord paid) {
    if (_waybills.current?.tripId != paid.tripId) _waybills.discardCurrent();
    _waybills.beginCurrent(paid);
  }

  /// The current trip's waybill with the waiting fee in its fare.
  WaybillRecord _paidWaybill() {
    // Live: the server's waiting lines come with its money (`_withMoney`);
    // no fee is worked out here.
    final fee = _liveTrips != null
        ? null
        : _waitTerms.driverWaitingFee(_paidWaitTotal);
    return _ownWaybill().copyWith(
      fare: _fareWithWaiting,
      waitingFee: fee == null || fee.isZero ? null : fee.formatted,
      paidByCash: _AcceptRidePayment(this)._paidByCashNow,
    );
  }

  void _restoreDestinationFromSnapshot() {
    final restored = widget.restoredSnapshot;
    if (restored == null || !restored.destinationModeActive) {
      return;
    }
    DestinationModeSession.instance.restored(
      since: restored.savedAt ?? DateTime.now(),
      address: restored.destinationAddress,
      position: restored.destinationPoint,
    );
  }

  void _restoreQueuedNextFromSnapshot() {
    // driver-u68: offers the driver held off stay off.
    // v0.18.65 §86: or the server says so (Driver.nextTripsOff, live).
    // v0.18.181: going offline after this trip shows the radar OFF too.
    if (widget.restoredSnapshot?.nextOffersStopped == true ||
        (LiveDriverServices.active && OfflineAfterTrips.pending.value) ||
        (widget.restoredSnapshot != null &&
            LiveDriverServices.active &&
            NextTripsSwitch.off.value)) {
      _onTripRadarState = _OnTripRadarState.stopped;
      _sheet.radarOff = true;
    }
    final next = widget.restoredSnapshot?.next;
    if (next == null) {
      return;
    }
    _onTripRadarState = _OnTripRadarState.secured;
    _nextTripRadarOffer = _NextTripRadarOffer(
      id: next.tripId,
      category: next.category,
      // Saved as the driver's pay: not reduced again.
      fare: next.fare,
      driverEarnings: next.fare,
      rating: next.rating,
      pickupMinutes: next.pickupMinutes,
      tripMinutes: next.tripMinutes,
      riderName: next.riderName,
      pickup: next.pickup,
      dropoff: next.dropoff,
      pickupPosition: LatLng(next.pickupLat, next.pickupLng),
      dropoffPosition: LatLng(next.dropoffLat, next.dropoffLng),
      securedPickupPay: next.pickupPay,
      // BQ-F1c: the server's numbers it was secured with.
      serverDriverTotal: next.driverTotal,
      serverDriverBonus: next.driverBonus,
    );
  }

  void _resumeStageSideEffects() {
    if (_countingWait) {
      _startWaitTimer();
    }
    switch (_stage) {
      case ActiveRideStage.headingToPickup:
        return;
      case ActiveRideStage.waitingForRider:
        unawaited(_focusWaitingPickup());
      case ActiveRideStage.onTrip:
        // A restored trip keeps its start (driver-u44).
        _rideCheckDetector.startTrip(_onTripStartedAt ?? _rideCheckNow);
        _demoDrive?.startTrip();
        if (_onTripRadarState != _OnTripRadarState.secured) {
          _startOnTripRadar();
        }
        unawaited(_refreshOnTripRoute(fitCamera: true));
    }
  }

  DateTime _offerNow() => widget.waitNow?.call() ?? DateTime.now();
  WaybillRecord _buildCurrentWaybill() {
    return WaybillRecord(
      tripId: widget.tripId,
      statusLabel: WaybillRecord.currentTrip,
      issuedAt: DateTime.now(),
      fare: _fare,
      driverBonus: WaybillRecord.bonusLabel(widget.driverBonus),
      pickupPay: WaybillRecord.bonusLabel(widget.pickupPay),
      service: widget.category,
      riderName: _riderName,
      guestName: _guestName,
      pickup: _pickupAddress,
      dropoff: waybillRouteLabel(_dropoffAddress, _stopAddresses),
      source: widget.matchedVia,
      driverName: _driverName,
      // The server's fare (what the rider pays) as soon as it is known.
      riderFare:
          _AcceptRideStateGetters(this)._serverMoney?.riderFare.formatted ??
          widget.riderFare,
      vehicle: _vehicleLabel,
      licensePlate: _vehiclePlate,
      passengerCapacity: _vehicleSeats,
      paidByCash: _AcceptRidePayment(this)._paidByCashNow,
      paymentMethod: _AcceptRidePayment(this)._paymentMethodNow,
    );
  }

  /// the server's final money when the live trip's completed projection
  /// carries it (owner N9: a finish away from the drop-off is priced by
  /// what was driven, never below the minimum, never above the booked
  /// fare, and the driver's earnings follow it), else the booked pay
  /// with the waiting fee.
  ({WaybillRecord paid, String? cash}) _settledPaid() {
    var paid = _paidWaybill();
    // Without the server's final numbers: what he confirmed on the collect
    // page, which the server took with the finish.
    var cash = _AcceptRidePayment(this)._paidByCashNow
        ? _confirmedCash?.formatted ?? _cashToCollect
        : null;
    final money = _AcceptRideLive(this)._settledMoney();
    if (money != null) {
      paid = _withMoney(paid, money);
      if (_AcceptRidePayment(this)._paidByCashNow) {
        cash = money.cash.formatted;
      }
    }
    return (paid: paid, cash: cash);
  }

  /// The server's money on the waybill (v0.18.10: one driver number with
  /// its lines, the tip, an old fee, an early end).
  WaybillRecord _withMoney(WaybillRecord paid, LiveTripMoney money) => paid
      // BQ-F1b: the bonus and pickup pay lines are the projection's own.
      .withServerLines(
        driverBonus: money.driverBonus,
        pickupPay: money.pickupPay,
      )
      .copyWith(
        fare: money.driverPay?.formatted ?? '—',
        riderFare: money.riderFare.formatted,
        waitingFee: money.waitingFee?.formatted,
        clearWaitingFee: money.waitingFee == null,
        earningsBreakdown: money.earningsBreakdown,
        // The server's money replaces what the waybill held: no tip, old
        // fee or early end the server does not send (live G8 fix 2).
        tip: money.tip,
        clearTip: money.tip == null,
        debtCollected: money.debtCollected,
        clearDebtCollected: money.debtCollected == null,
        endedEarlyBy: money.finish?.endedEarly == true
            ? money.finish?.endedBy ?? 'driver'
            : null,
        clearEndedEarlyBy: money.finish?.endedEarly != true,
        // G32: the server's commission for the waybill.
        commission: money.commission?.formatted,
        clearCommission: money.commission == null,
        // v0.18.87 commissionRow: the rows show what Movera keeps now.
        moveraKeepsNow: money.moveraKeepsNow?.formatted,
        clearMoveraKeepsNow: money.moveraKeepsNow == null,
        // v0.18.226 P1c: the real commission; null from an older server
        // (the rows then show moveraKeepsNow as before).
        moveraCommission: money.moveraCommission?.formatted,
        clearMoveraCommission: money.moveraCommission == null,
      );

  WaybillRecord _buildNextWaybill(_NextTripRadarOffer offer) {
    return WaybillRecord(
      tripId: offer.id,
      statusLabel: WaybillRecord.nextTripSecured,
      issuedAt: DateTime.now(),
      // The total the card showed, pickup pay in it (driver-12).
      fare: offer.terms.fare,
      driverBonus: WaybillRecord.bonusLabel(offer.terms.driverBonus),
      pickupPay: WaybillRecord.bonusLabel(offer.terms.pickupPay),
      service: offer.category,
      riderName: offer.riderName,
      pickup: offer.pickup,
      dropoff: offer.dropoff,
      source: WaybillRecord.exclusiveOfferSource,
      driverName: _driverName,
      riderFare: offer.riderFare,
      vehicle: _vehicleLabel,
      licensePlate: _vehiclePlate,
      passengerCapacity: _vehicleSeats,
    );
  }

  LatLng? _stopPoint(int index) {
    if (index < 0 || index >= _stopPositions.length) {
      return null;
    }
    return _stopPositions[index];
  }

  void _syncNavigationStage() {
    _navigation.setStage(_rideLifecycle.stage);
    unawaited(_followVehicle());
  }

  void _onRealtimeEvent(DriverRealtimeEvent event) {
    if (!mounted || event.tripId != widget.tripId) {
      return;
    }
    if (event.status?.isTerminal == true) {
      _meterNotice.close();
      unawaited(MeterPriceStore.clear(widget.tripId));
    }

    final disposition = _realtimeGate.evaluate(event);
    if (disposition == DriverRealtimeDisposition.duplicate ||
        disposition == DriverRealtimeDisposition.invalid ||
        disposition == DriverRealtimeDisposition.blockedAfterTerminal) {
      return;
    }

    if (disposition == DriverRealtimeDisposition.acceptedWithGap) {
      unawaited(_resyncTrip());
    }
    // The server's accept time wins over this phone's (Q12).
    if (event.acceptedAt case final at?) {
      _acceptedAt = at;
    }
    // Contract v0.18.7: the projection's rider, terms, ETA, waiting and
    // pickup; the ETA tick rides on a location event (Q4, every 30 s).
    // route-eta-2026-12-01: a new server leg version re-asks the route now.
    _navigation.onLegVersion(
      event.eta?.legVersion ?? event.live?.eta?.legVersion,
    );
    if (event.live case final live?) {
      _applyLive(live.withEta(event.eta));
    } else if (event.eta case final eta?) {
      _applyLive(TripLiveDetails(eta: eta));
    }
    if (event.status case final status? when !status.isTerminal) {
      _sawOpenTrip = true;
    }
    if (event.status != null ||
        event.kind == DriverRealtimeKind.riderCancelled) {
      _pendingProjection = event;
      unawaited(_drainProjection());
      // driver-r4-1: any kind may carry the projection; the rider's own
      // signal is still shown.
      if (event.kind != DriverRealtimeKind.riderOnTheWay ||
          event.status?.isTerminal != false) {
        return;
      }
    }

    switch (event.kind) {
      case DriverRealtimeKind.riderOnTheWay:
        _showRiderOnTheWay(event);
      // A rider cancel always goes through the projection drain above.
      case DriverRealtimeKind.riderCancelled:
      case DriverRealtimeKind.tripProjection:
      case DriverRealtimeKind.pickupMoved:
      case DriverRealtimeKind.location:
      case DriverRealtimeKind.driverArrived:
      // Contract v0.3 kinds the driver screen does not show yet. A driver
      // cancel comes back with its projection, handled above.
      case DriverRealtimeKind.driverCancelled:
      case DriverRealtimeKind.paymentUpdated:
      case DriverRealtimeKind.ratingUpdated:
      case DriverRealtimeKind.message:
      // v0.18.38 §62: in-app calls are handled by LiveTripCalls.
      case DriverRealtimeKind.callRinging:
      case DriverRealtimeKind.callAnswered:
      case DriverRealtimeKind.callSignal:
      case DriverRealtimeKind.callEnded:
      case DriverRealtimeKind.callMissed:
        return;
    }
  }

  Future<void> _resyncTrip({bool reopen = false}) async {
    if (reopen) _AcceptRideLostAnswer(this)._askLostAnswer();
    try {
      await _realtime.reconnectAndResync(widget.tripId, reopen: reopen);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr.tripUpdatesCouldNotBeRefreshed),
            action: SnackBarAction(
              label: tr.retry,
              onPressed: () => unawaited(_resyncTrip()),
            ),
          ),
        );
      }
    }
  }

  /// Folds in what a projection (or the ETA tick) says beyond the
  /// status: a moved pickup re-routes the map and the island says so.
  ///
  /// [initial]: what the server already said before the screen was built
  /// (the accept answer, a restore read): taken as the starting point,
  /// nothing is redrawn or re-routed yet.
  void _applyLive(
    TripLiveDetails next, {
    bool rebuild = true,
    bool initial = false,
  }) {
    _live = next.merge(_live);
    // The waiting clocks on this trip follow its terms.
    WaitingTerms.active = _waitTerms;
    final moved = next.pickup;
    final movedTo = moved?.point.toLatLng();
    final pickupChanged =
        movedTo != null &&
        (movedTo.latitude != _pickupPosition.latitude ||
            movedTo.longitude != _pickupPosition.longitude);
    if (pickupChanged) {
      _pickupPosition = movedTo;
      // Job 32: no old road time until the new road answers.
      _routeDurationSeconds = null;
      if (moved?.address case final address?) {
        _resolvedPickup = address;
      }
    }
    final alert = _newWaitingAlert(next.waiting, initial: initial);
    // v0.18.93 (contract.json#autoArrive): the server's stopped / moved clock.
    _AcceptRidePickup(this)._followServerWaitClock();
    // G7 (contract v0.18.9): the server's ride check and route change.
    _AcceptRideRouteChange(this)._onTripExtras(next, initial: initial);
    // Owner 2026-11-21 14:40: every new server price after the accept
    // (before pickup and on the trip) shows "New price: X" for 5 s.
    _afterMeter(_meterWatch.observe(next.fare));
    if (initial) return;
    // cardPayments.switchMethod: the method may change during the ride.
    final paymentChanged = _AcceptRidePayment(this)._followPaymentSwitch();
    if (mounted &&
        (rebuild || pickupChanged || alert != null || paymentChanged)) {
      _rebuild(() {
        if (pickupChanged) {
          _islandNotice = tr.pickupMovedIsland;
          _islandNoticeNews = TripNews.pickupMoved;
          _islandNoticeKey++;
        }
        if (alert != null) {
          _waitingAlert = alert;
          _waitingAlertNews = alert == tr.g6AlertNoShow
              ? TripNews.noShow
              : TripNews.paidWaiting;
          _waitingAlertKey++;
        }
      });
    }
    if (pickupChanged) _afterPickupMoved();
    // SOUND-VOICE 5.6: "Waiting time has started" with the paid waiting
    // alert.
    if (alert != null && alert != tr.g6AlertNoShow) {
      TripAnnouncer.event(TripEvent.waitingStarted, once: widget.tripId);
    }
  }

  /// Owner 2026-11-21 14:40: the price last shown for this trip before a
  /// restart; a different server price shows the notice.
  void _seedMeter() => unawaited(
    MeterPriceStore.read(widget.tripId).then((stored) {
      if (!mounted) return;
      if (_rideLifecycle.terminal) {
        unawaited(MeterPriceStore.clear(widget.tripId));
        return;
      }
      _afterMeter(_meterWatch.seed(stored));
    }),
  );

  /// A new server price: "New price: X" for 5 s, and the waybill gets the
  /// server's new money. The price is stored (only when it changed) so a
  /// restart does not show it again.
  void _afterMeter(Money? changed) {
    if (_rideLifecycle.terminal) return;
    final known = changed ?? _meterWatch.meter;
    if (known != null && _meterWatch.needsStore(known)) {
      unawaited(MeterPriceStore.write(widget.tripId, known));
    }
    if (changed == null || !mounted) {
      // The first price the server sends: the waybill's fare.
      final fare = _AcceptRideStateGetters(this)._serverMoney?.riderFare;
      final current = _waybills.current;
      if (fare != null &&
          current != null &&
          current.tripId == widget.tripId &&
          current.riderFare != fare.formatted) {
        _waybills.beginCurrent(current.copyWith(riderFare: fare.formatted));
      }
      return;
    }
    _meterNotice.show(context, changed.formatted);
    _priceOnWaybill(changed);
  }

  /// Owner 2026-11-21 (2): the waybill always shows the new price and its
  /// details, the server's own lines (never worked out here).
  void _priceOnWaybill(Money fare) {
    final current = _waybills.current;
    if (current == null || current.tripId != widget.tripId) return;
    final projection = _liveTrips?.projectionOf(widget.tripId);
    final money = projection == null
        ? null
        : LiveTripMoney.tryParse(projection);
    _waybills.beginCurrent(
      money != null && money.riderFare == fare && money.driverPay != null
          ? _withMoney(current, money)
          : current.copyWith(riderFare: fare.formatted),
    );
  }

  /// `pickupWaiting.follow`: while the event stream is down, read the
  /// trip every 10 s so the ETA, the waiting and a moved pickup still
  /// reach the screen; the stream itself replays what it missed.
  Future<void> _followTick() => _AcceptRideLive(this)._followTickMoved();

  /// This page's timers, waybill and session let go of a trip that is no
  /// longer driven here (released, or a booked ride that starts later).
  void _letTripGo() {
    _waitTimer?.cancel();
    _nextTripRadarDemoTimer?.cancel();
    _nextTripRadarMatchTimer?.cancel();
    _nextTripOfferExpiry?.cancel();
    _pauseLiveUpdates();
    _waybills.discardCurrent();
    _waybills.clearNext();
    widget.sessionController?.stayOnlineAfterTrip(widget.tripId);
  }

  /// X5: the trip went back to dispatch without this driver. Navigation
  /// and offers stop, the island says so on Home, and the driver is back
  /// to the availability they had.
  ///
  /// [notice] replaces "Trip removed by Movera" on the island (a late
  /// ETA says why the ride went to another driver).
  Future<void> _leaveAfterRelease(
    TripStatus status, {
    IslandMessage? notice,
  }) async {
    _letTripGo();
    final navigator = _navigatorAtTripRoute();
    if (navigator.canPop()) {
      IslandMessages.show(notice ?? HomeIslandNotices.tripRemoved);
      navigator.pop();
      return;
    }
    if (notice != null) {
      IslandMessages.show(notice);
    }
    await showTripOutcomeSheet(context, status: status, hasNext: false);
  }

  /// driver-u72: once per failed write; Retry repeats the failed slide
  /// (Arrive, Start trip), or the background save.
  void _onPersistenceChanged() {
    final ride = _rideLifecycle;
    if (!mounted ||
        ride.persistenceError == null ||
        ride.failures == _shownSaveFailures) {
      return;
    }
    _shownSaveFailures = ride.failures;
    final failed = ride.failedStage;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr.tripProgressCouldNotBeSaved),
        action: SnackBarAction(
          label: tr.retry,
          onPressed: () {
            if (!mounted) {
              return;
            }
            switch (failed) {
              case ActiveRideStage.waitingForRider:
                unawaited(_confirmPickupArrival());
              case ActiveRideStage.onTrip:
                unawaited(_advanceRide());
              default:
                unawaited(ride.persistNow());
            }
          },
        ),
      ),
    );
  }

  /// A last fix exists but is too old to judge the distance; the arrival
  /// tap asks for a fresh one (G7 live fix). No fix at all is not aged.
  bool get _arrivalFixAged =>
      _arrivalTarget != null &&
      (_lastLocation ?? _arrivalFix) != null &&
      _lastLocation?.isUsableAt(DateTime.now()) != true &&
      !_AcceptRideLive(this)._wideFixNow;

  Future<void> _onArrivedTap() async {
    // G7 live fix 3: a held fix at the target counts at once; the tap no
    // longer waits for a one-shot read a still browser never answers.
    final near =
        _nearArrivalTarget ||
        _AcceptRideLive(this)._nearByHeldFix ||
        _AcceptRideLive(this)._wideFixReachesTarget;
    if (!near && _arrivalFixAged) {
      // G7 live fix: a parked phone (a browser above all) may send no new
      // fix while it stands still, so the last one ages past its 30 s and
      // the tap was refused although the car is at the stop. Ask for one
      // fresh fix before saying no (only for an aged fix: no fix at all
      // says "location unavailable" at once). A missing road route never blocks.
      await _freshFixForArrival();
      if (!mounted) return;
    }
    if (!near &&
        !_nearArrivalTarget &&
        !_AcceptRideLive(this)._wideFixReachesTarget) {
      _blockedArrival();
      return;
    }
    if (_stage == ActiveRideStage.headingToPickup) {
      await _confirmPickupArrival();
      return;
    }
    if (_stage == ActiveRideStage.onTrip &&
        !_paidStopWait &&
        _stopCursor < _stopAddresses.length) {
      // Contract v0.7.1 §3.8: the server charges the stop wait from this
      // tap, so a live build tells it first.
      final stop = _stopCursor;
      if (LiveDriverServices.active &&
          (!await _whileStepBusy(
                () => _AcceptRideLive(this)._serverStep(
                  (trips) => trips.arriveAtStop(widget.tripId, stop),
                ),
              ) ||
              !mounted ||
              _stage != ActiveRideStage.onTrip ||
              _paidStopWait)) {
        return;
      }
      _paidStopWait = true;
      _waitSeconds = 0;
      _waitAnchorAt = null;
      _startWaitTimer();
      await _rideLifecycle.persistNow();
      if (mounted) {
        _rebuild(() {});
      }
    }
  }

  void _onNavigationChanged() {
    if (!mounted || _stageTransitioning) {
      return;
    }
    final route = _navigation.route;
    final status = _navigation.status;
    final pointsChanged =
        route != null &&
        route.points.length >= 2 &&
        !identical(_roadGeoPoints, route.points);
    final mappedRoute = route;
    final routeCleared = route == null && _roadGeoPoints.isNotEmpty;
    if (!routeCleared && !pointsChanged && status == _locationStatus) {
      return;
    }
    if (pointsChanged && mappedRoute != null) {
      _rideCheckPlan(mappedRoute);
    }
    _rebuild(() {
      if (pointsChanged && mappedRoute != null) {
        _roadGeoPoints = mappedRoute.points;

        _routeDurationSeconds = mappedRoute.durationSeconds;
      }
      if (routeCleared) {
        _roadGeoPoints = [];
        _routeDurationSeconds = null;
      }
      _locationStatus = status;
    });
  }

  Future<void> _prepareDriverVehicleMarker() async {
    final icon = await MoveraVehicleMarker.createIcon();
    final pins = {
      for (final kind in RouteMarkKind.values)
        kind: await RouteMarkPins.pin(kind),
    };
    if (!mounted) {
      return;
    }
    _rebuild(() {
      _driverVehicleIcon = icon;
      _pinIcons = pins;
    });
  }

  Future<void> _startLiveLocation() async {
    final epoch = ++_locationEpoch;
    if (_liveUpdatesPaused) {
      return;
    }
    try {
      final position = await _locationService.getCurrentPosition();
      if (!mounted) {
        return;
      }

      if (_liveUpdatesPaused || epoch != _locationEpoch) {
        return;
      }
      _preciseLocationOff = false;
      // Subscribe before routing: fresh GPS must remain usable even when
      // the first road-route request is slow or never resolves.
      _watchLiveLocation(epoch);
      await _applyDriverPosition(position, forceRoute: true);
    } catch (error) {
      if (!mounted || _liveUpdatesPaused || epoch != _locationEpoch) {
        return;
      }
      _locationFailed(error);
      // driver-r5-15: a missed first fix (8 s limit, a permission prompt)
      // must not leave the trip without GPS until the next app resume.
      if (_positionSubscription == null) {
        _watchLiveLocation(epoch);
      }
      unawaited(_refreshRoadRoute(force: true));
    }
  }

  void _watchLiveLocation(int epoch) {
    _positionSubscription?.cancel();
    _positionSubscription = _locationService
        .watchPosition(distanceFilterMeters: 0)
        .listen(
          (position) {
            if (!mounted || _liveUpdatesPaused || epoch != _locationEpoch) {
              return;
            }
            _applyDriverPosition(position);
          },
          onError: (Object error) {
            if (!mounted || _liveUpdatesPaused || epoch != _locationEpoch) {
              return;
            }
            _locationFailed(error);
          },
        );
  }

  /// The map's route lines for the route, the car's progress and zoom.
  void _syncRouteLines() => _routeLines.sync(
    _roadGeoPoints,
    _camera.alongMetersOn(_roadGeoPoints),
    _routeZoomStep,
    approximate: _navigation.route?.approximate ?? false,
  );

  void _onCameraMove(CameraPosition position) {
    _cameraPort?.onMove(position);
    final step = DriverRouteStyle.stepZoom(position.zoom);
    // The zoom step only changes the line widths: the map alone redraws.
    if (step != _routeZoomStep) {
      _routeZoomStep = step;
      _syncRouteLines();
    }
    // A native +/- control zoom has no Flutter pinch/wheel pointer signal.
    // Observe SDK zoom *deltas*, but only after physical input has already
    // transferred the camera to manual Browse. Pan-only moves stay quiet.
    final browsing = _camera.mode == DriverCameraMode.browsing;
    final zoomChanged = _manualZoomDetector.observe(
      position.zoom,
      browsing: browsing,
    );
    if (!browsing) {
      return;
    }
    _camera.mapActivity();
    final zoom = _lastMapZoom;
    if (zoomChanged ||
        _mapPointers >= 2 ||
        (zoom != null &&
            DateTime.now().difference(zoom) <
                const Duration(milliseconds: 700))) {
      _enterBrowse();
    }
  }

  /// [locate]: the driver tapped recenter, so the camera flies to the
  /// locate view; the quiet return after browsing keeps the speed zoom.
  void _exitBrowse({bool locate = false}) {
    // The recenter tap itself reaches the map, and the camera then flies
    // back: neither is the driver browsing.
    _mapZoomSettle.cancel();
    _lastMapZoom = null;
    _navigation.resumeFollow();
    if (locate) {
      _camera.locate();
    } else {
      _camera.recenter();
    }
    unawaited(_followVehicle());
    _browsePulse
      ..stop()
      ..value = 0;
    if (!_browsing) {
      _rebuild(() {});
      return;
    }
    _rebuild(() => _browsing = false);
    if (_browseReturnPos > 0.001) {
      unawaited(_snapSheet.springTo(_browseReturnPos));
    }
  }

  /// The trip camera returns to the car on its own after the driver
  /// leaves the map alone, and keeps the car above the resting sheet.
  void _setUpTripCamera() {
    _camera.onAutoResume = () {
      if (!mounted || _incomingOfferOpen) {
        return false;
      }
      _exitBrowse();
      return true;
    };
    _cameraSheet.addListener(() {
      if (mounted) {
        _rebuild(() {});
      }
    });
  }

  /// The map's padding over a sheet this tall.
  EdgeInsets _mapPadding(double sheetHeight) =>
      MapOverlayInsets.forActiveRide(
        safeTop: RideEdgeFrame.topOf(context),
        collapsedSheet: sheetHeight,
        // driver-77: browsing keeps the anchor; a flip moves the map.
      ).drivingInsets(
        MediaQuery.sizeOf(context).height,
        following:
            _camera.isGuidance && _camera.mode != DriverCameraMode.overview,
      );

  /// Job 18 (owner 2026-12-22): the Google logo, and with it the car, goes
  /// with the sheet in every frame, to the places they had at rest before.
  /// Under a very tall sheet the padded map keeps [SheetMapRule.minRoom].
  SheetMapPlace _mapPlace(double collapsed, double expanded) {
    if (!SheetMapRule.logoFollowsSheet) {
      return (padding: _mapPadding(_cameraSheet.resolve(collapsed)), lift: 0);
    }
    final sheet = collapsed + _ridePanelPosition.value * (expanded - collapsed);
    final padding = _mapPadding(sheet);
    final height = MediaQuery.sizeOf(context).height;
    final pixel = MediaQuery.devicePixelRatioOf(context);
    double whole(double v) => (v * pixel).roundToDouble() / pixel;
    // Not padding.bottom: it is a share of the screen when nothing is left.
    final bottom = whole(sheet + 10);
    if (SheetMapRule.onWebPage) {
      // The camera keeps its own padding; this only places Google's logo.
      return (
        padding: padding.copyWith(
          top: RideEdgeFrame.topOf(context),
          bottom: bottom,
        ),
        lift: 0,
      );
    }
    return (
      padding: padding.copyWith(
        top: whole(
          math.min(
            math.max(padding.top, RideEdgeFrame.topOf(context) + 210),
            height - bottom - SheetMapRule.minRoom,
          ),
        ),
        bottom: bottom,
      ),
      lift: 0,
    );
  }

  Future<void> _fitRoute() async {
    // Starting/changing a leg updates route context without stealing a
    // manually browsed viewport. Recenter is the sole manual resume action.
    await _followVehicle();
  }

  /// Q24 / R8-4: shows the cash to collect; "Finish {category}" there
  /// completes it.
  Future<void> _collectCash({CompletePreview? changed}) async {
    if (!_collectsCashNow || _stageTransitioning || _rideLifecycle.terminal) {
      return;
    }
    _confirmedCash = null;
    // Owner 2026-10-29 (live bug A, contract v0.18.1 §26): a live trip
    // shows the server's final price, never the booked cash: a finish more
    // farther than the zone's counts-as-arrived limit (v0.18.58 §80) is an
    // early end; the server decides, never a fixed distance here.
    final trips = _AcceptRideLive(this)._liveTrips;
    CompletePreview? preview = changed;
    // v0.18.209 (moveraCredit.fixedAtStart): offline, the amount stored at
    // trip start; never completed with (see _confirmOfflineCollect).
    _StoredCollect? stored;
    if (trips != null && preview == null) {
      _stageTransitioning = true;
      try {
        preview = await _whileStepBusy(
          () => trips.previewComplete(widget.tripId),
        );
      } finally {
        _stageTransitioning = false;
      }
      if (!mounted) {
        return;
      }
      // A server before the preview (404): the old finish, so a cash trip
      // is never stuck.
      if (preview == null && !trips.previewUnsupported(widget.tripId)) {
        stored = _AcceptRideCredit(this)._offlineStoredCollect(trips);
        if (stored == null) {
          _AcceptRideLive(this)._showServerRefusal(liveTripErrorMessage(null));
          return;
        }
      }
    }
    // Owner 2026-11-21 14:40 (3): the collect sheet shows only the one
    // total (cashDue); the server's split goes on the waybill.
    final current = _waybills.current;
    if (preview != null && current?.tripId == widget.tripId) {
      _waybills.beginCurrent(switch ((
        preview.cashDueRide,
        preview.cashDueOutstandingFee,
      )) {
        (final ride?, final fee?) => current!.copyWith(
          cashRide: ride,
          cashEarlierFee: fee,
        ),
        _ => current!.copyWith(clearCashSplit: true),
      });
    }
    // D: the open sheet follows a switch to card ("collect nothing").
    _paySheets.paidByCard.value = _AcceptRideStateGetters(this)._paidByCard;
    final complete = await showCashCollectSheet(
      context,
      // v0.18.223 (cardPayments.driverApp): card / Apple Pay trip = collect nothing.
      paidByCard: isCardPaymentMethod(
        _AcceptRidePayment(this)._paymentMethodNow,
      ),
      paidByCardNow: _paySheets.paidByCard,
      // The driver's own money (owner decision 2026-10-26): no fee is
      // taken off it again.
      // v0.18.10 (owner G8 Q3): "Din andel" = driverTotal, the same
      // number as the finished screen.
      fare: stored?.fare ?? preview?.yourShare?.formatted ?? _fareWithWaiting,
      cash:
          stored?.cash.formatted ??
          preview?.cashDue.formatted ??
          _cashToCollect,
      moveraCredit: stored?.credit ?? preview?.moveraCredit,
      // v0.18.209 (moveraCredit.labels): the summary rows are the
      // server's numbers only: its total, its credit, its wallet part.
      fullFare: stored?.total ?? preview?.total,
      walletApplied:
          stored?.wallet ??
          _AcceptRideStateGetters(this)._serverMoney?.walletApplied,
      tripId: widget.tripId,
      offline: stored != null,
      // v0.18.209 (moveraCredit.taximeter): the preview's final split,
      // offline the latest final split the phone kept.
      taximeter: stored != null
          ? _AcceptRideTaximeter(this)._taximeter
          : preview?.taximeter,
      taximeterRekey: TaximeterMemory.rekeyTo(
        widget.tripId,
        stored != null
            ? _AcceptRideTaximeter(this)._taximeter
            : preview?.taximeter,
      ),
      // v0.18.89 §90: the balance with Movera is the server's only.
      owedToMovera: _AcceptRideStateGetters(this)._serverOwedToMovera,
      riderName: _passengerName,
      category: widget.category,
      recalculated: preview?.earlyEnd ?? false,
      earlyEndNote: _earlyEndNote(preview),
      breakdown: preview?.earningsBreakdown ?? const [],
    );
    if (!complete || !mounted) return;
    // D: the ride turned to card while the sheet was open and the driver
    // finished on "Paid by card – collect nothing": no cash collected.
    if (_paySheets.paidByCard.value &&
        _AcceptRideStateGetters(this)._paidByCard) {
      _paySheets.cardConfirmed = true;
      try {
        await _advanceRide();
      } finally {
        _paySheets.cardConfirmed = false;
      }
      return;
    }
    if (!_collectsCashNow) return;
    // B: `complete` sends as collected only the cash the driver confirmed
    // on this sheet (the server's preview, or the amount fixed at start).
    _confirmedCash = stored?.cash ?? preview?.cashDue;
    _paySheets.told = _confirmedCash;
    if (stored != null &&
        (trips == null ||
            !await _AcceptRideCredit(
              this,
            )._confirmOfflineCollect(trips, stored))) {
      return;
    }
    _paySheets.cashConfirmed = true;
    try {
      // F: the far / "Finish so soon?" sheet was answered before this
      // collect step: never asked again.
      if (_paySheets.finishAsked) {
        await _completeCurrentTrip();
      } else {
        await _advanceRide();
      }
    } finally {
      _paySheets.cashConfirmed = false;
    }
  }

  /// v0.18.223 (`cardPayments.driverApp`): the collect sheet of a card
  /// trip, "Paid by card – collect nothing" with the driver's share and no
  /// cash case. True when the driver finishes and the trip is still on.
  Future<bool> _confirmCardFinish() async {
    _stageTransitioning = false;
    // E: one card finish sheet at a time (a second tap, a trip update).
    if (_paySheets.cardOpen) return false;
    _paySheets.cardOpen = true;
    final money = _AcceptRideStateGetters(this)._serverMoney;
    final bool done;
    try {
      done = await showCashCollectSheet(
        context,
        paidByCard: true,
        fare: money?.driverPay?.formatted ?? _fareWithWaiting,
        cash: money?.cashToCollect?.formatted ?? DigitalIslandParts.noAmount,
        riderName: _passengerName,
        category: widget.category,
        tripId: widget.tripId,
      );
    } finally {
      _paySheets.cardOpen = false;
    }
    // Switched to pay in car while it was open: the cash step instead.
    if (done && mounted && !_AcceptRideStateGetters(this)._paidByCard) {
      unawaited(_AcceptRidePayment(this)._showNewCollectStep());
      return false;
    }
    return done &&
        mounted &&
        _stage == ActiveRideStage.onTrip &&
        !_rideLifecycle.terminal &&
        !_completionInFlight &&
        !_cancellationInFlight &&
        !_handlingRiderCancellation;
  }

  /// v0.18.58 §80: "You are {m} from the destination – the trip ends
  /// early" (from the preview's distanceToDropoffMeters) above the G8 Q2
  /// price note; null when the trip is not ending early.
  String? _earlyEndNote(CompletePreview? preview) {
    if (preview == null || !preview.earlyEnd) return null;
    final far = preview.farFromDropoffMeters;
    final price = switch (preview.repriced) {
      true => tr.g8PricedForDriven,
      false => tr.g8BookedPriceStands,
      null => null,
    };
    final lines = [
      if (far != null)
        tr.arrivedFarWarning(formatEarlyEndDistance(far, tr.localeName)),
      ?price,
    ];
    return lines.isEmpty ? null : lines.join('\n');
  }

  Future<void> _advanceRide() async {
    if (_stageTransitioning || !mounted || _rideLifecycle.terminal) {
      return;
    }

    _stageTransitioning = true;

    switch (_stage) {
      case ActiveRideStage.headingToPickup:
        _stageTransitioning = false;
        return;

      case ActiveRideStage.waitingForRider:
        if (LiveDriverServices.active &&
            (!await _AcceptRideLive(this)._startOnServer() ||
                !mounted ||
                _rideLifecycle.terminal ||
                _stage != ActiveRideStage.waitingForRider)) {
          _stageTransitioning = false;
          return;
        }
        _syncWaitClock();
        final paidWait = _paidWaitNow;
        // In the Start-trip save already (driver-r5-39).
        _onTripStartedAt = DateTime.now();
        if (!await _rideLifecycle.transitionTo(ActiveRideStage.onTrip)) {
          _onTripStartedAt = null;
          _stageTransitioning = false;
          return;
        }
        _paidWaitSeconds += paidWait;
        _waitTimer?.cancel();
        _paidStopWait = false;
        _stopCursor = 0;
        _nextTripRadarDemoTimer?.cancel();
        _nextTripRadarMatchTimer?.cancel();
        _rideCheckDetector.startTrip(_rideCheckNow);
        _demoDrive?.startTrip();
        await _rideLifecycle.persistNow();
        // Turned off on the way to the pickup: it stays off.
        _onTripRadarState = _sheet.radarOff
            ? _OnTripRadarState.stopped
            : _OnTripRadarState.scanning;
        _nextTripRadarOffer = null;
        if (mounted) {
          _rebuild(() {});
        }
        _maybeScheduleOnTripRadarDemoOffer();
        _unlockStageAfterFrame();
        unawaited(_refreshOnTripRoute());
        return;

      case ActiveRideStage.onTrip:
        if (_paidStopWait) {
          // Leaving the stop ends its paid wait on the server (v0.7.1).
          final stop = _stopCursor;
          if (LiveDriverServices.active &&
              (!await _AcceptRideLive(this)._serverStep(
                    (trips) => trips.leaveStop(widget.tripId, stop),
                  ) ||
                  !mounted ||
                  !_paidStopWait)) {
            _stageTransitioning = false;
            return;
          }
          _syncWaitClock();
          _paidWaitSeconds += _paidWaitNow;
          _paidStopWait = false;
          _waitTimer?.cancel();
          _stopCursor += 1;
          await _rideLifecycle.persistNow();
          _stageTransitioning = false;
          if (mounted) {
            _rebuild(() {});
          }
          unawaited(_refreshOnTripRoute());
          return;
        }
        if (_stopCursor < _stopAddresses.length) {
          _stageTransitioning = false;
          return;
        }
        final farDrop = _rideCheckFarDrop();
        if (farDrop != null) {
          // Ask first; the trip finishes once the driver has answered.
          _stageTransitioning = false;
          await _rideCheck.open(
            farDrop,
            instant: MediaQuery.disableAnimationsOf(context),
          );
          // A question of the server behind that card comes first too, for
          // as long as it can be answered.
          await _rideCheck.waitingAnswered;
          if (!mounted ||
              _stage != ActiveRideStage.onTrip ||
              _rideLifecycle.terminal) {
            return;
          }
          _stageTransitioning = true;
        }
        // A far-drop check already asked the driver about the finish.
        if (_tripEndedTooQuickly && farDrop == null) {
          _stageTransitioning = false;
          await _askBeforeShortFinish();
          return;
        }
        await _completeCurrentTrip();
        return;
    }
  }

  Future<void> _completeCurrentTrip() async {
    if (_completionInFlight ||
        _cancellationInFlight ||
        _handlingRiderCancellation ||
        !mounted ||
        _rideLifecycle.terminal) {
      return;
    }
    // Contract v0.18.223 `cardPayments.driverApp`: a card / Apple Pay /
    // Google Pay trip shows the collect sheet with "Paid by card – collect
    // nothing" (no cash to take) before it finishes; "Not yet" keeps it.
    if (_AcceptRideStateGetters(this)._paidByCard &&
        !_paySheets.cardConfirmed &&
        !await _confirmCardFinish()) {
      return;
    }
    // F (`cardPayments.switchMethod`): paid in the car NOW (the newest
    // trip data) and no cash confirmed on the collect sheet, e.g. a wallet
    // ride switched to cash while the "far from the drop-off" or "Finish
    // so soon?" sheet was open: the cash collect step with the server's
    // amount, never a complete without cashCollected.
    if (_AcceptRidePayment(this)._paidByCashNow && !_paySheets.cashConfirmed) {
      _stageTransitioning = false;
      _rebuild(() => _cashFinishTappedAt = _stopAddresses.length);
      _paySheets.finishAsked = true;
      try {
        await _collectCash();
      } finally {
        _paySheets.finishAsked = false;
      }
      return;
    }
    _completionInFlight = true;
    _stageTransitioning = true;
    _flushNextTripMatch();
    final offer = _nextTripRadarOffer;
    final queuedNext =
        _onTripRadarState == _OnTripRadarState.secured && offer != null;
    final next = queuedNext ? _snapshotForOffer(offer) : null;
    if (LiveDriverServices.active &&
        (!await _whileStepBusy(
              () => _AcceptRideLive(this)._serverStep(
                (trips) => trips.complete(
                  widget.tripId,
                  preview: trips.previewOf(widget.tripId),
                  // Never cash on a card / Apple Pay / Google Pay ride;
                  // on a cash ride only what the driver confirmed.
                  cashCollected: _AcceptRidePayment(this)._paidByCashNow
                      ? _confirmedCash
                      : null,
                ),
              ),
            ) ||
            !mounted ||
            _rideLifecycle.terminal)) {
      final trips = _AcceptRideLive(this)._liveTrips;
      _AcceptRideLostAnswer(this)._lost.complete =
          trips?.unansweredStep(widget.tripId) == 'complete';
      _completionInFlight = false;
      _stageTransitioning = false;
      _confirmedCash = null;
      // A: the rider changed how the ride is paid; not sent again: the
      // new collect step.
      if ((trips?.takePaymentChanged(widget.tripId) ?? false) && mounted) {
        unawaited(_AcceptRidePayment(this)._showNewCollectStep());
        return;
      }
      // v0.18.1 §26: 409 price_changed: the sheet again with the new price.
      final changed = trips?.takePriceChanged(widget.tripId);
      if (changed != null && mounted) {
        unawaited(_collectCash(changed: changed));
      }
      return;
    }
    try {
      // Q43: the waiting fee is the driver's, in the trip's earnings;
      // N9: a live trip takes the server's final numbers.
      final (:paid, :cash) = _settledPaid();
      _setOwnWaybill(paid);
      await CompletionJournal(
        active: widget.activeRideRepository ?? MemoryActiveRideRepository(),
      ).finish(
        paid,
        pickupPoint: GeoPointMaps.fromLatLng(_pickupPosition),
        dropoffPoint: GeoPointMaps.fromLatLng(_dropoffPosition),
        next: next,
        paymentMethod: _AcceptRideStateGetters(this)._journalPaymentMethod,
        cashCollected: cash,
      );
      if (!mounted) {
        return;
      }
      if (await _yieldToAuthoritativeTerminal()) return;
      if (!await _rideLifecycle.complete(clearSnapshot: false)) {
        _completionInFlight = false;
        _stageTransitioning = false;
        _restoreOwnEndEcho();
        return;
      }
      _ownEndEcho = null;
    } catch (error, stack) {
      DriverLog.error('Trip completion journal failed', error, stack);
      _completionInFlight = false;
      _stageTransitioning = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr.couldNotFinishSavingThisTrip)),
        );
      }
      return;
    }
    _waitTimer?.cancel();
    _nextTripRadarDemoTimer?.cancel();
    _nextTripRadarMatchTimer?.cancel();
    if (!mounted) {
      return;
    }
    _waybills.completeCurrent();
    await _sheet.finished();
    if (!mounted) return;
    // Fix job 5 (owner 2026-11-05): the next trip — a live one he accepted
    // during this trip, or a booked ride whose time to drive is near — opens
    // on screen after this one, with an information popup (OK only).
    // Finder A4: the summary shows at once; the server is asked for the
    // next trip behind it, and Done waits only if it has not answered yet.
    final nextRide = queuedNext ? _nextRideFor(offer) : null;
    Future<Widget?>? nextRideLater;
    if (nextRide == null) {
      final screen = widget, waybills = _waybills;
      nextRideLater = openNextTripAfter(screen.tripId).then<Widget?>((opened) {
        if (opened == null) return null;
        final booked = opened.next.booked;
        final ride = tripScreenFor(
          opened.ride,
          start: TripScreenStart.saved,
          justAccepted: true,
          // A booked ride has its own sheet, with Cancel ride.
          bookedStart: booked,
          locationRepository: screen.locationRepository,
          routeRepository: screen.routeRepository,
          waybillRepository: waybills,
          sessionController: screen.sessionController,
          activeRideRepository: screen.activeRideRepository,
          dispatchRepository: screen.dispatchRepository,
        );
        return booked
            ? ride
            : NextTripPopupHost(next: opened.next, child: ride);
      }, onError: (Object _) => null);
    }
    Navigator.of(context).pushReplacement(
      BottomToTopTransition(
        DriverRideCompleted(
          tripId: widget.tripId,
          waybillRepository: _waybills,
          sessionController: widget.sessionController,
          activeRideRepository: widget.activeRideRepository,
          nextRide: nextRide,
          nextRideLater: nextRideLater,
          paidByCash: _AcceptRidePayment(this)._paidByCashNow,
          paymentMethod: _AcceptRidePayment(this)._paymentMethodNow,
          cashCollected: _settledPaid().cash,
          receiptNumber: _AcceptRideStateGetters(
            this,
          )._serverMoney?.finish?.receiptNumber,
        ),
      ),
    );
  }
}
