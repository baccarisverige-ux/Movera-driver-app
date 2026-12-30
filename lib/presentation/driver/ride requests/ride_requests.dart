import 'package:movera/core/pull_up_end.dart';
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
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/overlays/trip_status_banner.dart';
import 'package:movera/presentation/driver/scheduled%20rides/save_kept_ride.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/widgets/offer_sheet_parts.dart';
import 'package:movera/widgets/movera_page_style.dart';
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
  // Owner 24 Dec: the approved Radar list, the look of the offer sheets.
  static const Color _green = Color(0xFF2F8F55);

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
    // Every Radar trip, each with its full details, up to the list limit
    // admin sets in Dispatch › Modes (`offers.radarApp.full`, §3.3).
    final limit = DriverOfferRules.current.radarApp.listLimit;
    return List<_RadarTrip>.unmodifiable(nearby.take(limit));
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
        type: _RadarMatchNoticeType.matching,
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
      case ClaimOutcome.success when result.kept:
        _resolveMatchKept(trip, saveKeptRide(result.offer).title);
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
            type: _RadarMatchNoticeType.error,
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
            type: _RadarMatchNoticeType.error,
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

  /// W1-14: won, and the server keeps the booked ride for later. It leaves
  /// the list for Scheduled rides, the banner says so, and no trip opens.
  void _resolveMatchKept(_RadarTrip trip, String words) {
    _matchNoticeTimer?.cancel();
    setState(() {
      _matchingOfferId = null;
      _offers.removeWhere((offer) => offer.id == trip.id);
      _offerStates.remove(trip.id);
      _matchNotice = _RadarMatchNotice(
        type: _RadarMatchNoticeType.success,
        title: words,
        message: tr.scheduledRides,
      );
    });
    _matchNoticeTimer = Timer(const Duration(milliseconds: 2800), () {
      if (mounted) setState(() => _matchNotice = null);
    });
  }

  void _resolveMatchWon(_RadarTrip trip) {
    _matchNoticeTimer?.cancel();

    // Keep the winning Radar frame intact until the active ride has mounted.
    // Clearing/removing the card underneath a long map transition caused a
    // visible disappear/reappear flash on iPhone Safari.
    setState(() {
      _matchingOfferId = trip.id;
      _matchNotice = _RadarMatchNotice(
        type: _RadarMatchNoticeType.success,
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
      // T21 / D-1: the one road. The trip goes into one saved-ride record
      // first, then opens the same way as every other road.
      final ride = tripScreenFor(
        PersistedActiveRide(
          // X9: the offer and the trip keep their own ids. Until a backend
          // sends the trip id, the demo makes one per accepted occurrence.
          tripId: rider.tripId ?? tripOccurrenceId(trip.id),
          stage: ActiveRideStage.headingToPickup,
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
          pickupAddress: trip.pickup,
          pickupArea: trip.pickup.split(',').last.trim(),
          dropoffAddress: trip.dropoff,
          stopAddresses: [for (final stop in rider.stops) stop.address],
          stopPoints: [for (final stop in rider.stops) stop.point],
          pickupLat: trip.pickupPosition.latitude,
          pickupLng: trip.pickupPosition.longitude,
          dropoffLat: trip.dropoffPosition.latitude,
          dropoffLng: trip.dropoffPosition.longitude,
          pickupKm: trip.pickupKm,
          // Job 3 / L13: a booked ride taken from the Radar list keeps its
          // "Booked ride" badge on the trip.
          bookedTime: trip.reservationTime ?? rider.badgeTime,
          destinationModeActive: widget.destinationModeActive,
          destinationAddress: widget.destinationAddress,
          destinationPoint: widget.destinationPosition == null
              ? null
              : GeoPointMaps.fromLatLng(widget.destinationPosition!),
        ),
        start: TripScreenStart.accepted,
        offerId: trip.id,
        dispatchRepository: _dispatch,
        sessionController: widget.sessionController,
        waybillRepository: widget.waybillRepository,
        locationRepository: widget.locationRepository,
        routeRepository: widget.routeRepository,
        activeRideRepository: widget.activeRideRepository,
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
              type: _RadarMatchNoticeType.error,
              title: tr.islandTakenByOther,
              message: tr.rrAnotherMatchedFirst,
            )
          : _RadarMatchNotice(
              type: _RadarMatchNoticeType.error,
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
    final openCount = offers
        .where(
          (offer) => _stateFor(offer.id) != _RadarOfferState.claimedElsewhere,
        )
        .length;

    // The Radar list is nothing but offer cards: no pull at its end.
    return PullUpEndGate(
      child: LayoutViewport(
        child: RideLetters(
          child: Material(
            color: MoveraTokens.of(context).surface,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  // White up to the phone's top edge: the header paints it.
                  top: false,
                  bottom: false,
                  child: Column(
                    children: [
                      _header(openCount),
                      if (widget.destinationModeActive)
                        _destinationModeBanner(),
                      if (widget.towardPickupTime case final time?)
                        _onYourWayBanner(
                          tr.rrTripsTowardPickup(time),
                          key: const ValueKey<String>('radar-schedule-filter'),
                        ),
                      Expanded(
                        child: offers.isEmpty
                            ? _emptyState()
                            // The offers stand directly on each other.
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
                    ],
                  ),
                ),
                if (_matchNotice != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: _buildMatchNotice(_matchNotice!),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Back, the live dot with tr.rrLive, Refresh (only when new trips are
  /// waiting) and the total count.
  Widget _header(int count) {
    final shown = _offers.map((trip) => trip.id).toSet();
    final fresh = _latestDispatchOffers
        .where((offer) => !shown.contains(offer.id) && _wouldShow(offer))
        .length;
    return Container(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        border: Border(
          bottom: BorderSide(
            color: MoveraTokens.of(context).headerLine,
            width: 4 / 3,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 48,
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 48,
                  child: IconButton(
                    tooltip: tr.back,
                    onPressed: _closeRides,
                    padding: const EdgeInsets.only(top: 9),
                    icon: SvgPicture.asset(
                      AppAssets.offerListBack,
                      width: 22,
                      height: 22,
                      // Dark mode G7: the picture's stroke #1B1C20 in light.
                      colorFilter: ColorFilter.mode(
                        MoveraTokens.of(context).text,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const _LivePulse(),
                        const SizedBox(width: 4),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tr.rrLive,
                              style: TextStyle(
                                color: MoveraTokens.of(context).text,
                                fontSize: 58 / 3,
                                height: 1.24,
                                fontWeight: FontWeight.w500,
                                letterSpacing: -.33,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 49 / 3, right: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              // Large text: the new trips go under the count.
              child: Align(
                heightFactor: 1,
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          tr.radarOffersCount(count),
                          key: const ValueKey<String>('radar-live-count'),
                          style: TextStyle(
                            color: MoveraTokens.of(context).offerText,
                            fontSize: 46 / 3,
                            height: 1.24,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -.21,
                          ),
                        ),
                      ),
                      if (_hasNewTripSignal) _newTrips(fresh),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "2 new": brings the waiting trips in. Drawn 29 high, 48 to touch.
  Widget _newTrips(int fresh) => Semantics(
    button: true,
    child: GestureDetector(
      key: const ValueKey<String>('radar-refresh-new'),
      behavior: HitTestBehavior.opaque,
      onTap: _refreshFromRadarSignal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            margin: const EdgeInsets.only(bottom: 4),
            constraints: const BoxConstraints(minHeight: 86 / 3),
            padding: const EdgeInsets.symmetric(
              horizontal: 32 / 3,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: MoveraTokens.of(context).offerGone,
              borderRadius: BorderRadius.circular(43 / 3),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/icons/solar/bold/refresh.svg',
                  width: 46 / 3,
                  height: 46 / 3,
                  excludeFromSemantics: true,
                  colorFilter: ColorFilter.mode(
                    MoveraTokens.of(context).radarNew,
                    BlendMode.srcIn,
                  ),
                ),
                const SizedBox(width: 14 / 3),
                Text(
                  fresh > 0 ? tr.rrFreshNew(fresh) : tr.rrNew,
                  style: TextStyle(
                    color: MoveraTokens.of(context).radarNew,
                    fontSize: 15,
                    height: 1.24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.21,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _destinationModeBanner() {
    final destination = widget.destinationAddress?.trim();
    final label = destination == null || destination.isEmpty
        ? tr.rrDestinationRoute
        : destination.split(',').first.trim();
    return _onYourWayBanner(
      tr.rrTripsToward(label),
      key: const ValueKey<String>('radar-destination-filter'),
    );
  }

  /// tr.onYourWay and what the trips head toward.
  Widget _onYourWayBanner(String text, {Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.fromLTRB(49 / 3, 10, 62 / 3, 10),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        border: Border(
          bottom: BorderSide(
            color: MoveraTokens.of(context).headerLine,
            width: 4 / 3,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16 / 3,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: OfferLook.dark,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              tr.onYourWay,
              style: const TextStyle(
                // White on the dark grey chip, both modes (as the offer tags).
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: MoveraTokens.of(context).text,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tripCard(_RadarTrip trip) {
    final state = _stateFor(trip.id);
    final claimed = state == _RadarOfferState.claimedElsewhere;
    final resolving = state == _RadarOfferState.resolving;
    // One Match at a time: while one is asked, no other Match and no ×
    // takes a touch.
    final asked = _matchingOfferId != null;
    final won =
        _matchingOfferId == trip.id &&
        _matchNotice?.type == _RadarMatchNoticeType.success;
    final card = RadarOfferCard(
      listed: true,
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
        bookedAt: trip.source.bookedAt,
        fareBoost: trip.source.fareBoostLabel,
        stops: trip.source.stops.length,
        riderTrips: trip.source.riderTrips,
        onYourWay: trip.followsDestination,
        priority: trip.source.isPriority,
        driverBonus: WaybillRecord.bonusLabel(trip.source.driverBonus),
        driverEarnings: trip.source.driverEarnings?.formatted,
        pickupPay: _pickupPayOf(trip),
      ),
      state: claimed
          ? RadarOfferCardState.taken
          : won
          ? RadarOfferCardState.matched
          : resolving
          ? RadarOfferCardState.matching
          : RadarOfferCardState.available,
      onMatch: claimed || asked ? null : () => _matchTrip(trip),
      onDismiss: claimed || asked ? null : () => _hide(trip),
    );
    // A trip that is gone says so, then fades out and the next moves up.
    return _LeavingTrip(key: ValueKey(trip.id), gone: claimed, child: card);
  }

  Widget _buildMatchNotice(_RadarMatchNotice notice) {
    final isMatching = notice.type == _RadarMatchNoticeType.matching;
    final isSuccess = notice.type == _RadarMatchNoticeType.success;
    final accent = isSuccess
        ? const Color(0xFF2FBE7B)
        : isMatching
        ? const Color(0xFFD99B24)
        : const Color(0xFFC75B62);

    return TripStatusBanner(
      key: const ValueKey<String>('radar-match-notice'),
      title: notice.title,
      subtitle: notice.message,
      accent: accent,
      busy: isMatching,
      leading: isMatching
          ? null
          : Icon(
              isSuccess ? Icons.check_rounded : Icons.person_off_outlined,
              color: accent,
              size: 22,
            ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.radar_rounded,
              color: MoveraTokens.of(context).offerText,
              size: 30,
            ),
            SizedBox(height: 12),
            Text(
              tr.rrScanningNearby,
              style: TextStyle(
                color: MoveraTokens.of(context).text,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 6),
            Text(
              tr.rrNewTripsAppear,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: MoveraTokens.of(context).offerText,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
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

enum _RadarMatchNoticeType { matching, success, error }

class _RadarMatchNotice {
  const _RadarMatchNotice({
    required this.type,
    required this.title,
    required this.message,
  });

  final _RadarMatchNoticeType type;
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

/// A trip of the list. Once [gone] its bar says "Not available" for a
/// moment; then it fades out and closes, so the next one moves up, before
/// the list drops it.
class _LeavingTrip extends StatefulWidget {
  const _LeavingTrip({super.key, required this.gone, required this.child});

  final bool gone;
  final Widget child;

  @override
  State<_LeavingTrip> createState() => _LeavingTripState();
}

class _LeavingTripState extends State<_LeavingTrip>
    with SingleTickerProviderStateMixin {
  /// 1.3 s the words, then 0.7 s on its way out.
  late final AnimationController _leave = AnimationController(
    vsync: this,
    // Reduced motion must not shorten this time.
    animationBehavior: AnimationBehavior.preserve,
    duration: const Duration(milliseconds: 2000),
  );
  late final Animation<double> _left = Tween<double>(begin: 1, end: 0).animate(
    CurvedAnimation(
      parent: _leave,
      curve: const Interval(.65, 1, curve: Curves.easeOutCubic),
    ),
  );

  @override
  void initState() {
    super.initState();
    if (widget.gone) _leave.forward();
  }

  @override
  void didUpdateWidget(_LeavingTrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.gone == oldWidget.gone) return;
    if (widget.gone) {
      _leave.forward(from: 0);
    } else {
      _leave.value = 0;
    }
  }

  @override
  void dispose() {
    _leave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _left,
    child: widget.child,
    builder: (context, child) {
      // Reduced motion: no sliding, it is simply gone at the end.
      final left = MediaQuery.disableAnimationsOf(context)
          ? (_leave.isCompleted ? 0.0 : 1.0)
          : _left.value;
      return ClipRect(
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: left,
          child: Opacity(opacity: left, child: child),
        ),
      );
    },
  );
}

/// A small green dot that waves softly: one ring grows and fades, again.
class _LivePulse extends StatefulWidget {
  const _LivePulse();

  @override
  State<_LivePulse> createState() => _LivePulseState();
}

class _LivePulseState extends State<_LivePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey<String>('radar-live-dot'),
      width: 20,
      height: 20,
      child: AnimatedBuilder(
        animation: _wave,
        builder: (context, _) {
          final k = _wave.value;
          final e = 1 - (1 - k) * (1 - k);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 7 + 12 * e,
                height: 7 + 12 * e,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _RideRequestsState._green.withValues(
                    alpha: 0.32 * (1 - k),
                  ),
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: _RideRequestsState._green,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
