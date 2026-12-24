part of 'home.dart';

// The booked ride pop-up on Home in a live build (owner 2026-12-24, 11:39
// UTC). The server marks a booked ride nobody took (`popup` on its row of
// `GET /driver/reservations`); it then rises here, one at a time. Match is
// the same Accept as in Scheduled rides, with its answers and words; the ×
// only hides it, for good. It never stands in the way of an offer: one that
// comes takes its place, and the pop-up is back when the offer is gone. It
// makes no sound itself (its push has its own).

/// Counts the rides shown, so the calendar pictures take turns.
int _shownBooked = 0;

extension _HomeReservationLive on _DriverHomeState {
  /// How long a refusal's sentence stays before the next ride rises.
  static const Duration _readWords = Duration(seconds: 4);

  /// The demo's pop-up holds offers back until it is answered. A live one
  /// does so only while its Match is with the server.
  bool get _reservationHoldsOffers =>
      _HomeReservation(this)._reservationUp &&
      (!LiveDriverServices.active || _reservation.claimingId != null);

  /// The server sends [request] out as an offer by now: no pop-up.
  bool _searchStarted(ReservationRequestPreview request) =>
      LiveDriverServices.active &&
      _reservation.claimingId != request.id &&
      _HomeScheduled(this)._exclusiveStepReached(request.id);

  /// After the first frame: the rides hidden before this start, then the
  /// list as it is.
  Future<void> _startBookedPopups() async {
    if (!LiveDriverServices.active) return;
    await HiddenBookedPopups.load();
    if (mounted) _bookedRidesChanged();
  }

  /// The next booked ride to show, or null.
  ReservationRequestPreview? get _nextBookedPopup {
    for (final ride in _HomeReservation(this)._homeRequests) {
      if (!HiddenBookedPopups.contains(ride.id) &&
          _HomeReservation(this)._waitsForHome(ride)) {
        return ride;
      }
    }
    return null;
  }

  /// The server's list was read or changed: the ride shown gets its new
  /// time and price, or goes when it is not open any more; with none shown
  /// the next one comes.
  void _bookedRidesChanged() {
    if (!LiveDriverServices.active ||
        !DriverRuntimeConfig.current.reservationPopup ||
        !HiddenBookedPopups.loaded ||
        _reservation.claimingId != null) {
      return;
    }
    final shown = _reservation.request;
    if (shown == null) {
      // One is on its way down: the next waits for it.
      if (_reservation.release?.isActive ?? false) return;
      if (_nextBookedPopup case final next?) _showBookedPopup(next);
      return;
    }
    final now = _HomeReservation(this)._homeRequestById(shown.id);
    if (now == null || !_HomeReservation(this)._waitsForHome(now)) {
      _closeBookedPopup();
      return;
    }
    final version = ScheduledRideStore.serverRow(now.id)?.version;
    if (version == _reservation.version) return;
    _rebuild(() {
      _reservation
        ..request = now
        ..version = version;
    });
    if (_reservation.routeId == now.id) {
      unawaited(_HomeReservation(this)._showReservationRoute(now));
    }
  }

  void _showBookedPopup(ReservationRequestPreview ride) {
    _rebuild(() {
      _reservation
        ..request = ride
        ..order = _shownBooked++
        ..version = ScheduledRideStore.serverRow(ride.id)?.version
        ..announced = false;
    });
    // It goes when the server starts to send it out as an offer.
    _reservationPopupTimer?.cancel();
    final now = _HomeScheduled(this)._clock.now();
    if (ride.pickupAt(now) case final at?) {
      _reservationPopupTimer = Timer(
        _HomeScheduled(this)._clock.realUntil(
          at.subtract(
            Duration(
              minutes: _HomeScheduled(this)._rules.exclusiveBeforeMinutes,
            ),
          ),
        ),
        () {
          if (mounted) _bookedRidesChanged();
        },
      );
    }
  }

  /// Takes the pop-up down; then waiting offers come first, else the next
  /// ride. [answered] (the ×, or a Match the server decided): this ride does
  /// not come again.
  void _closeBookedPopup({bool answered = false, bool words = false}) {
    if (_reservation.request case final shown? when answered) {
      HiddenBookedPopups.add(shown.id);
    }
    _reservationPopupTimer?.cancel();
    if (!mounted) return;
    _rebuild(() {
      _reservation
        ..request = null
        ..raised = false;
    });
    _reservation.release?.cancel();
    _reservation.release = Timer(
      words
          ? _readWords
          : HomeReservationSheet.leaveDuration +
                const Duration(milliseconds: 50),
      () {
        if (mounted) _bookedRidesChanged();
      },
    );
    _HomeOfferRadar(this)._releasePendingRadarOffers();
  }

  /// An Exclusive or Radar offer comes: the pop-up gives it its place at
  /// once, with the map.
  void _bookedPopupStepsAside() {
    if (LiveDriverServices.active) {
      _HomeReservation(this)._dropReservationRoute();
    }
  }

  /// Match: `POST /driver/reservations/{id}/accept`. Won, the ride is in
  /// Scheduled rides › Accepted, for its time.
  Future<void> _matchBookedRide(
    LiveReservations live,
    ReservationRequestPreview ride,
  ) async {
    _rebuild(() => _reservation.claimingId = ride.id);
    IslandMessages.show(HomeIslandNotices.reservationMatching.forRide(ride.id));
    final answer = await claimBookedRide(live, ride.id);
    if (answer.won) {
      ScheduledRideStore.take(ride.id, upcoming: true);
      unawaited(ScheduledRideStore.syncFromServer(live));
    }
    if (!mounted) return;
    _rebuild(() => _reservation.claimingId = null);
    _HomeScheduled(this)._afterClaimResolved();
    final refusal = answer.refusal;
    final onIsland = switch (refusal) {
      null when answer.won => HomeIslandNotices.reservationAcceptedAt(
        ride.pickupTime,
      ).forRide(ride.id),
      ReservationRefusal.network =>
        HomeIslandNotices.reservationNoConnection.forRide(ride.id),
      _ when answer.words == tr.islandNoLongerAvailable =>
        HomeIslandNotices.reservationUnavailable.forRide(ride.id),
      _ => null,
    };
    if (onIsland != null) {
      IslandMessages.show(onIsland);
    } else if (answer.words case final words?) {
      _sayOverSheet(words);
    }
    if (answer.open) {
      // Nothing is decided: it stays, with the rider's new time and price.
      _bookedRidesChanged();
      _HomeOfferRadar(this)._releasePendingRadarOffers();
      return;
    }
    _closeBookedPopup(answered: true, words: onIsland == null);
  }

  /// A sentence of Scheduled rides, above the sheet and its Match bar.
  void _sayOverSheet(String words) {
    final sheet = _offerRouteFrame.reservationHeight ?? 0;
    final room = MediaQuery.sizeOf(context).height * .55;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        key: const ValueKey<String>('home-reservation-words'),
        content: Text(words),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, math.min(sheet + 12, room)),
      ),
    );
  }

  /// Keeps the road the server sent with [ride], so the map draws it with
  /// no route request. False on a live build without one: no line then, as
  /// in Scheduled rides.
  bool _keepBookedRoad(ReservationRequestPreview ride) {
    if (!LiveDriverServices.active) return true;
    OfferRoutes.remember(
      [ride.pickup, ride.dropoff],
      ride.routePolyline,
      tripSeconds: ride.tripMinutes * 60,
    );
    return OfferRoutes.leg(ride.pickup, ride.dropoff) != null;
  }
}
