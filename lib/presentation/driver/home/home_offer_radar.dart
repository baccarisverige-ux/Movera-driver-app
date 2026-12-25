part of 'home.dart';

// Offer and Trip Radar orchestration for DriverHome.
// Timers and fields stay on the state. This extension is the only
// place that schedules or presents those demo offers.

enum _HomeRadarMatchState { available, resolving, claimedElsewhere }

/// Why a Radar offer is leaving the list.
enum _RadarOfferGone {
  /// This driver tapped Match and another driver won.
  lostOwnMatch,

  /// Expired, cancelled by the rider or gone from Radar for another reason.
  unavailable,

  /// Dispatch withdrew it: another driver (of its radar group) took it.
  takenElsewhere,
}

class _HomeDirectOffer {
  final String id;

  /// X9: the trip behind this offer, when dispatch sent it (never [id]).
  final String? tripId;
  final String category;

  /// Why it is Exclusive, shown on its card (see [ExclusiveReasons]).
  final String reason;

  /// The rider's fare as dispatch sent it, e.g. "104,80 kr". The driver
  /// never sees it (owner decision 2026-10-26): the card shows and the
  /// trip keeps [driverPay]; a cash trip collects [riderCash].
  final String fare;

  /// What the rider pays, for the waybill ([RideOffer.riderFareLabel]).
  final String? riderFare;
  final String rating;
  final int pickupMinutes;
  final double pickupKm;
  final int tripMinutes;
  final double tripKm;
  final String pickup;
  final String dropoff;
  final LatLng pickupPosition;
  final LatLng dropoffPosition;
  final bool reservation;
  final bool cash;

  /// R8-4: cash to take from the rider when not the fare; see [RideOffer].
  final String? cashToCollect;
  final int bags;
  final String payment;

  /// Fable review 2026-12-14: the server's wire paymentMethod (only card /
  /// apple_pay means "paid by card – collect nothing"); null when none.
  final String? paymentMethod;

  /// A reservation's pickup time, e.g. "07:40".
  final String? pickupTime;

  /// A booked ride sent as a normal offer: its time, for the badge only.
  final String? bookedTime;

  /// Its whole pickup time, for "In 28 min".
  final DateTime? bookedAt;
  final bool driverSigned = false;

  /// The rider, for the trip screen.
  final String riderName;
  final int riderTrips;

  /// Stops between pickup and drop-off, passed into the trip.
  final List<ReservationStop> stops;

  /// Admin raised the fare, e.g. "+40 kr" (Q13).
  final String? fareBoost;

  /// A scheduled ride Movera assigned to this driver (Q29): Accept keeps
  /// it for later instead of opening a trip.
  final bool assigned;

  /// How long its Exclusive card stays; null for the usual offer time.
  final Duration? lifetime;

  /// Q18: admin's priority or Movera-paid bonus ([fare] includes it): the
  /// red "Priority" badge.
  final bool priority;

  /// Movera-paid extra already in [fare] (Q16): the trip's earnings say
  /// "incl. +X Movera bonus".
  final Money? driverBonus;

  /// The admin's radar group (contract `Offer.groupId`); null otherwise.
  final String? groupId;

  /// An admin direct assign (contract §3.1): "Assigned by Movera".
  bool get adminAssigned => reason == ExclusiveReasons.assigned && !assigned;

  /// Dispatch's own Exclusive offer for this driver (an admin direct
  /// assign, or `kind: exclusive` / `assigned`): Accept is its claim.
  final bool dispatchExclusive;

  /// The server's driver net and pickup pay (driver-r5-1); a demo offer
  /// writes its sample earnings out.
  final String? driverEarnings;
  final Money? serverPickupPay;

  /// Contract v0.18.89 `Offer.driverTotal`: what the driver gets, pickup
  /// pay included; when sent, the only number the card shows.
  final Money? serverDriverTotal;

  /// Accept is dispatch's claim (§3, §3.1).
  bool get claimedViaDispatch => adminAssigned || dispatchExclusive;

  /// The driver's own money for the trip, the number its card shows
  /// ([OfferCardDetails.fare]): only [driverEarnings]; "—" without them,
  /// never worked out on the phone (owner decision 2026-11-10). The
  /// card's pickup pay is added at accept (driver-12).
  String get driverPay => DriverOfferRules.current.card.fare(
    fare,
    bonus: WaybillRecord.bonusLabel(driverBonus),
    earnings: driverEarnings,
  );

  /// On a cash trip, the cash the rider hands over: [cashToCollect] from
  /// dispatch. Against a live server nothing else (price audit 2026-11-14
  /// gap 11: never worked out on the phone; the trip then reads the
  /// server's `cashToCollect`); a demo offer: [fare] without Movera's
  /// [driverBonus] (driver-u61), [fare] as it is when it is not an amount.
  String? get riderCash {
    final cash = cashToCollect;
    if (cash != null) return cash;
    if (LiveDriverServices.active) return null;
    final money = Money.parseLabel(fare);
    return money == null
        ? fare
        : RideOffer.riderCashOf(money, driverBonus).formatted;
  }

  /// Accept and No go through dispatch's accept/decline (§3.1).
  bool get viaDispatchAnswer => claimedViaDispatch || groupId != null;

  const _HomeDirectOffer({
    required this.id,
    this.tripId,
    required this.category,
    this.reason = '',
    required this.fare,
    this.riderFare,
    required this.rating,
    required this.pickupMinutes,
    required this.pickupKm,
    required this.tripMinutes,
    required this.tripKm,
    required this.pickup,
    required this.dropoff,
    required this.pickupPosition,
    required this.dropoffPosition,
    this.reservation = false,
    this.cash = false,
    this.cashToCollect,
    this.bags = 0,
    this.payment = 'Card',
    this.paymentMethod,
    this.pickupTime,
    this.riderName = '',
    this.riderTrips = 0,
    this.stops = const <ReservationStop>[],
    this.fareBoost,
    this.assigned = false,
    this.lifetime,
    this.priority = false,
    this.driverBonus,
    this.groupId,
    this.dispatchExclusive = false,
    this.driverEarnings,
    this.serverPickupPay,
    this.serverDriverTotal,
    this.bookedTime,
    this.bookedAt,
  });

  /// A dispatch offer on Home. A reservation keeps its pickup time for
  /// its "Reservation" badge.
  factory _HomeDirectOffer.fromRide(
    RideOffer offer, {
    String reason = '',
    bool assigned = false,
    Duration? lifetime,
    bool dispatchExclusive = false,
  }) => _HomeDirectOffer(
    id: offer.id,
    tripId: offer.tripId,
    category: offer.category,
    reason: reason,
    fare: offer.fareLabel,
    riderFare: offer.riderFareLabel,
    rating: offer.rating,
    pickupMinutes: offer.pickupMinutes,
    pickupKm: offer.pickupKm,
    tripMinutes: offer.tripMinutes,
    tripKm: offer.tripKm,
    pickup: offer.pickup,
    dropoff: offer.dropoff,
    pickupPosition: offer.pickupPosition.toLatLng(),
    dropoffPosition: offer.dropoffPosition.toLatLng(),
    bags: offer.bags,
    payment: offer.payment,
    paymentMethod: offer.paymentMethod,
    cash: RadarOfferView.isCash(offer.payment),
    cashToCollect: offer.cashToCollectLabel,
    reservation: offer.isReservation,
    pickupTime: offer.reservationTime,
    bookedTime: offer.bookedTime,
    bookedAt: offer.bookedAt,
    riderName: offer.riderName,
    riderTrips: offer.riderTrips,
    stops: offer.stops,
    fareBoost: offer.fareBoostLabel,
    assigned: assigned,
    lifetime: lifetime,
    priority: offer.isPriority,
    driverBonus: offer.driverBonus,
    groupId: offer.groupId,
    dispatchExclusive: dispatchExclusive,
    driverEarnings: offer.driverEarnings?.formatted,
    serverPickupPay: offer.pickupPay,
    serverDriverTotal: offer.driverTotal,
  );
}

/// W1-12: Exclusive offers this phone answered No by itself, once each.
final _unfitDeclinedOf = Expando<Set<String>>('unfitDeclined');

/// Stopped or driving, with the timer that ends a stop the GPS went quiet
/// in (§3.3 Radar limits).
class _HomeDriveMotion extends DriverMotion {
  Timer? settle;

  void stopTimer() {
    settle?.cancel();
    settle = null;
  }

  @override
  void reset() {
    stopTimer();
    super.reset();
  }
}

extension _HomeOfferRadar on _DriverHomeState {
  Set<String> get _unfitDeclined => _unfitDeclinedOf[this] ??= <String>{};

  /// Radar trips waiting for a card, shown or held, at most this many.
  static const int _homeRadarQueue = 4;

  /// Dispatch › Modes: Radar cards over the map now (`offers.radarApp`,
  /// contract §3.3), stopped or driving.
  int get _maxHomeRadarOffers =>
      DriverOfferRules.current.radarApp.cardLimit(moving: _motion.moving);

  /// Whether the full-screen Radar list may open now (off, or locked while
  /// driving, in Dispatch › Modes).
  bool get _radarListAllowed =>
      DriverOfferRules.current.radarApp.listOpen(moving: _motion.moving);

  /// The driver taps for the full list. Off or locked while driving in
  /// Dispatch › Modes: it stays closed and the island says why.
  bool _radarListMayOpen() {
    if (_radarListAllowed) return true;
    IslandMessages.show(
      HomeIslandNotices.radarListClosed(
        driving: DriverOfferRules.current.radarApp.fullOn,
      ),
    );
    return false;
  }

  /// One GPS fix: stopped or driving now. A phone standing still may send
  /// no more fixes, so a stop that began settles on a timer too: the list
  /// never stays locked in a parked car.
  void _feedMotion(DriverLocation location) {
    if (!mounted || !_isOnline) {
      _motion.reset();
      return;
    }
    final changed = _motion.update(
      speedMps: location.speedMetersPerSecond,
      at: location.measuredAt ?? DateTime.now(),
    );
    if (!_motion.stopping) {
      _motion.stopTimer();
    } else {
      _motion.settle ??= Timer(_motion.hysteresis, () {
        _motion.settle = null;
        if (mounted && _isOnline && _motion.settleStop()) _onMotionChanged();
      });
    }
    // An open list that may not be open (it waited for its own Match, or
    // admin switched it off) closes on the next fix.
    if (changed || (showRideRequests && !_radarListAllowed)) {
      _onMotionChanged();
    }
  }

  /// Stopped ↔ driving changed the limits: close a locked list and move
  /// cards over the new limit back to held (or held ones onto the deck).
  void _onMotionChanged() {
    // A Match being sent from the list is answered first (as Back does).
    if (showRideRequests && !_radarListAllowed && !_radarListClaiming.value) {
      _rebuild(() => showRideRequests = false);
    }
    _refreshRadarHomeOffers();
  }

  void _maybeShowSoonReservation() {
    if (!_soonReservationReady ||
        !mounted ||
        !_isOnline ||
        RideCheckGate.open) {
      return;
    }
    final offer = _HomeScheduled(this)._soonReservationOffer();
    // Close to pickup means minutes before its pickup time, not the
    // drive to it.
    if (offer == null ||
        offer.driverSigned ||
        !_HomeScheduled(this)._exclusiveStepReached(offer.id)) {
      return;
    }
    // Taken already (here or elsewhere): it is gone everywhere (R23).
    if (!ScheduledRideStore.isOpen(offer.id)) {
      return;
    }
    // Q2 (owner 2026-11-07): destination mode hides no offer.

    // Close to pickup it is an Exclusive offer, no longer the popup.
    _HomeReservation(this)._reservationBecomesExclusive(offer.id);
    _showOutsideRadarOffer(offer);
    if (_outsideRadarOffer?.id == offer.id) {
      _soonReservationReady = false;
    } else if (!_isDirectOfferRoutePreview) {
      // Held back: the map follows the car until it comes.
      _camera.endPreview();
    }
  }

  /// Q2 (owner 2026-11-07, "Show all offres with badge on your way"):
  /// destination mode hides no offer (Exclusive, booked or Radar); an offer
  /// whose drop-off is on the way to the destination gets the
  /// [DriverTexts.offerOnYourWay] badge (« Sur votre chemin »).
  bool _offerOnYourWay(LatLng dropoff) =>
      _destinationModeActive &&
      _destinationPosition != null &&
      _followsDestination(dropoff);

  /// R13-9: a drop-off near the road route to the destination (admin
  /// corridor) that brings the driver closer, by admin's focus. Since Q2
  /// it only decides the "On your way" badge, never whether an offer shows.
  bool _followsDestination(LatLng dropoff) {
    if (!_destinationModeActive) {
      return true;
    }
    final destination = _destinationPosition;
    if (destination == null) {
      return true;
    }
    return DestinationFilter.follows(
      driver: GeoPointMaps.fromLatLng(_driverPosition),
      destination: GeoPointMaps.fromLatLng(destination),
      dropoff: GeoPointMaps.fromLatLng(dropoff),
      route: _cameraRoute?.points ?? const <GeoPoint>[],
    );
  }

  void _clearDirectOfferRoute() {
    if (!mounted) {
      return;
    }
    _offerRouteFrame.stopLine();
    _HomeExclusive(this)._sinkExclusiveIfGone();
    _rebuild(() {
      _mapPreviews.cancel();
      _camera.endPreview();
      _isDirectOfferRoutePreview = false;
      _directOfferRouteMarkers = {};
      _directOfferRoutePolylines = {};
    });
  }

  Future<void> _showOutsideRadarOffer(
    _HomeDirectOffer offer, {
    int held = 0,
  }) async {
    if (_declineUnfitExclusive(offer)) return;
    // Job 0.18.176: the radar hold is down: parked, not shown (and the
    // sheet is not closed under the finger, H-3 below).
    if (_offlineHoldActive) {
      _parkDuringHold(offer, outside: true);
      return;
    }
    // The reservation up on the dock holds the offer back, but not longer
    // than it would have lasted on screen: then it has expired.
    const wait = Duration(seconds: 2);
    final lifetime = offer.lifetime ?? _DriverHomeState._outsideOfferLifetime;
    if (wait * held > lifetime) {
      return;
    }
    // Live sweep 2026-11-02 H-3: a live Exclusive offer needs the driver
    // now. The side menu and the expanded home sheet go down for it
    // instead of holding it until it expires unseen.
    final drawerOpen = _scaffoldKey.currentState?.isDrawerOpen ?? false;
    final sheetUp = _mainPanelPosition > 0.04 || isPanelOpen;
    if (mounted &&
        LiveDriverServices.active &&
        !RideCheckGate.open &&
        (drawerOpen || sheetUp)) {
      if (drawerOpen) _scaffoldKey.currentState?.closeDrawer();
      if (sheetUp && _panelController.isAttached) _panelController.close();
      _directOfferTimer?.cancel();
      _directOfferTimer = Timer(
        const Duration(milliseconds: 400),
        () => _showOutsideRadarOffer(offer, held: held + 1),
      );
      return;
    }
    // So does an open Ride check (R10-2) until the driver answers, and
    // the side menu, which would cover it (driver-u115).
    if (mounted &&
        (RideCheckGate.open ||
            _HomeReservationLive(this)._reservationHoldsOffers ||
            (_scaffoldKey.currentState?.isDrawerOpen ?? false))) {
      _directOfferTimer?.cancel();
      _directOfferTimer = Timer(
        wait,
        () => _showOutsideRadarOffer(offer, held: held + 1),
      );
      return;
    }
    // Job 3 / L4: dispatch's Exclusive offer is for this driver only and
    // runs out; it is never hidden behind Radar cards. Once every other
    // check passes they step aside (kept, off screen) and come back when
    // it leaves. A Radar Match already sent is answered first; the offer
    // is tried again when it settles ([_retryHeldExclusive]).
    final cardsStepAside =
        offer.claimedViaDispatch && _homeRadarMatchingOfferId == null;
    if (!mounted ||
        !_isOnline ||
        showRideRequests ||
        // One Exclusive offer at a time: a waiting one never replaces it,
        // and the one up is not shown again (that would restart its
        // countdown, driver-72).
        _outsideRadarOffer != null ||
        // Its card is sliding down: it is leaving.
        _exclusive.leaving ||
        (_radarHomeOffers.isNotEmpty && !cardsStepAside) ||
        // Radar trips waiting off screen hold an Exclusive offer back,
        // but not a reservation close to pickup: it needs a driver soon.
        (!offer.reservation &&
            !offer.claimedViaDispatch &&
            (_pendingRadarHomeOffers.isNotEmpty || _hasRideOffers)) ||
        !_HomeScheduled(this)._fitsSchedule(offer) ||
        !_HomeOfferRules(this)._offerAllowed(offer) ||
        (offer.reservation &&
            (offer.driverSigned ||
                !_HomeScheduled(this)._exclusiveStepReached(offer.id))) ||
        _mainPanelPosition > 0.04 ||
        isPanelOpen) {
      return;
    }

    if (cardsStepAside) _setRadarCardsAside();
    _HomeReservationLive(this)._bookedPopupStepsAside();
    _outsideOfferTimeoutTimer?.cancel();
    _rebuild(() {
      _outsideRadarOffer = offer;
    });
    if (offer.claimedViaDispatch) {
      _adminAssignsShown.add(offer.id);
    }
    // The sheet rises over the dock; its orb's ring starts full. The
    // route comes onto the map once the sheet has settled.
    _HomeExclusive(this)._raiseExclusive(offer, lifetime);
    // The island says it too while the card arrives. A plain Exclusive
    // needs no message: its own face says "Exclusive · Pickup N min" with
    // the blue tick (wexc-final; walk 2026-12-24 point 4), and a message
    // would stand in front of it.
    if (offer.assigned || offer.reservation) {
      IslandMessages.show(
        (offer.assigned
                ? HomeIslandNotices.assignedRide
                : HomeIslandNotices.exclusiveReservation)
            .forRide(offer.id),
      );
    }
    // And it is in Notifications (Q31, N1).
    final feed = DriverNotificationFeed.instance;
    feed.add(
      DriverNotices.exclusiveOffer(at: feed.now, seconds: lifetime.inSeconds),
      popup: false,
    );

    _outsideOfferTimeoutTimer = Timer(lifetime, () {
      if (!mounted || _outsideRadarOffer?.id != offer.id) {
        return;
      }
      // Ran out without Accept: it counts as missed (Q16).
      _dismissOutsideRadarOffer(missed: true);
    });
  }

  /// W1-12: true when dispatch's Exclusive [offer] is not shown because it
  /// does not fit his next booked ride. The server hears No at once, once
  /// per offer, so the rider's search goes on; the driver reads nothing. A
  /// Radar trip has no such answer: it is only not shown.
  ///
  /// A booked ride an admin gives him can be for hours later, and the check
  /// reads every offer as a trip now: it is not shown, as before, but the
  /// phone gives no No for him.
  bool _declineUnfitExclusive(_HomeDirectOffer offer) {
    if (!mounted ||
        !_isOnline ||
        !offer.claimedViaDispatch ||
        (offer.adminAssigned && offer.bookedAt != null) ||
        _HomeScheduled(this)._fitsSchedule(offer)) {
      return false;
    }
    if (_unfitDeclined.add(offer.id)) {
      unawaited(_dispatch.declineOffer(offer.id));
    }
    return true;
  }

  /// Job 3 / L4: the Radar cards on Home wait off screen (first in the
  /// queue, same order) while an Exclusive offer is up.
  void _setRadarCardsAside() {
    if (_radarHomeOffers.isEmpty) {
      return;
    }
    _rebuild(() {
      final aside = [..._radarHomeOffers];
      _radarHomeOffers.clear();
      _pendingRadarHomeOffers
        ..removeWhere((item) => aside.any((card) => card.id == item.id))
        ..insertAll(0, aside);
    });
    _clearRadarRouteIfNoCards();
  }

  /// The Exclusive offer leaves. [missed]: it ran out without an answer
  /// (ignored); a row of those takes the driver offline (Q16). The
  /// driver's own No (× or the down arrow) is not a miss. Its card
  /// slides back into the sheet first; the offer clears once it is down.
  void _dismissOutsideRadarOffer({bool missed = false}) {
    _outsideOfferTimeoutTimer?.cancel();
    _outsideOfferTimeoutTimer = null;
    if (!mounted) {
      return;
    }

    final gone = _outsideRadarOffer;
    if (gone != null) {
      if (_exclusive.leaving) {
        return;
      }
      _rebuild(() => _exclusive.leaving = true);
      _HomeExclusive(this)._sinkExclusive(
        then: () {
          if (mounted && _outsideRadarOffer?.id == gone.id) {
            _outsideRadarOfferGone(gone, missed: missed);
          }
        },
      );
      return;
    }
    _outsideRadarOfferGone(null, missed: missed);
  }

  void _outsideRadarOfferGone(_HomeDirectOffer? gone, {bool missed = false}) {
    _rebuild(() {
      _outsideRadarOffer = null;
    });
    _clearDirectOfferRoute();
    _releasePendingRadarOffers();
    // Not accepted in time: Movera picks another driver (Q29).
    if (gone != null && gone.assigned) {
      _HomeScheduled(this)._assignmentMissed(gone);
      // An untaken reservation stays a Radar trip (R22).
    } else if (gone != null && gone.reservation) {
      _HomeReservation(this)._reservationToDeck(gone.id);
    }
    // A ride Movera assigned may be waiting for this place.
    _HomeScheduled(this)._maybeShowAssignment();
    if (missed && gone != null && _countsTowardOffline(gone)) {
      _HomeOfferRules(this)._exclusiveMissed();
    }
  }

  /// See [ExclusiveAnswers.counts] (contract §6.7, G4 E3; v0.18.120: only
  /// offers that ran out reach this, never a declined one).
  bool _countsTowardOffline(_HomeDirectOffer offer) => ExclusiveAnswers.counts(
    live: LiveDriverServices.active,
    reservation: offer.reservation,
    scheduledAssignment: offer.assigned,
  );

  void _showRadarHomeOffer(_HomeDirectOffer offer) {
    if (_offlineHoldActive) {
      _parkDuringHold(offer, outside: false);
      return;
    }
    if (!mounted ||
        !_isOnline ||
        !_HomeScheduled(this)._fitsSchedule(offer) ||
        !_HomeOfferRules(this)._offerAllowed(offer) ||
        _radarHomeOffers.any((item) => item.id == offer.id) ||
        _pendingRadarHomeOffers.any((item) => item.id == offer.id) ||
        _radarHomeOffers.length + _pendingRadarHomeOffers.length >=
            math.max(_homeRadarQueue, _maxHomeRadarOffers)) {
      return;
    }

    // Dispatch owns offer expiry and claim state for both Home and Radar.

    if (RideCheckGate.open ||
        _outsideRadarOffer != null ||
        _HomeReservationLive(this)._reservationHoldsOffers) {
      _rebuild(() {
        _hasRideOffers = true;
        _pendingRadarHomeOffers.add(offer);
      });
      return;
    }

    // New trips join the back of the deck, so the front card the driver
    // reads never changes under them.
    if (_radarHomeOffers.length < _maxHomeRadarOffers) {
      _activateRadarHomeOffer(offer);
      return;
    }

    _rebuild(() {
      _hasRideOffers = true;
      _pendingRadarHomeOffers.add(offer);
    });
  }

  void _activateRadarHomeOffer(_HomeDirectOffer offer) {
    if (!mounted ||
        !_isOnline ||
        _radarHomeOffers.length >= _maxHomeRadarOffers ||
        _radarHomeOffers.any((item) => item.id == offer.id)) {
      return;
    }

    _HomeReservationLive(this)._bookedPopupStepsAside();
    _rebuild(() {
      _hasRideOffers = true;
      _radarHomeOffers.add(offer);
      _pendingRadarHomeOffers.removeWhere((item) => item.id == offer.id);
    });
    _startRadarPickWindow(offer);
    // Demo: with a full deck, one trip behind gets taken elsewhere.
    if (_radarHomeOffers.length >= 3) {
      _scheduleHomeRadarExternalClaimDemo();
    }
  }

  void _refreshRadarHomeOffers() {
    if (!mounted ||
        !_isOnline ||
        RideCheckGate.open ||
        _outsideRadarOffer != null ||
        _HomeReservationLive(this)._reservationHoldsOffers ||
        (_pendingRadarHomeOffers.isEmpty &&
            _radarHomeOffers.length <= _maxHomeRadarOffers) ||
        // Cards are off in admin and none is up: nothing to change.
        (_radarHomeOffers.isEmpty && _maxHomeRadarOffers == 0)) {
      return;
    }

    final refreshed = <_HomeDirectOffer>[
      ..._radarHomeOffers,
      ..._pendingRadarHomeOffers,
    ];

    // Over the card limit (§3.3): held until a slot frees, never lost.
    final (shown: next, held: held) = splitRadarDeck(
      refreshed,
      limit: _maxHomeRadarOffers,
      id: (offer) => offer.id,
      gone: (offer) => _radarOfferExpired.contains(offer.id),
      // A card whose Match is out, or that says "Taken", stays up.
      keep: (offer) =>
          _radarHomeOffers.contains(offer) &&
          _homeRadarStateFor(offer.id) != _HomeRadarMatchState.available,
    );

    // Trips whose pick window ran out leave on refresh.
    next.removeWhere((offer) => _radarOfferExpired.contains(offer.id));
    _radarOfferExpired.clear();
    _radarOfferDeadlines.removeWhere(
      (id, _) => !next.any((offer) => offer.id == id),
    );
    for (final offer in next) {
      _startRadarPickWindow(offer);
    }

    if (next.isNotEmpty) _HomeReservationLive(this)._bookedPopupStepsAside();
    _rebuild(() {
      _radarHomeOffers
        ..clear()
        ..addAll(next);
      _pendingRadarHomeOffers
        ..clear()
        ..addAll(held);
      _hasRideOffers =
          _radarHomeOffers.isNotEmpty || _pendingRadarHomeOffers.isNotEmpty;
    });

    _dispatch.refreshOffers();
    _scheduleHomeRadarExternalClaimDemo();
  }

  /// Starts [offer]'s pick window once; when it ends, Match fades.
  /// D-04: the window has one deadline, set when the trip is listed. A
  /// pause cancels the timer only; back on screen it gets the time left,
  /// or Match fades at once when the window ran out meanwhile.
  void _startRadarPickWindow(_HomeDirectOffer offer) {
    if (_radarOfferTimeoutTimers.containsKey(offer.id) ||
        _radarOfferExpired.contains(offer.id)) {
      return;
    }
    final now = ScheduledClock.realNow();
    final deadline = _radarOfferDeadlines.putIfAbsent(offer.id, () {
      final window = _DriverHomeState._radarOfferPickWindow;
      // driver-r5-3: never past the server's `expiresAt` (a card that
      // waited behind the deck, or arrived late, has less time left).
      final server = _latestDispatchOffers
          .where((item) => item.id == offer.id)
          .firstOrNull
          ?.expiresAt
          ?.difference(now);
      return now.add(server != null && server < window ? server : window);
    });
    final left = deadline.difference(now);
    _radarOfferTimeoutTimers[offer.id] = Timer(
      left.isNegative ? Duration.zero : left,
      () {
        // driver-u128: a window that ends during a Match claim can be
        // armed again (at once) if the claim leaves the card available.
        _radarOfferTimeoutTimers.remove(offer.id);
        if (!mounted ||
            !_radarHomeOffers.any((item) => item.id == offer.id) ||
            _homeRadarStateFor(offer.id) != _HomeRadarMatchState.available) {
          return;
        }
        _rebuild(() => _radarOfferExpired.add(offer.id));
      },
    );
  }

  void _releasePendingRadarOffers() {
    if (!mounted ||
        !_isOnline ||
        RideCheckGate.open ||
        _outsideRadarOffer != null ||
        _HomeReservationLive(this)._reservationHoldsOffers) {
      return;
    }
    // Q16: an admin direct assign that waited behind them comes first.
    final admin = _pendingAdminAssign;
    if (admin != null && _radarHomeOffers.isEmpty) {
      unawaited(_showOutsideRadarOffer(admin));
      if (_outsideRadarOffer != null) {
        return;
      }
    }
    if (_pendingRadarHomeOffers.isEmpty) {
      return;
    }

    // Nothing on screen: load the new trips and open the offers popup.
    // With trips already listed, new ones wait behind the "new" button
    // so the list never jumps while the driver reads it.
    if (_radarHomeOffers.isEmpty) {
      _refreshRadarHomeOffers();
      return;
    }
    _rebuild(() {
      _hasRideOffers = true;
    });
  }

  /// R10-2: offers that waited for the Ride check answer come up now.
  void _onRideCheckGate() {
    if (!mounted || RideCheckGate.open) {
      return;
    }
    _rebuild(() {});
    _releasePendingRadarOffers();
    _maybeShowSoonReservation();
  }

  void _dismissRadarHomeOffer(_HomeDirectOffer offer) {
    // A Match already sent is answered first: its card stays until the
    // claim is won (the trip opens) or lost (it leaves then).
    if (offer.id == _homeRadarMatchingOfferId) {
      return;
    }
    _radarOfferTimeoutTimers.remove(offer.id)?.cancel();
    if (!mounted) {
      return;
    }

    _rebuild(() {
      _radarHomeOffers.removeWhere((item) => item.id == offer.id);
      _pendingRadarHomeOffers.removeWhere((item) => item.id == offer.id);
      _homeRadarMatchStates.remove(offer.id);
      _homeRadarGoneReasons.remove(offer.id);
      _radarOfferExpired.remove(offer.id);
      _radarOfferDeadlines.remove(offer.id);
      _hasRideOffers =
          _radarHomeOffers.isNotEmpty || _pendingRadarHomeOffers.isNotEmpty;
    });

    if (_radarHomeOffers.isEmpty && _pendingRadarHomeOffers.isNotEmpty) {
      _releasePendingRadarOffers();
    } else if (_pendingRadarHomeOffers.isNotEmpty &&
        !RideCheckGate.open &&
        _outsideRadarOffer == null &&
        !_HomeReservationLive(this)._reservationHoldsOffers) {
      // A slot is free (§3.3): the next held trip joins the back.
      _activateRadarHomeOffer(_pendingRadarHomeOffers.first);
    }
    // R13-3: the last card left (×, taken elsewhere, gone from dispatch):
    // its route and pins go too, and the map follows the car again.
    _clearRadarRouteIfNoCards();
    if (_radarHomeOffers.isEmpty && _pendingRadarHomeOffers.isEmpty) {
      // G6 live fix 1: an Exclusive offer held back by the cards that just
      // left comes up now (it was never shown again before).
      final admin = _pendingAdminAssign;
      if (admin != null && _isOnline && LiveDriverServices.active) {
        unawaited(_showOutsideRadarOffer(admin));
      }
      _maybeShowSoonReservation();
      _HomeScheduled(this)._maybeShowAssignment();
    }
  }

  void _startHomeRadarMatch(_HomeDirectOffer offer) {
    if (!_radarHomeOffers.any((item) => item.id == offer.id) ||
        _homeRadarStateFor(offer.id) != _HomeRadarMatchState.available ||
        _homeRadarMatchingOfferId != null) {
      return;
    }
    // Match keeps Home quiet (G4-E6: Radar offers never ring).
    _offerSound.silence();

    _rebuild(() {
      _homeRadarMatchingOfferId = offer.id;
      _homeRadarMatchStates[offer.id] = _HomeRadarMatchState.resolving;
    });
    IslandMessages.show(HomeIslandNotices.matching.forRide(offer.id));

    unawaited(_claimHomeRadarOffer(offer));
  }

  /// Deck and waiting Radar offers that left dispatch without a claim of
  /// ours are gone. driver-r5-32: also run when a full Radar list Match
  /// ends with no trip, since the sweep was skipped while it was out.
  void _sweepGoneRadarOffers() {
    final ids = _latestDispatchOffers.map((item) => item.id).toSet();
    for (final offer in [..._radarHomeOffers, ..._pendingRadarHomeOffers]) {
      if (ids.contains(offer.id) ||
          _homeRadarStateFor(offer.id) != _HomeRadarMatchState.available) {
        continue;
      }
      if (_pendingRadarHomeOffers.contains(offer)) {
        // Waiting off screen: there is no card to show as taken, so
        // it just leaves. A "Taken" state with a removal timer could
        // outlive a pause and land on the deck for good (driver-u129).
        _dismissRadarHomeOffer(offer);
        continue;
      }
      // Gone from Radar without a claim of ours: the reason is not
      // known here (rider cancelled, expired, taken elsewhere…).
      _resolveHomeRadarMatchLost(offer, _RadarOfferGone.unavailable);
    }
  }

  /// Radar trips open right now, the ones the full Radar screen lists.
  int get _radarTripsOpen => _latestDispatchOffers
      .where(
        (offer) =>
            offer.isNearby &&
            !offer.isExclusive &&
            _HomeOfferRules(this)._rideAllowed(offer),
      )
      .length;
  void _showDispatchOfferAt(int index) {
    final offers = _latestDispatchOffers
        .where((offer) => offer.isNearby && !offer.isExclusive)
        .toList();
    if (index >= offers.length) {
      return;
    }
    _showRadarHomeOffer(_homeOfferFromDispatch(offers[index]));
  }

  /// A Radar trip from dispatch as a Home deck card.
  _HomeDirectOffer _homeOfferFromDispatch(RideOffer offer) =>
      _HomeDirectOffer.fromRide(offer);

  void _openClaimedHomeOffer() {
    final offer = _claimedHomeOffer;
    if (!mounted || !_liveVisible || offer == null) {
      return;
    }
    _homeRadarNoticeTimer?.cancel();
    _homeRadarNoticeTimer = Timer(const Duration(milliseconds: 850), () {
      if (!mounted || !_liveVisible || _claimedHomeOffer?.id != offer.id) {
        return;
      }
      // driver-r5-24: a sheet or dialog is over Home. The trip cannot
      // open yet; the claim waits and [_backOnTop] opens it.
      if (ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      final source = _claimedHomeSource;
      if (source == null) {
        _acceptRadarHomeOffer(offer);
      } else {
        _openOfferTrip(offer, source);
      }
    });
  }

  /// A won Exclusive Accept (a reservation close to pickup, an admin
  /// direct assign) opens its trip now. With a screen over Home (a
  /// drawer item, a dialog) it waits like a won Radar Match and opens
  /// as soon as Home is back on top (driver-73). Dispatch gave the trip
  /// to this driver: it is never dropped, even when the offer left the
  /// screen while dispatch decided (driver-u131, driver-u140).
  void _openWonOffer(_HomeDirectOffer offer, String matchedVia) {
    if (_liveVisible && ModalRoute.of(context)?.isCurrent != false) {
      _openOfferTrip(offer, matchedVia);
      return;
    }
    _homeRadarNoticeTimer?.cancel();
    _rebuild(() {
      _claimedHomeOffer = offer;
      _claimedHomeSource = matchedVia;
    });
  }

  /// R13-3 (C): back on screen after a pause, which cancelled the offer
  /// timers. The Exclusive offer gets its time left; Radar cards taken
  /// elsewhere meanwhile leave; the others get their pick window again.
  void _resumeOfferTimers() {
    if (!mounted) {
      return;
    }
    _HomeExclusive(this)._resumeExclusiveTimeout();
    for (final offer in _radarHomeOffers) {
      if (_homeRadarStateFor(offer.id) == _HomeRadarMatchState.available) {
        _startRadarPickWindow(offer);
      }
    }
    final taken = [
      for (final offer in _radarHomeOffers)
        if (_homeRadarStateFor(offer.id) ==
            _HomeRadarMatchState.claimedElsewhere)
          offer,
    ];
    if (taken.isEmpty) {
      return;
    }
    _homeRadarExternalClaimCleanupTimer?.cancel();
    _homeRadarExternalClaimCleanupTimer = Timer(
      const Duration(milliseconds: 1200),
      () {
        for (final offer in taken) {
          if (mounted &&
              _homeRadarStateFor(offer.id) ==
                  _HomeRadarMatchState.claimedElsewhere) {
            _dismissRadarHomeOffer(offer);
          }
        }
      },
    );
  }

  void _cancelAllOfferTimers({bool preserveClaim = false}) {
    _outsideOfferTimeoutTimer?.cancel();
    _outsideOfferTimeoutTimer = null;
    _reservationOfferTimer?.cancel();
    _reservationOfferTimer = null;
    _homeRadarMatchResolutionTimer?.cancel();
    _homeRadarNoticeTimer?.cancel();
    _homeRadarExternalClaimTimer?.cancel();
    _homeRadarExternalClaimCleanupTimer?.cancel();
    for (final timer in _homeRadarLostMatchTimers.values) {
      timer.cancel();
    }
    _homeRadarLostMatchTimers.clear();
    if (!preserveClaim) {
      _homeRadarMatchingOfferId = null;
      _claimedHomeOffer = null;
      _claimedHomeSource = null;
      _homeRadarMatchStates.clear();
      _syncClaimLock();
    }
    for (final timer in _radarOfferTimeoutTimers.values) {
      timer.cancel();
    }
    _radarOfferTimeoutTimers.clear();
    // D-04: a pause (preserveClaim) keeps each pick window's deadline and
    // the trips whose window already ran out: resume must not revive them.
    if (!preserveClaim) {
      _motion.reset(); // offline, going online or closed
      _radarOfferExpired.clear();
      _radarOfferDeadlines.clear();
    }
  }

  void _acceptOutsideRadarOffer() {
    final offer = _outsideRadarOffer;
    if (offer == null) {
      return;
    }
    // Answered: the row of missed Exclusive offers starts again (Q16).
    ExclusiveAnswers.instance.accepted();
    // A ride Movera assigned is kept for later, through dispatch (Q29).
    if (offer.assigned) {
      _HomeScheduled(this)._acceptAssignment(offer);
      return;
    }
    // An admin direct assign or dispatch's Exclusive offer: dispatch
    // decides, like any claim (§3, §3.1).
    if (offer.claimedViaDispatch) {
      if (_exclusive.claimingId == null) {
        unawaited(_claimAdminAssign(offer));
      }
      return;
    }
    // A reservation goes to the first driver who claims it (R25).
    if (offer.reservation &&
        _HomeReservation(this)._exclusiveNeedsClaim(offer)) {
      return;
    }
    if (!offer.reservation) {
      _exclusiveDemoTaken = true;
    }
    _openOfferTrip(
      offer,
      // A stable key, not the label: the waiting rules read it (driver-u130).
      offer.reservation
          ? WaybillRecord.exclusiveReservationSource
          : WaybillRecord.exclusiveOfferSource,
    );
  }

  /// The down arrow, × or Back on the Exclusive offer: the driver's No.
  /// Owner 2026-11-16 "It's not when driver decline ! It count when driver
  /// ignore" (contract v0.18.120 `autoOffline.declined`; was: skipped like
  /// a time out, Q16/Q46): a decline never counts toward going offline and
  /// does not set the count back. An admin direct assign also tells
  /// dispatch No.
  void _declineOutsideRadarOffer() {
    final offer = _outsideRadarOffer;
    if (offer != null && offer.viaDispatchAnswer && !_exclusive.leaving) {
      unawaited(_dispatch.declineOffer(offer.id));
    }
    _dismissOutsideRadarOffer();
  }

  /// Opens the trip for [offer], with its rider and stops, and clears
  /// the offers on Home behind it.
  ///
  /// A scheduled ride opened at "Leave now" passes its pickup time
  /// [scheduledPickupAt] and reservation [scheduledRideId]: the trip
  /// watches the ETA to that pickup. [tripId]: the server's own trip id,
  /// when known before the offer carries it (a booked ride it started).
  void _openOfferTrip(
    _HomeDirectOffer offer,
    String matchedVia, {
    DateTime? scheduledPickupAt,
    String? scheduledRideId,
    Money? acceptedPickupPay,
    String? tripId,
    bool bookedStart = false,
  }) {
    _cancelAllOfferTimers();
    // G27: the offer's notices still waiting are over once its trip opens.
    IslandMessages.dropOffer(offer.id, HomeIslandNotices.offerGroups);
    // An Exclusive card slides back down behind the trip.
    _HomeExclusive(this)._sinkExclusive();
    _expandedDirectOfferTimer?.cancel();
    _offerSimulationTimer?.cancel();
    _radarOfferTwoTimer?.cancel();
    _radarOfferThreeTimer?.cancel();
    // The trip's money is the driver's own (owner decision 2026-10-26):
    // the share its card showed, with the card's pickup pay in it
    // (driver-12); a cash rider still hands over their own fare. "Leave
    // now" shows no card: its scheduled ride keeps its share, plus the
    // pickup pay an Exclusive card showed when it was saved for later
    // (driver-r5-12).
    final pay = offer.driverPay;
    final cash = offer.cash ? offer.riderCash : null;
    final leaveNow = scheduledPickupAt != null || scheduledRideId != null;
    // BQ-F1 (owner R2): "Leave now" opens with the server's driverTotal
    // as it is (its pickup pay already in it, never added twice), or "—"
    // on live without one.
    final terms = leaveNow
        ? PickupPayQuote.leaveNowTermsOf(
            fare: pay,
            leg: PickupLeg(km: offer.pickupKm, minutes: offer.pickupMinutes),
            serverTotal: offer.serverDriverTotal,
            // BQ-F1b: the started trip's own pickup pay (server), else
            // the claim's `Offer.pickupPay` kept at accept.
            acceptedPickupPay: offer.serverPickupPay ?? acceptedPickupPay,
            driverBonus: offer.driverBonus,
            cashToCollect: cash,
          )
        : _pickupPayOf(
            offer,
            onRadar:
                matchedVia == WaybillRecord.moveraRadarSource ||
                _radarHomeOffers.any((item) => item.id == offer.id),
          ).termsOf(
            fare: pay,
            driverBonus: offer.driverBonus,
            cashToCollect: cash,
          );

    pushSingle(
      context,
      ActiveRideTransition(
        AcceptRide(
          // X9: the offer and the trip keep their own ids. Until a backend
          // sends the trip id, the demo makes one per accepted occurrence.
          // A sample scheduled ride has no dispatch id.
          offerId: offer.id.isEmpty ? null : offer.id,
          tripId:
              tripId ??
              offer.tripId ??
              tripOccurrenceId(offer.id.isEmpty ? 'scheduled' : offer.id),
          dispatchRepository: _dispatch,
          riderName: offer.riderName.isEmpty ? tr.rider : offer.riderName,
          // driver-u133: no usable rating stays unknown ("New").
          riderRating: double.tryParse(offer.rating),
          riderTrips: offer.riderTrips,
          fare: terms.fare,
          paidByCash: offer.cash,
          paymentMethod: offer.paymentMethod,
          cashToCollect: terms.cashToCollect,
          driverBonus: terms.driverBonus,
          pickupPay: terms.pickupPay,
          riderFare: offer.riderFare,
          category: offer.category,
          matchedVia: matchedVia,
          waybillRepository: _waybills,
          sessionController: _driverSession,
          locationRepository: _driverLocationService,
          routeRepository: _roadRouteService,
          activeRideRepository: widget.activeRideRepository,
          pickupAddress: offer.pickup,
          pickupArea: offer.pickup.split(',').last.trim(),
          dropoffAddress: offer.dropoff,
          stopAddresses: [for (final stop in offer.stops) stop.address],
          stopPositions: [
            for (final stop in offer.stops) stop.point.toLatLng(),
          ],
          pickupPosition: offer.pickupPosition,
          dropoffPosition: offer.dropoffPosition,
          pickupKm: offer.pickupKm,
          bags: offer.bags,
          destinationModeActive: _destinationModeActive,
          destinationAddress: _destinationAddress,
          destinationPosition: _destinationPosition,
          scheduledPickupAt: scheduledPickupAt,
          scheduledRideId: scheduledRideId,
          bookedStart: bookedStart,
          bookedTime:
              offer.bookedTime ??
              (offer.reservation ? offer.pickupTime : null) ??
              (scheduledPickupAt == null ? null : zoneClock(scheduledPickupAt)),
        ),
      ),
    );

    _clearHomeOffersAfterFrame();
  }

  /// A trip began: Home's offers (deck, waiting trips, the Exclusive
  /// offer and its route) are done with. Also when the trip was matched
  /// from the full Radar list, not the deck (driver-u116).
  void _clearHomeOffersAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _rebuild(() {
        _outsideRadarOffer = null;
        _radarHomeOffers.clear();
        _pendingRadarHomeOffers.clear();
        _hasRideOffers = false;
        _mapPreviews.cancel();
        _camera.endPreview();
        _isDirectOfferRoutePreview = false;
        _directOfferRouteMarkers = {};
        _directOfferRoutePolylines = {};
      });
    });
  }

  /// Every Radar trip open right now, not only the ones on the deck.
  int _radarTripTotal() {
    final listed = _radarHomeOffers
        .where(
          (offer) =>
              _homeRadarStateFor(offer.id) !=
              _HomeRadarMatchState.claimedElsewhere,
        )
        .length;
    // driver-u134: the same dispatch trips the radar button and the Radar
    // list count; an admin direct assign is an Exclusive offer.
    return math.max(listed + _pendingRadarHomeOffers.length, _radarTripsOpen);
  }

  /// The front card of the deck: the one the radar's Accept takes.
  _HomeDirectOffer? _radarFrontOffer() {
    bool open(_HomeDirectOffer offer) =>
        _homeRadarStateFor(offer.id) == _HomeRadarMatchState.available &&
        !_radarOfferExpired.contains(offer.id);
    final chosen = _radarExpandedOfferId;
    for (final offer in _radarHomeOffers) {
      if (offer.id == chosen) {
        return open(offer) ? offer : null;
      }
    }
    for (final offer in _radarHomeOffers) {
      if (open(offer)) {
        return offer;
      }
    }
    return null;
  }

  /// The pickup pay [offer]'s card adds to its fare. [onRadar] when the
  /// card was a Radar card (it may have left the deck since).
  PickupPayQuote _pickupPayOf(_HomeDirectOffer offer, {bool? onRadar}) =>
      PickupPayCalculator.quote(
        category: offer.category,
        kind: PickupPayOfferKind.forHomeOffer(
          onRadar:
              onRadar ?? _radarHomeOffers.any((item) => item.id == offer.id),
          reservation: offer.reservation,
          assigned: offer.assigned,
          driverSigned: offer.driverSigned,
        ),
        leg: PickupLeg(km: offer.pickupKm, minutes: offer.pickupMinutes),
        serverPay: offer.serverPickupPay,
        serverTotal: offer.serverDriverTotal,
        currency: offer.driverBonus?.currency,
      );

  /// Radar offers on Home: a deck of sheets on the
  /// phone's bottom edge. The total
  /// count and the way to the full-screen list are on the island's
  /// middle (owner N1, live test 2026-10-26), not above the deck.
  Widget _buildRadarOffersTray() {
    final offers = List<_HomeDirectOffer>.unmodifiable(_radarHomeOffers);
    final taken = <String>{
      for (final offer in offers)
        if (_homeRadarStateFor(offer.id) ==
            _HomeRadarMatchState.claimedElsewhere)
          offer.id,
    };
    final blocked = _homeRadarMatchingOfferId;
    return RepaintBoundary(
      child: RadarOfferDeck(
        key: const ValueKey<String>('radar-home-deck'),
        ids: [for (final offer in offers) offer.id],
        taken: taken,
        locked: blocked != null,
        onFrontChanged: _onRadarDeckFront,
        cardFor: (id) {
          final offer = offers.firstWhere((item) => item.id == id);
          final state = _homeRadarStateFor(id);
          return RadarOfferCard(
            offer: _radarOfferView(offer),
            state: state == _HomeRadarMatchState.resolving
                ? _claimedHomeOffer?.id == id
                      ? RadarOfferCardState.matched
                      : RadarOfferCardState.matching
                : state == _HomeRadarMatchState.claimedElsewhere
                ? RadarOfferCardState.taken
                : _radarOfferExpired.contains(id)
                ? RadarOfferCardState.expired
                : RadarOfferCardState.available,
            onMatch: blocked != null && blocked != id
                ? null
                : () => _startHomeRadarMatch(offer),
            breathes: id == _radarExpandedOfferId,
            handle: id == _radarExpandedOfferId,
            closeKey: const ValueKey<String>('radar-offer-close'),
            // The × removes the offer; no touch while a Match is asked.
            onDismiss: blocked != null
                ? null
                : () => _closeRadarHomeOffer(offer),
          );
        },
      ),
    );
  }

  /// The Exclusive offer's sheet on Home: its bar accepts, its × skips.
  Widget _buildOutsideRadarOfferCard(
    _HomeDirectOffer offer, {
    required OfferClock clock,
  }) {
    final claiming = _HomeExclusive(this)._exclusiveClaiming;
    final reservation = offer.reservation && !offer.driverSigned;
    return ExclusiveRequestSheet(
      offer: _radarOfferView(offer),
      clock: clock,
      // G4 decision 4: the first tap locks Accept and says "Accepting…"
      // until the server's answer (or its check).
      claiming: claiming,
      onAccept: claiming || !_HomeExclusive(this)._exclusiveLive
          ? null
          : _acceptOutsideRadarOffer,
      // The × skips the offer, like a time out (Q16).
      onSkip: claiming ? null : _declineOutsideRadarOffer,
      reservation: reservation || offer.bookedTime != null,
      reservationTime: reservation ? offer.pickupTime : offer.bookedTime,
      // On the way to the destination (Q2), or trips toward the next
      // scheduled pickup.
      onYourWay:
          _offerOnYourWay(offer.dropoffPosition) ||
          (!offer.assigned && _HomeScheduled(this)._towardPickupTime != null),
      // A ride Movera assigned says so (Q29). G4-E7 (owner "Remove short
      // line explain"): no "why you got this trip" line on any other.
      lead: offer.assigned || offer.adminAssigned
          ? ExclusiveReasons.text(ExclusiveReasons.assigned)
          : ExclusiveRequestSheet.defaultLead,
    );
  }

  void _scheduleVisibleOffers() {
    if (!mounted || !_liveVisible || !_driverSession.availableForOffers) return;
    _cancelAllOfferTimers(preserveClaim: true);
    _directOfferTimer?.cancel();
    _offerSimulationTimer?.cancel();
    _radarOfferTwoTimer?.cancel();
    _radarOfferThreeTimer?.cancel();
    _expandedDirectOfferTimer?.cancel();
    _watchDispatchRadar();
    if (_claimedHomeOffer != null) {
      _openClaimedHomeOffer();
      return;
    }
    // Close to pickup (job L3, [ScheduledRideRules.exclusiveBeforeMinutes]
    // before its pickup time) the untaken reservation becomes an
    // Exclusive offer; it waits while other offers are on screen.
    // driver-r3-15: armed also while a Match claim is in flight.
    final untilExclusive = _HomeScheduled(this)._untilExclusiveStep();
    if (untilExclusive != null) {
      _reservationOfferTimer = Timer(untilExclusive, () {
        if (!mounted || !_isOnline) {
          return;
        }
        _soonReservationReady = true;
        _maybeShowSoonReservation();
      });
    }
    if (_homeRadarMatchingOfferId != null) {
      return;
    }

    // A live build: the server's offers only, as they come (the
    // listener above); the ones open now go up at once.
    if (LiveDriverServices.active) {
      final exclusive = _pendingAdminAssign;
      if (exclusive != null) {
        unawaited(_showOutsideRadarOffer(exclusive));
      }
      for (final offer in _latestDispatchOffers) {
        if (!offer.isExclusive && !offer.isReservation && offer.isNearby) {
          _showRadarHomeOffer(_homeOfferFromDispatch(offer));
        }
      }
      _HomeScheduled(this)._onRadarLive();
      return;
    }

    // Frontend demo only. Outside-Radar offers remain exclusive and
    // never enter the Trip Radar list.
    _directOfferTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted || !_isOnline) {
        return;
      }
      // After one was accepted, the cash Exclusive (R9).
      const cash = _DriverHomeState._expandedDirectOffer;
      // R13-9 demo: in Destination mode, the trip toward it.
      final toward = _destinationModeActive ? _destinationDemoExclusive : null;
      // Q16: an admin direct assign from dispatch comes first.
      _showOutsideRadarOffer(
        toward ??
            _pendingAdminAssign ??
            (_exclusiveDemoTaken && _HomeOfferRules(this)._offerAllowed(cash)
                ? cash
                : _DriverHomeState._veryCloseDirectOffer),
      );
    });

    // Radar offers start only after the exclusive outside-Radar offer
    // has had its own presentation window: its time to accept from
    // Dispatch, then 3 s apart.
    final radarFrom =
        const Duration(milliseconds: 3000) +
        _DriverHomeState._outsideOfferLifetime;
    _offerSimulationTimer = Timer(radarFrom, () {
      if (!mounted || !_isOnline) {
        return;
      }
      _showDispatchOfferAt(0);
    });

    _radarOfferTwoTimer = Timer(radarFrom + const Duration(seconds: 3), () {
      if (!mounted || !_isOnline) {
        return;
      }
      _showDispatchOfferAt(1);
    });

    _radarOfferThreeTimer = Timer(radarFrom + const Duration(seconds: 6), () {
      if (!mounted || !_isOnline) {
        return;
      }
      _showDispatchOfferAt(2);
    });

    // Keep a second outside-Radar example available later, but never
    // show it while Radar offers are active.
    _expandedDirectOfferTimer = Timer(const Duration(milliseconds: 50000), () {
      if (!mounted ||
          !_isOnline ||
          _radarHomeOffers.isNotEmpty ||
          _hasRideOffers) {
        return;
      }
      _showOutsideRadarOffer(_DriverHomeState._expandedDirectOffer);
    });

    // Radar is live: the smart gap may start the next scheduled ride,
    // and rides Movera assigns come in.
    _HomeScheduled(this)._onRadarLive();
  }
}
