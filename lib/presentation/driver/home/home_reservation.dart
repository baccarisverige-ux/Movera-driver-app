part of 'home.dart';

// The reservation request on Home (notes R11–R26). It first sits in every
// driver's Scheduled rides; untaken after a demo delay it is also sent to
// Home, where its sheet rises over the dock with its details while Radar is
// live, over the darkened map without a route. The blue Match bar is its
// Accept; the × only hides it. Close to pickup it becomes an Exclusive offer
// and a Radar trip.
// Every take goes through dispatch, which gives it to the first claim.
// The demo timings are in [ReservationDemoTimings].

/// Where the Home reservation stands. One object on the state, so the
/// popup's fields stay together.
class _HomeReservationState {
  /// Sent to Home and not hidden: it rises while Radar is live.
  ReservationRequestPreview? request;

  /// The requests sent to Home this round, in order. One shows at a time;
  /// after Accept or × the next one rises.
  List<ReservationRequestPreview> round = const <ReservationRequestPreview>[];

  /// The place of [request] among those shown, for its picture.
  int order = 0;

  /// The server's version of [request] shown (live).
  int? version;

  /// Hidden (×) or answered this round: it does not rise again.
  final Set<String> passed = <String>{};

  /// A round was sent to Home; × does not bring it back.
  bool sent = false;

  /// The island said "New reservation" for this round.
  bool announced = false;

  /// The sheet is (nearly) up: Match accepts, the island says when.
  bool raised = false;

  /// The reservation whose route the Home map shows.
  String? routeId;

  /// Seen taken (not open in Scheduled rides). Open again later means the
  /// driver cancelled it and it went back out (R24).
  final Set<String> seenTaken = <String>{};

  /// The reservation whose claim is with dispatch right now.
  String? claimingId;

  /// Won through its Exclusive offer: Accept may open the ride.
  String? wonId;

  /// Lets the Radar trips that waited behind the sheet come in, or the
  /// next request rise.
  Timer? release;

  /// Owner 24 Dec 12:29: "on this reservation you don't need to put any
  /// route": the darkened Home map alone. The route stays built.
  static bool showsRoute = false;

  /// The route on the map fades in once the sheet is up and out before
  /// it goes down.
  final RouteFade fade = RouteFade();
}

extension _HomeReservation on _DriverHomeState {
  /// The requests sent to the Home popup, in order: the server's own on a
  /// live build, else admin's of the demo.
  List<ReservationRequestPreview> get _homeRequests => LiveDriverServices.active
      ? ScheduledRideStore.homePopups()
      : _adminHomeConfig.scheduledRides.homeRequests;

  /// The first of them: the one whose Exclusive step Home runs. None on a
  /// live build: there the server sends the Exclusive offer itself.
  ReservationRequestPreview? get _homeRequest =>
      LiveDriverServices.active || _homeRequests.isEmpty
      ? null
      : _homeRequests.first;

  ReservationRequestPreview? _homeRequestById(String id) {
    for (final request in _homeRequests) {
      if (request.id.isNotEmpty && request.id == id) {
        return request;
      }
    }
    return null;
  }

  /// Sends the open reservations to Home once they have waited in
  /// Scheduled rides for [ReservationDemoTimings.homePopupAfter] (job L2):
  /// all of them, or [only] the ones that went back out.
  void _scheduleReservationPopup([List<ReservationRequestPreview>? only]) {
    final requests = only ?? _homeRequests;
    // A live build has no demo reservations to send.
    if (!DriverRuntimeConfig.current.reservationPopup ||
        LiveDriverServices.active ||
        !_adminHomeConfig.scheduledRides.hasOpenRequests ||
        requests.isEmpty ||
        _reservation.sent) {
      return;
    }
    _reservationPopupTimer?.cancel();
    _reservationPopupTimer = Timer(ReservationDemoTimings.homePopupAfter, () {
      if (!mounted || _reservation.sent) {
        return;
      }
      // Taken in the meantime, here or by another driver: nothing to send.
      // Close to pickup it is an Exclusive offer, no longer the popup.
      final round = [
        for (final request in requests)
          if (_waitsForHome(request)) request,
      ];
      if (round.isEmpty) {
        return;
      }
      _rebuild(() {
        _reservation
          ..sent = true
          ..round = round
          ..order = 0
          ..request = round.first;
        _reservation.passed.clear();
      });
    });
  }

  /// [request] can still rise on Home.
  bool _waitsForHome(ReservationRequestPreview request) =>
      ScheduledRideStore.isOpen(request.id) &&
      DriverCategoryChoice.takes(request.category) &&
      !_HomeScheduled(this)._exclusiveStepReached(request.id);

  /// The next request of this round still waiting, or null.
  ReservationRequestPreview? _nextHomeRequest() {
    for (final request in _reservation.round) {
      if (!_reservation.passed.contains(request.id) && _waitsForHome(request)) {
        return request;
      }
    }
    return null;
  }

  /// The reservation is up on Home right now: only while Radar is live
  /// (R13), the Home sheet closed and nothing else in the dock's place.
  /// It stays up while another screen covers Home, so Back from the
  /// full route returns to it.
  bool get _reservationUp {
    final request = _reservation.request;
    return request != null &&
        _recoveryResolved &&
        _driverSession.availableForOffers &&
        !RideCheckGate.open &&
        // Only a category this driver drives (Q27).
        DriverCategoryChoice.takes(request.category) &&
        _outsideRadarOffer == null &&
        _radarHomeOffers.isEmpty &&
        !showRideRequests &&
        !hideMainPanel &&
        !_HomeMapSheet(this)._homeSheetInactive &&
        _mainPanelPosition <= 0.04 &&
        ScheduledRideStore.isOpen(request.id) &&
        !_HomeReservationLive(this)._searchStarted(request) &&
        // driver-r5-45: not while Scheduled rides claims it.
        (!ScheduledRideStore.claimPending(request.id) ||
            _reservation.claimingId == request.id);
  }

  /// Risen: Match accepts and the island shows the pickup time,
  /// from the moment the sheet is nearly up.
  bool get _reservationOnDock => _reservation.raised && _reservationUp;

  /// The sheet over the dock. Only the sheet takes touches: the map
  /// above stays free to move.
  Widget _reservationLayer() {
    final viewport = MediaQuery.sizeOf(context);
    final claiming = _reservation.claimingId != null;
    return Positioned(
      key: const ValueKey<String>('home-reservation-slot'),
      left: 0,
      right: 0,
      bottom: 0,
      child: ValueListenableBuilder<double>(
        valueListenable: _panelSlidePosition,
        builder: (context, _, __) => _HomeOfferRoute(this)._measureOfferCard(
          HomeReservationSheet(
            request: _reservation.request,
            visible: _reservationUp,
            order: _reservation.order,
            clock: ScheduledClock.instance.now,
            claiming: claiming,
            onAccept: claiming
                ? null
                : () => unawaited(_acceptHomeReservation()),
            // Leaves the top island and some map above the sheet.
            maxHeight: math.max(240.0, viewport.height - _homeTop - 72),
            onDecline: claiming ? null : _hideHomeReservation,
            onShown: _onReservationRising,
            onSettled: _onReservationSettled,
            onLeaving: _fadeReservationRoute,
            onHidden: () {
              if (!mounted) {
                return;
              }
              if (_reservation.raised) {
                _rebuild(() => _reservation.raised = false);
              }
              _hideReservationRoute();
            },
          ),
          (height) =>
              _HomeOfferRoute(this)._offerCardMeasured(reservation: height),
        ),
      ),
    );
  }

  /// The sheet is nearly up: Match accepts and the Home map
  /// darkens; once per round it is noted.
  void _onReservationRising() {
    if (!mounted) {
      return;
    }
    _rebuild(() => _reservation.raised = true);
    if (_reservation.announced) {
      return;
    }
    _reservation.announced = true;
    // The sheet itself says "New reservation" (wres9: no island).
    // And it is in Notifications (Q31, N1).
    if (_reservation.request case final request?) {
      final feed = DriverNotificationFeed.instance;
      feed.add(
        DriverNotices.newScheduledRide(
          at: feed.now,
          day: request.pickupDay,
          time: request.pickupTime,
          fare: request.fareLabel,
        ),
        popup: false,
      );
    }
  }

  /// The Home map behind the sheet, darkened (wres9). The sheet alone takes
  /// touches, as before.
  Widget _reservationDim() => IgnorePointer(
    child: AnimatedOpacity(
      key: const ValueKey<String>('home-reservation-dim'),
      opacity: _reservationOnDock ? 1 : 0,
      duration: _reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 280),
      child: const ColoredBox(
        color: Color(0x99000000),
        child: SizedBox.expand(),
      ),
    ),
  );

  /// The top island: away while the sheet is up (wres9), but for a message
  /// the sheet does not say itself, as "No connection".
  Widget _islandOver(Widget island) {
    final message = _islandMessage;
    final away =
        _reservationOnDock &&
        (message == null ||
            message.title == HomeIslandNotices.reservationMatching.title);
    return IgnorePointer(
      ignoring: away,
      child: ExcludeSemantics(
        excluding: away,
        child: AnimatedOpacity(
          key: const ValueKey<String>('home-island-away'),
          opacity: away ? 0 : 1,
          duration: _reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 200),
          child: island,
        ),
      ),
    );
  }

  /// The sheet has settled: the route fades in on the Home map.
  void _onReservationSettled() {
    if (!mounted || !_HomeReservationState.showsRoute) {
      return;
    }
    if (_reservation.request case final request?) {
      unawaited(_showReservationRoute(request));
    }
  }

  /// The reservation's route is the one on the map (no Radar or
  /// Exclusive offer took it over).
  bool get _reservationRouteOnMap =>
      _reservation.routeId != null &&
      _outsideRadarOffer == null &&
      _radarHomeOffers.isEmpty;

  /// The map's [markers] with the reservation route's pins at the
  /// fade's opacity.
  Set<Marker> _fadedPins(Set<Marker> markers) =>
      _reservation.fade.value >= 1 || !_reservationRouteOnMap
      ? markers
      : _reservation.fade.markers(markers, {
          for (final m in _directOfferRouteMarkers) m.markerId,
        });

  /// The map's [lines] with the reservation route's at the fade's
  /// opacity.
  Set<Polyline> _fadedLines(Set<Polyline> lines) =>
      _reservation.fade.value >= 1 || !_reservationRouteOnMap
      ? lines
      : _reservation.fade.polylines(lines, {
          for (final p in _directOfferRoutePolylines) p.polylineId,
        });

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  /// The sheet is going: the route fades out first.
  void _fadeReservationRoute() {
    if (!mounted || !_reservationRouteOnMap) {
      return;
    }
    if (_reduceMotion) {
      _hideReservationRoute();
      return;
    }
    _reservation.fade.fadeTo(0, HomeReservationSheet.routeFadeOut, () {
      if (mounted) {
        _rebuild(() {});
      }
    });
  }

  /// The Home map shows [request]'s route, pickup → drop-off (no drive
  /// to the pickup), fitted above the sheet; the pins show the pickup
  /// time and the expected drop-off time, a circle marks each stop.
  Future<void> _showReservationRoute(ReservationRequestPreview request) {
    final pickup = request.pickup.toLatLng();
    final dropoff = request.dropoff.toLatLng();
    // On the zone's clock, as the pickup time is.
    final arrival = switch (request.scheduledAt) {
      final at? => zoneClock(at.add(Duration(minutes: request.tripMinutes))),
      null => request.arrivalTime,
    };
    _reservation.routeId = request.id;
    final fade = _reservation.fade;
    // Drawn from nothing, fading in once its pins are ready.
    if (!_reduceMotion) {
      fade.set(0);
    }
    return _HomeMapSheet(this)._previewTripRoute(
      pickup,
      dropoff,
      () async {
        final pins = await _HomeOfferRoute(this)._routePins(
          pickup,
          dropoff,
          request.pickupTime,
          arrival,
          stops: [for (final stop in request.stops) stop.point.toLatLng()],
        );
        if (mounted && fade.value < 1 && !fade.running) {
          fade.fadeTo(1, const Duration(milliseconds: 280), () {
            if (mounted) {
              _rebuild(() {});
            }
          });
        }
        return pins;
      },
      labels: (request.pickupTime, arrival),
      stops: [for (final stop in request.stops) stop.point.toLatLng()],
      road: _HomeReservationLive(this)._keepBookedRoad(request),
    );
  }

  /// The request ended or went down: the map is normal Home again.
  void _hideReservationRoute() {
    _reservation.fade.set(1);
    if (_reservation.routeId == null) {
      return;
    }
    _reservation.routeId = null;
    // A Radar or Exclusive offer that took the map over keeps it.
    if (_outsideRadarOffer != null || _radarHomeOffers.isNotEmpty) {
      return;
    }
    _rebuild(() {
      _mapPreviews.cancel();
      _camera.endPreview();
      _isDirectOfferRoutePreview = false;
      _directOfferRouteMarkers = {};
      _directOfferRoutePolylines = {};
    });
  }

  /// Asks dispatch for reservation [id]; the server gives it to one
  /// driver (R25). A failed call decides nothing.
  Future<ClaimResult> _claimReservation(String id) async {
    _rebuild(() => _reservation.claimingId = id);
    // driver-r5-45: Scheduled rides shows it as Matching meanwhile.
    final listed = ScheduledRideStore.beginClaim(id);
    IslandMessages.show(HomeIslandNotices.reservationMatching.forRide(id));
    ClaimResult result;
    try {
      result = await _dispatch.claimOffer(id);
    } catch (_) {
      result = const ClaimResult.networkError();
    }
    if (listed) {
      ScheduledRideStore.endClaim(id);
    }
    if (mounted) {
      _rebuild(() => _reservation.claimingId = null);
      // Runs after the caller: a reservation won inside its Exclusive
      // window has its trip on screen by then, which keeps the late
      // scheduled ride back.
      _HomeScheduled(this)._afterClaimResolved();
    }
    if (result.outcome == ClaimOutcome.networkError) {
      IslandMessages.show(
        HomeIslandNotices.reservationNoConnection.forRide(id),
      );
    } else if (!result.isSuccess) {
      // Another driver was first: it leaves Scheduled rides too.
      ScheduledRideStore.take(id);
      IslandMessages.show(HomeIslandNotices.reservationUnavailable.forRide(id));
    }
    return result;
  }

  /// The Match bar: won, the reservation is only saved to Scheduled
  /// rides › Accepted; it becomes the trip at its time ("Leave now" by
  /// the real clock), never right after Accept. Lost, it is gone. Either
  /// way the sheet goes down and the next request, if any, rises.
  Future<void> _acceptHomeReservation() async {
    final request = _reservation.request;
    if (request == null ||
        _reservation.claimingId != null ||
        ScheduledRideStore.claimPending(request.id) ||
        !_reservationOnDock) {
      return;
    }
    if (LiveDriverServices.instance?.reservations case final live?) {
      return _HomeReservationLive(this)._matchBookedRide(live, request);
    }
    final result = await _claimReservation(request.id);
    if (!mounted || result.outcome == ClaimOutcome.networkError) {
      // Nothing was decided; the driver can tap Match again.
      return;
    }
    if (result.isSuccess) {
      ScheduledRideStore.take(
        request.id,
        upcoming: true,
        // BQ-F1: the claim's Offer.driverTotal, when the server sent one.
        driverTotal: result.offer?.driverTotal,
      );
      IslandMessages.show(
        HomeIslandNotices.reservationAcceptedAt(
          request.pickupTime,
        ).forRide(request.id),
      );
    }
    _closeHomeReservation();
  }

  /// The ×: the sheet goes back down; the reservation only leaves Home
  /// and stays open in Scheduled rides (R20).
  void _hideHomeReservation() {
    if (_reservation.claimingId != null) {
      return;
    }
    if (LiveDriverServices.active) {
      return _HomeReservationLive(this)._closeBookedPopup(answered: true);
    }
    _closeHomeReservation();
  }

  void _closeHomeReservation() {
    if (!mounted) {
      return;
    }
    final shown = _reservation.request;
    _rebuild(() {
      _reservation.request = null;
      _reservation.raised = false;
      if (shown != null) {
        _reservation.passed.add(shown.id);
      }
    });
    if (shown == null) {
      return;
    }
    // Once it is down the next request rises; with none left, Radar
    // trips that waited behind it come in.
    _reservation.release?.cancel();
    _reservation.release = Timer(
      HomeReservationSheet.leaveDuration + const Duration(milliseconds: 50),
      () {
        if (!mounted) {
          return;
        }
        final next = _nextHomeRequest();
        if (next != null) {
          _rebuild(() {
            _reservation
              ..request = next
              ..order = _reservation.order + 1;
          });
          return;
        }
        _HomeOfferRadar(this)._releasePendingRadarOffers();
      },
    );
  }

  /// Scheduled rides changed. Taken there while on Home, it goes; open
  /// again after this driver cancelled it, it is sent to Home again.
  void _onScheduledRequestsChanged() {
    // A live build follows the server's list ([_bookedRidesChanged]).
    if (LiveDriverServices.active) return _rebuild(() {});
    final back = <ReservationRequestPreview>[];
    for (final request in _homeRequests) {
      if (!ScheduledRideStore.isOpen(request.id)) {
        _reservation.seenTaken.add(request.id);
        if (_reservation.request?.id == request.id &&
            _reservation.claimingId == null) {
          _closeHomeReservation();
        }
      } else if (_reservation.seenTaken.remove(request.id)) {
        back.add(request);
      }
    }
    if (back.isNotEmpty) {
      _reservation
        ..sent = false
        ..announced = false
        ..wonId = null;
      _scheduleReservationPopup(back);
    }
    _rebuild(() {});
  }

  /// Close to pickup the reservation becomes an Exclusive offer: the
  /// popup gives it its place.
  void _reservationBecomesExclusive(String id) {
    if (_reservation.request?.id == id) {
      _closeHomeReservation();
    }
    _dropReservationRoute();
  }

  /// Its route leaves the map at once: it must not stay drawn, fully
  /// visible, under the offer's sheet that rises in its place (R13-3).
  void _dropReservationRoute() {
    if (_reservation.routeId == null) {
      return;
    }
    _reservation.routeId = null;
    _reservation.fade.set(1);
    _offerRouteFrame.stopLine();
    _rebuild(() {
      _mapPreviews.cancel();
      _isDirectOfferRoutePreview = false;
      _directOfferRouteMarkers = {};
      _directOfferRoutePolylines = {};
    });
  }

  /// Accept on a reservation's Exclusive offer asks dispatch first.
  /// True while that claim runs (Accept waits); false once it is won,
  /// so Accept opens the ride.
  bool _exclusiveNeedsClaim(_HomeDirectOffer offer) {
    if (_reservation.wonId == offer.id) {
      return false;
    }
    if (_reservation.claimingId == null) {
      unawaited(_claimExclusiveReservation(offer));
    }
    return true;
  }

  Future<void> _claimExclusiveReservation(_HomeDirectOffer offer) async {
    // The offer stays on screen while the server decides.
    _outsideOfferTimeoutTimer?.cancel();
    _exclusive.clock.stop();
    final result = await _claimReservation(offer.id);
    if (!mounted) {
      return;
    }
    final up = _outsideRadarOffer?.id == offer.id;
    // Not won, and the offer left the screen meanwhile: nothing to show.
    if (!up && !result.isSuccess) {
      return;
    }
    switch (result.outcome) {
      case ClaimOutcome.success:
        // Won: dispatch gave the reservation to this driver, so it is
        // recorded whether or not the offer is still up (driver-u140).
        final ride =
            _homeRequestById(offer.id) ?? ScheduledRideStore.routeOf(offer.id);
        if (ride != null &&
            !_HomeScheduled(this)._exclusiveStepReached(offer.id)) {
          // Pickup is not near yet by the real clock: it is only saved
          // for later, like an Accept on the popup.
          final quote = _HomeOfferRadar(this)._pickupPayOf(offer);
          ScheduledRideStore.take(
            offer.id,
            upcoming: true,
            // Its card's pickup pay, paid at "Leave now" (driver-r5-12).
            pickupPay: quote.pay,
            // BQ-F1 (owner R2): the claim's Offer.driverTotal, its pickup
            // pay in it; the phone adds nothing.
            driverTotal: result.offer?.driverTotal ?? quote.serverTotal,
          );
          IslandMessages.show(
            HomeIslandNotices.reservationAcceptedAt(
              ride.pickupTime,
            ).forRide(offer.id),
          );
          if (up) {
            _HomeOfferRadar(this)._dismissOutsideRadarOffer();
          }
          return;
        }
        // Inside its Exclusive window: it is this driver's trip now.
        ScheduledRideStore.take(offer.id);
        _reservation.wonId = offer.id;
        IslandMessages.show(
          HomeIslandNotices.reservationAccepted.forRide(offer.id),
        );
        _HomeOfferRadar(
          this,
        )._openWonOffer(offer, WaybillRecord.exclusiveReservationSource);
      case ClaimOutcome.networkError:
        // Nothing decided: the offer counts down again.
        _HomeExclusive(this)._restartExclusiveTimeout(
          offer,
          _DriverHomeState._outsideOfferLifetime,
        );
      case ClaimOutcome.alreadyClaimed:
      case ClaimOutcome.expired:
      case ClaimOutcome.unavailable:
        _HomeOfferRadar(this)._dismissOutsideRadarOffer();
    }
  }

  /// Its Exclusive offer went untaken: the reservation joins the Home
  /// deck too, as the Radar trip it already is (R22), with only its
  /// "Reservation" badge.
  void _reservationToDeck(String id) {
    if (!mounted || !ScheduledRideStore.isOpen(id)) {
      return;
    }
    for (final offer in _latestDispatchOffers) {
      if (offer.id == id && offer.isReservation) {
        _HomeOfferRadar(this)._showRadarHomeOffer(
          _HomeOfferRadar(this)._homeOfferFromDispatch(offer),
        );
        return;
      }
    }
  }

  /// A reservation taken from the Radar trips (Home deck or Live list)
  /// leaves Scheduled rides; won or lost, it is gone (R23).
  void _reservationClaimedOnRadar(String id, ClaimResult result) {
    if (result.outcome != ClaimOutcome.networkError) {
      ScheduledRideStore.take(id);
    }
  }
}
