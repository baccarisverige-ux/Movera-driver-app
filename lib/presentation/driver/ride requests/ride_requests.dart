import 'package:movera/core/dispatch/claim_lock.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/dispatch/trip_occurrence.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/geo/geo_point_maps.dart';
import 'package:movera/core/dispatch/demo_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/dispatch/pickup_pay.dart';
import 'package:movera/core/admin/pickup_pay_config.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/presentation/driver/ride%20requests/radar_list_offer.dart';
import 'package:movera/presentation/driver/ride%20requests/radar_list_parts.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/radar_offer_card.dart';
import 'package:movera/widgets/navigation_transition.dart';

/// Q17: the trips hidden with ×, each with the time it comes back. Home
/// keeps one, so a Live list closed and opened again still hides them
/// (driver-u159).
class RadarHiddenTrips {
  final Map<String, DateTime> _until = <String, DateTime>{};

  void hide(String id, Duration duration) =>
      _until[id] = DateTime.now().add(duration);

  void show(String id) => _until.remove(id);

  /// The trips still hidden, with the time each has left.
  Map<String, Duration> get left {
    final now = DateTime.now();
    _until.removeWhere((_, until) => !until.isAfter(now));
    return {for (final e in _until.entries) e.key: e.value.difference(now)};
  }
}

class RideRequests extends StatefulWidget {
  final ValueChanged<bool>? onCloseRides;
  final bool destinationModeActive;
  final String? destinationAddress;
  final LatLng? destinationPosition;
  final DriverSessionController? sessionController;
  final WaybillRepository? waybillRepository;
  final DriverLocationRepository? locationRepository;
  final RouteRepository? routeRepository;
  final DispatchRepository? dispatchRepository;
  final ActiveRideRepository? activeRideRepository;

  /// Trips this driver gets now: before an accepted scheduled ride only
  /// the ones that leave time for it and head toward its pickup (cash
  /// is always on since contract 0.18.185).
  final bool Function(RideOffer offer)? offerFilter;

  /// R13-9: Home's on-the-way filter in Destination mode; without it the
  /// offer's own flag.
  final bool Function(RideOffer offer)? followsDestination;

  /// That ride's pickup time, e.g. "07:40", while trips head toward it.
  final String? towardPickupTime;

  /// True while a Match is being sent or its won trip is opening: Home's
  /// Back then keeps Radar open, so the claim's answer is not lost.
  final ValueNotifier<bool>? claimPending;

  /// Where hidden trips are kept past this list; its own when null.
  final RadarHiddenTrips? hiddenTrips;

  const RideRequests({
    super.key,
    this.onCloseRides,
    this.destinationModeActive = false,
    this.destinationAddress,
    this.destinationPosition,
    this.sessionController,
    this.waybillRepository,
    this.locationRepository,
    this.routeRepository,
    this.dispatchRepository,
    this.activeRideRepository,
    this.offerFilter,
    this.followsDestination,
    this.towardPickupTime,
    this.claimPending,
    this.hiddenTrips,
  });

  @override
  State<RideRequests> createState() => _RideRequestsState();
}

class _RideRequestsState extends State<RideRequests> {
  Timer? _matchNoticeTimer;

  /// Opens the trip of a won Match. Its own timer: a banner for another
  /// trip must never cancel it (driver-89).
  Timer? _matchOpenTimer;
  late final DispatchRepository _dispatch;
  late final bool _ownsDispatch;
  StreamSubscription<List<RideOffer>>? _nearbySubscription;
  StreamSubscription<OfferWithdrawal>? _withdrawalSubscription;
  final Map<String, Timer> _claimedRemovalTimers = <String, Timer>{};
  final Map<String, _RadarOfferState> _offerStates =
      <String, _RadarOfferState>{};
  bool _hasNewTripSignal = false;
  bool _hasDispatchSnapshot = false;
  String? _matchingId;

  /// The trip whose Match is being sent (or whose won trip is opening).
  String? get _matchingOfferId => _matchingId;
  set _matchingOfferId(String? id) {
    _matchingId = id;
    widget.claimPending?.value = id != null;
  }

  _RadarMatchNotice? _matchNotice;
  List<RideOffer> _latestDispatchOffers = const <RideOffer>[];

  final List<_RadarTrip> _offers = <_RadarTrip>[];

  /// Why a trip is leaving the list.
  final Map<String, _RadarGone> _goneReasons = <String, _RadarGone>{};

  /// Trips the driver removed with ×.
  final Set<String> _dismissed = <String>{};

  /// Q17: a trip hidden with × comes back after the admin's minutes if it
  /// is still open in Radar. Hiding never counts against the driver.
  final Map<String, Timer> _comeBackTimers = <String, Timer>{};
  late final RadarHiddenTrips _hidden =
      widget.hiddenTrips ?? RadarHiddenTrips();

  void _hide(_RadarTrip trip) {
    // An admin radar group's trip: × is the driver's No (§3.1). It never
    // counts against the driver, like any Radar trip.
    if (trip.source.isRadarGroup) {
      unawaited(_dispatch.declineOffer(trip.id));
    }
    setState(() => _dismissed.add(trip.id));
    final after = DriverOfferRules.current.hiddenComesBackAfter;
    _hidden.hide(trip.id, after);
    _comeBackAfter(trip.id, after);
  }

  void _comeBackAfter(String id, Duration after) {
    _comeBackTimers.remove(id)?.cancel();
    _comeBackTimers[id] = Timer(after, () {
      _comeBackTimers.remove(id);
      _hidden.show(id);
      final open = _latestDispatchOffers.any((offer) => offer.id == id);
      if (!mounted || !open || _stateFor(id) != _RadarOfferState.available) {
        return;
      }
      setState(() => _dismissed.remove(id));
    });
  }

  List<_RadarTrip> get _visibleOffers {
    final nearby = _offers.where((offer) {
      if (!offer.isNearby || _dismissed.contains(offer.id)) {
        return false;
      }
      // An admin direct assign or dispatch's Exclusive offer is an
      // Exclusive offer, not a Radar trip.
      if (offer.source.isExclusive) {
        return false;
      }
      // Q2 (owner 2026-11-07): destination mode hides no trip; the ones
      // on the way carry the "On your way" badge.
      return widget.offerFilter?.call(offer.source) ?? true;
    }).toList()..sort((a, b) => a.pickupKm.compareTo(b.pickupKm));
    // Every Radar trip, each with its full details.
    return List<_RadarTrip>.unmodifiable(nearby);
  }

  /// A new dispatch offer Refresh would add as a card: the same rules as
  /// [_visibleOffers] (driver-u160).
  bool _wouldShow(RideOffer offer) =>
      offer.isNearby &&
      !offer.isExclusive &&
      !_dismissed.contains(offer.id) &&
      (widget.offerFilter?.call(offer) ?? true);

  bool _follows(RideOffer offer) =>
      widget.followsDestination?.call(offer) ?? offer.followsDestination;

  _RadarTrip _tripFromOffer(RideOffer offer) {
    return _RadarTrip(
      id: offer.id,
      category: offer.category,
      fare: offer.fareLabel,
      rating: offer.rating,
      pickupMinutes: offer.pickupMinutes,
      pickupKm: offer.pickupKm,
      tripMinutes: offer.tripMinutes,
      tripKm: offer.tripKm,
      pickup: offer.pickup,
      dropoff: offer.dropoff,
      pickupPosition: offer.pickupPosition.toLatLng(),
      dropoffPosition: offer.dropoffPosition.toLatLng(),
      isNearby: offer.isNearby,
      followsDestination: widget.destinationModeActive && _follows(offer),
      bags: offer.bags,
      payment: offer.payment,
      reservationTime: offer.reservationTime,
      source: offer,
    );
  }

  @override
  void initState() {
    super.initState();
    _ownsDispatch = widget.dispatchRepository == null;
    _dispatch = widget.dispatchRepository ?? DemoDispatchRepository();
    // Trips hidden before the list was last closed stay hidden (u159).
    for (final hidden in _hidden.left.entries) {
      _dismissed.add(hidden.key);
      _comeBackAfter(hidden.key, hidden.value);
    }
    _withdrawalSubscription = _dispatch.watchWithdrawals().listen(_onWithdrawn);
    _nearbySubscription = _dispatch.watchNearbyOffers().listen(
      _onDispatchOffers,
    );
  }

  /// Dispatch withdrew a trip: when another driver took it (a radar
  /// group's first Accept), it leaves with tr.islandTakenByOther.
  void _onWithdrawn(OfferWithdrawal gone) {
    if (!mounted) return;
    if (gone.reason == OfferGoneReason.his) {
      // Won by him: it leaves without a word, Home opens his trip.
      if (_stateFor(gone.offerId) == _RadarOfferState.available) {
        setState(() => _offers.removeWhere((o) => o.id == gone.offerId));
      }
      return;
    }
    if (gone.reason != OfferGoneReason.claimedElsewhere) return;
    for (final trip in _offers.toList()) {
      if (trip.id == gone.offerId &&
          _stateFor(trip.id) == _RadarOfferState.available) {
        final shown = _visibleOffers.any((offer) => offer.id == trip.id);
        _resolveMatchLost(trip, _RadarGone.lostOwnMatch, notice: shown);
      }
    }
  }

  @override
  void dispose() {
    widget.claimPending?.value = false;
    _nearbySubscription?.cancel();
    _withdrawalSubscription?.cancel();
    _matchNoticeTimer?.cancel();
    _matchOpenTimer?.cancel();
    for (final timer in _claimedRemovalTimers.values) {
      timer.cancel();
    }
    for (final timer in _comeBackTimers.values) {
      timer.cancel();
    }
    if (_ownsDispatch) {
      final dispatch = _dispatch;
      if (dispatch is DemoDispatchRepository) {
        dispatch.dispose();
      }
    }
    super.dispose();
  }

  void _onDispatchOffers(List<RideOffer> offers) {
    if (!mounted) {
      return;
    }
    _latestDispatchOffers = offers;

    // First emission is the stable snapshot. Later additions wait for Refresh.
    // Removals of still-available cards are remote claims from dispatch.
    if (!_hasDispatchSnapshot) {
      setState(() {
        _hasDispatchSnapshot = true;
        _offers
          ..clear()
          ..addAll(offers.map(_tripFromOffer));
      });
      return;
    }

    final displayedIds = _offers.map((trip) => trip.id).toSet();
    final incomingIds = offers.map((offer) => offer.id).toSet();
    final hasNew = offers.any(
      (offer) => !displayedIds.contains(offer.id) && _wouldShow(offer),
    );
    final disappeared = _offers.where((trip) {
      return !incomingIds.contains(trip.id) &&
          _stateFor(trip.id) == _RadarOfferState.available;
    }).toList();

    if (hasNew && !_hasNewTripSignal) {
      setState(() => _hasNewTripSignal = true);
    }
    for (final trip in disappeared) {
      _markClaimedElsewhere(trip);
    }
  }

  void _refreshFromRadarSignal() {
    if (!_hasNewTripSignal) {
      return;
    }

    setState(() {
      final lingering = _offers.where((trip) {
        final state = _stateFor(trip.id);
        return state == _RadarOfferState.claimedElsewhere ||
            state == _RadarOfferState.resolving;
      }).toList();
      final lingeringIds = lingering.map((trip) => trip.id).toSet();
      _offers
        ..clear()
        ..addAll(
          _latestDispatchOffers
              .map(_tripFromOffer)
              .where((trip) => !lingeringIds.contains(trip.id)),
        )
        ..addAll(lingering);
      _hasNewTripSignal = false;
    });
    _dispatch.refreshOffers();
  }

  void _closeRides() {
    // A Match already sent is answered first (its banner covers Back too).
    if (_matchingOfferId != null) {
      return;
    }
    final onClose = widget.onCloseRides;
    if (onClose != null) {
      onClose(_visibleOffers.isNotEmpty);
      return;
    }
    // Embedded Radar uses Home's callback. A standalone Radar route must
    // still offer a functional Back action rather than trapping navigation.
    final navigator = Navigator.maybeOf(context);
    if (navigator?.canPop() ?? false) {
      navigator!.pop();
    }
  }

  _RadarOfferState _stateFor(String id) =>
      _offerStates[id] ?? _RadarOfferState.available;

  bool _isOfferStillVisible(_RadarTrip trip) {
    return _offers.any((offer) {
      return offer.id == trip.id && offer.isNearby;
    });
  }

  void _matchTrip(_RadarTrip trip) {
    // driver-u118: an offline driver (the driving limit, Go offline)
    // claims nothing.
    final session = widget.sessionController;
    if ((session != null && !session.availableForOffers) ||
        !_isOfferStillVisible(trip) ||
        _stateFor(trip.id) != _RadarOfferState.available ||
        _matchingOfferId != null ||
        // Tapping machine fault 5: one ride at a time. A Match or Accept
        // sent from Home still waits for dispatch (a booked ride's Match,
        // an Exclusive Accept); the server would accept this one too and
        // the app would hold two trips. This Match waits like during its
        // own Match.
        ClaimLock.locked) {
      return;
    }

    // An earlier banner's clear must not take this Match's banner away.
    _matchNoticeTimer?.cancel();
    setState(() {
      _matchingOfferId = trip.id;
      _offerStates[trip.id] = _RadarOfferState.resolving;
      _matchNotice = _RadarMatchNotice(
        type: RadarListNoticeKind.matching,
        title: tr.rrMatchingTrip,
        message: tr.rrConfirmingRealTime,
      );
    });

    unawaited(_claimTrip(trip));
  }

  Future<void> _claimTrip(_RadarTrip trip) async {
    ClaimResult result;
    try {
      result = await _dispatch.claimOffer(trip.id);
    } catch (_) {
      result = const ClaimResult.networkError();
    }
    if (!mounted || _matchingOfferId != trip.id) {
      return;
    }
    // A reservation taken from Radar, won or lost, leaves Scheduled rides.
    if (trip.reservationTime != null &&
        result.outcome != ClaimOutcome.networkError) {
      ScheduledRideStore.take(trip.id);
    }

    switch (result.outcome) {
      case ClaimOutcome.success:
        _resolveMatchWon(trip);
      case ClaimOutcome.alreadyClaimed:
        _resolveMatchLost(trip, _RadarGone.lostOwnMatch);
      // J11 (v0.18.84): a cash trip he may not take while he owes Movera
      // over the limit: the banner says so, not "taken by another driver".
      case ClaimOutcome.unavailable when result.refusalText != null:
        _resolveMatchLost(trip, _RadarGone.unavailable);
        setState(
          () => _matchNotice = _RadarMatchNotice(
            type: RadarListNoticeKind.error,
            title: tr.islandNoLongerAvailable,
            message: result.refusalText!,
          ),
        );
      case ClaimOutcome.expired:
      case ClaimOutcome.unavailable:
        _resolveMatchLost(trip, _RadarGone.unavailable);
      case ClaimOutcome.networkError:
        // Nothing was decided; let the driver try again.
        _matchNoticeTimer?.cancel();
        setState(() {
          _matchingOfferId = null;
          _offerStates.remove(trip.id);
          _matchNotice = _RadarMatchNotice(
            type: RadarListNoticeKind.error,
            title: tr.rrCouldNotMatch,
            message: tr.rrConnectionInterrupted,
          );
        });
        // It covers Back and Refresh: it clears like the other banners
        // (driver-u161).
        _matchNoticeTimer = Timer(const Duration(milliseconds: 2800), () {
          if (mounted) {
            setState(() => _matchNotice = null);
          }
        });
    }
  }

  /// The pickup pay [trip]'s card adds to its fare, worked out now.
  PickupPayQuote _pickupPayOf(_RadarTrip trip) => PickupPayCalculator.quote(
    category: trip.category,
    kind: PickupPayOfferKind.forHomeOffer(
      onRadar: true,
      reservation: trip.reservationTime != null,
    ),
    leg: PickupLeg(km: trip.pickupKm, minutes: trip.pickupMinutes),
    serverPay: trip.source.pickupPay,
    // v0.18.89 §90: the server's one number for the card.
    serverTotal: trip.source.driverTotal,
    currency: trip.source.fare.currency,
  );

  void _resolveMatchWon(_RadarTrip trip) {
    _matchNoticeTimer?.cancel();

    // Keep the winning Radar frame intact until the active ride has mounted.
    // Clearing/removing the card underneath a long map transition caused a
    // visible disappear/reappear flash on iPhone Safari.
    setState(() {
      _matchingOfferId = trip.id;
      _matchNotice = _RadarMatchNotice(
        type: RadarListNoticeKind.success,
        title: tr.islandMatched,
        message: tr.rrAssignedOpening,
      );
    });

    _matchOpenTimer?.cancel();
    _matchOpenTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) {
        return;
      }
      final navigator = Navigator.of(context);
      final rider = trip.source;
      // The driver's own money, as the card showed it, pickup pay in it
      // (driver-12, owner decision 2026-10-26); a cash rider hands over
      // their own fare.
      final paidByCash = RadarOfferView.isCash(trip.payment);
      final terms = _pickupPayOf(trip).termsOf(
        fare: trip.driverPay,
        driverBonus: rider.driverBonus,
        cashToCollect: paidByCash ? rider.riderCashLabel : null,
      );
      final ride = AcceptRide(
        // X9: the offer and the trip keep their own ids. Until a backend
        // sends the trip id, the demo makes one per accepted occurrence.
        offerId: trip.id,
        tripId: rider.tripId ?? tripOccurrenceId(trip.id),
        dispatchRepository: _dispatch,
        riderName: rider.riderName.isEmpty ? tr.rider : rider.riderName,
        // G4 decision 3: no made-up 4.9; an unknown rating stays unknown.
        riderRating: double.tryParse(rider.rating),
        riderTrips: rider.riderTrips,
        fare: terms.fare,
        paidByCash: paidByCash,
        // Fable review 2026-12-14: the server's wire paymentMethod.
        paymentMethod: rider.paymentMethod,
        cashToCollect: terms.cashToCollect,
        driverBonus: terms.driverBonus,
        pickupPay: terms.pickupPay,
        riderFare: rider.riderFareLabel,
        category: trip.category,
        matchedVia: 'Movera Radar',
        sessionController: widget.sessionController,
        waybillRepository: widget.waybillRepository,
        locationRepository: widget.locationRepository,
        routeRepository: widget.routeRepository,
        activeRideRepository: widget.activeRideRepository,
        pickupAddress: trip.pickup,
        pickupArea: trip.pickup.split(',').last.trim(),
        dropoffAddress: trip.dropoff,
        stopAddresses: [for (final stop in rider.stops) stop.address],
        stopPositions: [for (final stop in rider.stops) stop.point.toLatLng()],
        pickupPosition: trip.pickupPosition,
        dropoffPosition: trip.dropoffPosition,
        pickupKm: trip.pickupKm,
        // Job 3 / L13: a booked ride taken from the Radar list keeps its
        // "Booked ride" badge on the trip.
        bookedTime: trip.reservationTime ?? rider.badgeTime,
        destinationModeActive: widget.destinationModeActive,
        destinationAddress: widget.destinationAddress,
        destinationPosition: widget.destinationPosition,
      );

      navigator.push(ActiveRideTransition(ride));

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _matchingOfferId = null;
          _offers.removeWhere((offer) => offer.id == trip.id);
          _offerStates.remove(trip.id);
          _matchNotice = null;
        });
      });
    });
  }

  void _resolveMatchLost(
    _RadarTrip trip,
    _RadarGone reason, {
    bool notice = true,
  }) {
    // The card fades out; a short banner says why, since this driver
    // tapped Match (or another driver of its radar group took it). While
    // this driver's Match of another trip is with dispatch or opening its
    // won trip, that Match keeps the banner (driver-89).
    final otherMatch = _matchingOfferId != null && _matchingOfferId != trip.id;
    if (!notice || otherMatch) {
      setState(() {
        _offerStates[trip.id] = _RadarOfferState.claimedElsewhere;
        _goneReasons[trip.id] = reason;
      });
      _scheduleClaimedRemoval(trip.id);
      return;
    }
    _matchNoticeTimer?.cancel();
    setState(() {
      if (_matchingOfferId == trip.id) {
        _matchingOfferId = null;
      }
      _offerStates[trip.id] = _RadarOfferState.claimedElsewhere;
      _goneReasons[trip.id] = reason;
      _matchNotice = reason == _RadarGone.lostOwnMatch
          ? _RadarMatchNotice(
              type: RadarListNoticeKind.error,
              title: tr.islandTakenByOther,
              message: tr.rrAnotherMatchedFirst,
            )
          : _RadarMatchNotice(
              type: RadarListNoticeKind.error,
              title: tr.islandNoLongerAvailable,
              message: tr.rrNoLongerOnRadar,
            );
    });
    _matchNoticeTimer = Timer(const Duration(milliseconds: 2800), () {
      if (mounted) {
        setState(() => _matchNotice = null);
      }
    });

    _scheduleClaimedRemoval(trip.id);
  }

  /// A trip gone from Radar without a claim of ours. The reason is not
  /// known here (rider cancelled, expired, taken elsewhere…).
  void _markClaimedElsewhere(_RadarTrip trip) {
    if (!_isOfferStillVisible(trip) ||
        _stateFor(trip.id) != _RadarOfferState.available) {
      return;
    }

    setState(() {
      _offerStates[trip.id] = _RadarOfferState.claimedElsewhere;
      _goneReasons[trip.id] = _RadarGone.unavailable;
    });

    _scheduleClaimedRemoval(trip.id);
  }

  void _scheduleClaimedRemoval(String id) {
    _claimedRemovalTimers.remove(id)?.cancel();
    _claimedRemovalTimers[id] = Timer(const Duration(milliseconds: 2800), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _offers.removeWhere((offer) => offer.id == id);
        _offerStates.remove(id);
        _goneReasons.remove(id);
      });
      _claimedRemovalTimers.remove(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final offers = _visibleOffers;
    return LayoutViewport(
      child: Material(
        color: MoveraPageColors.body,
        child: DefaultTextStyle.merge(
          style: MoveraPageText.style(15),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Bottom up: the header is painted last, over the list.
              Column(
                verticalDirection: VerticalDirection.up,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: offers.isEmpty
                          ? const RadarListEmpty()
                          : ListView.builder(
                              padding: EdgeInsets.only(
                                bottom: MediaQuery.paddingOf(context).bottom,
                              ),
                              physics: const ClampingScrollPhysics(),
                              itemCount: offers.length,
                              itemBuilder: (context, index) =>
                                  _tripCard(offers[index]),
                            ),
                    ),
                  ),
                  _header(offers),
                ],
              ),
              if (_matchNotice case final notice?)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: RadarListNotice(
                    key: const ValueKey<String>('radar-match-notice'),
                    kind: notice.type,
                    title: notice.title,
                    message: notice.message,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Back, the live dot with tr.rrLive, the number of open offers, Refresh
  /// (only when new trips are waiting) and what the trips head toward.
  Widget _header(List<_RadarTrip> offers) {
    final openCount = offers
        .where(
          (offer) => _stateFor(offer.id) != _RadarOfferState.claimedElsewhere,
        )
        .length;
    final shown = _offers.map((trip) => trip.id).toSet();
    final fresh = _latestDispatchOffers
        .where((offer) => !shown.contains(offer.id) && _wouldShow(offer))
        .length;
    final destination = widget.destinationAddress?.trim() ?? '';
    return RadarListHeader(
      count: openCount,
      onBack: _closeRides,
      fresh: !_hasNewTripSignal
          ? null
          : fresh > 0
          ? tr.rrFreshNew(fresh)
          : tr.rrNew,
      onRefresh: _refreshFromRadarSignal,
      banners: [
        if (widget.destinationModeActive)
          RadarListWay(
            tr.rrTripsToward(
              destination.isEmpty
                  ? tr.rrDestinationRoute
                  : destination.split(',').first.trim(),
            ),
            key: const ValueKey<String>('radar-destination-filter'),
          ),
        if (widget.towardPickupTime case final time?)
          RadarListWay(
            tr.rrTripsTowardPickup(time),
            key: const ValueKey<String>('radar-schedule-filter'),
          ),
      ],
    );
  }

  Widget _tripCard(_RadarTrip trip) => RadarListLeaving(
    key: ValueKey(trip.id),
    gone: _stateFor(trip.id) == _RadarOfferState.claimedElsewhere,
    child: ValueListenableBuilder<bool>(
      valueListenable: ClaimLock.listenable,
      builder: (context, locked, _) => _offerSheet(trip, locked: locked),
    ),
  );

  /// One Match at a time (owner 24 Dec): while one is asked, here or on
  /// Home ([locked]), every other Match and the × take no touch.
  Widget _offerSheet(_RadarTrip trip, {required bool locked}) {
    final state = _stateFor(trip.id);
    final available = state == _RadarOfferState.available;
    final free = available && !locked && _matchingOfferId == null;
    return RadarListOffer(
      offer: RadarOfferView(
        id: trip.id,
        category: trip.category,
        payment: trip.payment,
        rating: trip.rating,
        fare: trip.fare,
        pickupMinutes: trip.pickupMinutes,
        pickupKm: trip.pickupKm,
        tripMinutes: trip.tripMinutes,
        tripKm: trip.tripKm,
        pickup: trip.pickup,
        dropoff: trip.dropoff,
        bags: trip.bags,
        reservationTime: trip.reservationTime ?? trip.source.bookedTime,
        fareBoost: trip.source.fareBoostLabel,
        stops: trip.source.stops.length,
        riderTrips: trip.source.riderTrips,
        onYourWay: trip.followsDestination,
        priority: trip.source.isPriority,
        driverBonus: WaybillRecord.bonusLabel(trip.source.driverBonus),
        driverEarnings: trip.source.driverEarnings?.formatted,
        pickupPay: _pickupPayOf(trip),
      ),
      onDismiss: free ? () => _hide(trip) : null,
      matchBar: RadarListMatchBar(
        key: ValueKey<String>('radar-match-${trip.id}'),
        state: state == _RadarOfferState.claimedElsewhere
            ? RadarListMatch.gone
            : state == _RadarOfferState.resolving
            ? RadarListMatch.matching
            : RadarListMatch.open,
        onTap: free ? () => _matchTrip(trip) : null,
      ),
    );
  }
}

/// Why a Radar trip is leaving the list.
enum _RadarGone {
  /// This driver tapped Match and another driver won.
  lostOwnMatch,

  /// Expired, cancelled by the rider or gone from Radar for another reason.
  unavailable,
}

enum _RadarOfferState { available, resolving, claimedElsewhere }

class _RadarMatchNotice {
  const _RadarMatchNotice({
    required this.type,
    required this.title,
    required this.message,
  });

  final RadarListNoticeKind type;
  final String title;
  final String message;
}

class _RadarTrip {
  const _RadarTrip({
    required this.id,
    required this.category,
    required this.fare,
    required this.rating,
    required this.pickupMinutes,
    required this.pickupKm,
    required this.tripMinutes,
    required this.tripKm,
    required this.pickup,
    required this.dropoff,
    required this.pickupPosition,
    required this.dropoffPosition,
    required this.isNearby,
    this.followsDestination = false,
    this.bags = 0,
    this.payment = 'Card',
    this.reservationTime,
    required this.source,
  });

  /// The dispatch offer: rider, stops and fare boost come from it.
  final RideOffer source;

  /// The driver's own money for the trip, the number the card shows
  /// ([OfferCardDetails.fare] of [fare] with the offer's bonus and server
  /// earnings): never the rider's [fare] (owner decision 2026-10-26).
  String get driverPay => DriverOfferRules.current.card.fare(
    fare,
    bonus: WaybillRecord.bonusLabel(source.driverBonus),
    earnings: source.driverEarnings?.formatted,
  );

  final int bags;
  final String payment;

  /// A reservation close to pickup: its pickup time.
  final String? reservationTime;

  final String id;
  final String category;

  /// The rider's fare label as dispatch sent it; the driver sees
  /// [driverPay] instead.
  final String fare;
  final String rating;
  final int pickupMinutes;
  final double pickupKm;
  final int tripMinutes;
  final double tripKm;
  final String pickup;
  final String dropoff;
  final LatLng pickupPosition;
  final LatLng dropoffPosition;
  final bool isNearby;
  final bool followsDestination;
}
