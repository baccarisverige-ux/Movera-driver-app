part of 'accept_ride.dart';

/// Driver group 5 (contract v0.18.7 `pickupWaiting`): what the trip screen
/// reads from the server's projection — the rider summary (Q1), the
/// server's ETA (Q4) and the trip's own waiting terms.
extension _AcceptRidePickup on _AcceptRideState {
  /// Q1: the rider's first name from the server once the trip carries it;
  /// the offer's name before (the demo's sample name).
  String get _riderName => _live?.rider?.firstName ?? widget.riderName;

  /// v0.18.205 (`guestBooking`): the guest from the server's projection,
  /// else the one the trip opened with; null for an ordinary ride.
  String? get _guestName => _live?.guestName ?? widget.guestName;

  /// D2: who the driver picks up (pickup words, trip card); calls, chat
  /// and the rider profile keep [_riderName] (the account holder).
  String get _passengerName =>
      passengerNameOf(guestName: _guestName, riderName: _riderName);

  /// Q1: the rider's rating as the server sends it (only while the zone's
  /// `offers.offerCard.riderRating` is on); none → no chip, never 4.9.
  double? get _riderRating => _live?.rider?.rating ?? widget.riderRating;

  /// Q4: the server's road-route ETA for the leg on screen: to the pickup
  /// while heading there, to the drop-off on the last leg. None while
  /// waiting (the car is there) or heading to a middle stop (the server
  /// routes to the drop-off only).
  TripEta? get _serverEta {
    final eta = _live?.eta;
    if (eta == null || _countingWait) return null;
    // Review round 3 (route-eta-2026-12-01): a `stale` server ETA is kept and
    // shown as "last known" (the same number the rider and admin see), never
    // silently replaced by the phone's own route time.
    return switch (_stage) {
      ActiveRideStage.headingToPickup => eta.toPickup ? eta : null,
      ActiveRideStage.waitingForRider => null,
      ActiveRideStage.onTrip =>
        eta.toPickup
            ? null
            : _stopCursor >= _stopAddresses.length
            ? eta
            // route-eta-2026-12-01 (review round 2): to a middle stop, the
            // server's next-stop ETA (TripEta.nextStop) for that stop.
            : eta.forNextStop(_stopCursor),
    };
  }

  /// Contract v0.18.7: a live trip carries its own `terms` (the booking
  /// snapshot of the zone's pricing, in the zone's currency: a Paris trip
  /// is in euro); they win over the zone's served config. Nothing here is
  /// an app constant (owner rule 16).
  WaitingTerms get _waitTerms {
    final served = _live?.terms?.waiting ?? _zoneWaitTerms;
    // Contract v0.18.8: the rules the server picked at arrive name the
    // terms ("Airport pickup"); before arrive the trip's terms have none.
    final rules = _live?.waiting?.rules;
    final terms = rules == null ? served : served.withRules(rules);
    // Checker round 1: the free / no-show moments are the server's
    // (`waiting.freeUntil` / `noShowAt`); the local count only without them.
    final waiting = _live?.waiting;
    // v0.18.93 (contract.json#autoArrive): on the clock without the stopped
    // time (the server moved freeUntil / noShowAt by waiting.pausedSeconds).
    final free = waiting?.clockSecondsOf(waiting.freeUntil);
    final noShow = waiting?.clockSecondsOf(waiting.noShowAt);
    // v0.18.51 §73: a booked ride reached early counts down to `waitFrom`
    // first. Seconds after Arrived (server − server), so the phone's own
    // clock and any offset to the server's never enter.
    final before = waiting?.secondsAfterArrival(waiting.waitFrom);
    return free == null && noShow == null && (before ?? 0) == 0
        ? terms
        : terms.anchored(
            freeSeconds: free,
            noShowSeconds: noShow,
            beforeSeconds: before,
          );
  }

  /// What the server already told this phone (the accept answer, a read
  /// at restore), the navigation app choice, and the follow poll.
  void _beginPickupWaiting() {
    // What the server already told this phone about the trip (the accept
    // answer, a read at restore): rider, terms, ETA, pickup.
    final known = LiveDriverServices.instance?.trips.projectionOf(
      widget.tripId,
    );
    if (known != null) {
      _AcceptRideTrip(
        this,
      )._applyLive(TripLiveDetails.fromProjection(known), initial: true);
    }
    unawaited(NavigationAppSetting.load());
    if (LiveDriverServices.active) {
      _followPoll = Timer.periodic(
        const Duration(seconds: 10),
        (_) => unawaited(_AcceptRideTrip(this)._followTick()),
      );
    }
  }

  /// A server ETA that is not `stale`: only then does it hide the phone's
  /// own route warning (a stale one means no fresh position).
  bool get _freshServerEta => _serverEta?.isStale == false;

  /// "4 min · 1,2 km" from a fresh server ETA for the island header;
  /// null without one (or a stale one).
  String? get _freshServerEtaText {
    final eta = _serverEta;
    if (eta == null || eta.isStale) return null;
    return '${eta.minutesLabel} · ${eta.distanceLabel}';
  }

  String get _routeEtaText {
    // Q4 (contract v0.18.7 `pickupWaiting.eta`): the server's road-route
    // ETA, the same number the rider and the admin see; the app's own
    // route time only on a build without one (the demo, an older server).
    if (_serverEta case final eta?) {
      return eta.isStale ? tr.etaLastKnown(eta.minutesLabel) : eta.minutesLabel;
    }
    final seconds = _routeDurationSeconds;
    // Until a road route arrives, a calm word instead of a placeholder.
    if (seconds == null) {
      return tr.enRoute;
    }
    final left = seconds * (1 - (_navigation.routeFraction ?? 0));
    final minutes = math.max(1, (left / 60).ceil());
    return '$minutes min';
  }

  String get _nextStopDetail {
    // Q4: "Arrives in 4 min · 1,2 km" from the server while driving.
    if (_serverEta case final eta?) {
      return eta.isStale ? tr.etaLastKnown(eta.line) : eta.line;
    }
    switch (_stage) {
      case ActiveRideStage.headingToPickup:
        return tr.pickUpRiderName(_passengerName);
      case ActiveRideStage.waitingForRider:
        return _riderOnTheWay
            ? tr.riderNameIsOnWay(_passengerName)
            : tr.holdForRiderName(_passengerName);
      case ActiveRideStage.onTrip:
        if (_stopAddresses.isEmpty) {
          return _passengerName;
        }
        if (_stopAddresses.length == 1) {
          return tr.thenDropOff;
        }
        return tr.stop1OfStopAddressesLength(_stopAddresses.length);
    }
  }

  /// v0.18.93 (`contract.json#autoArrive`, job C9): while the server's
  /// waiting clock stands still (`waiting.away`) or after it moved it
  /// (`waiting.pausedSeconds`), the trip screen's clock is the server's:
  /// from arrival, without the stopped time, standing still while away.
  /// No distance is measured on the phone.
  void _followServerWaitClock() {
    final waiting = _live?.waiting;
    if (_stage != ActiveRideStage.waitingForRider || waiting == null) return;
    if (!waiting.paused && waiting.pausedSeconds == 0) return;
    final now = widget.waitNow?.call() ?? DateTime.now();
    final seconds = waiting.waitingClockAt(now.toUtc());
    if (seconds == null) return;
    _waitSeconds = seconds;
    _waitAnchorAt = now;
    _waitAnchorSeconds = seconds;
  }

  /// True while the server stopped the pickup waiting (the driver is more
  /// than `terms.leaveMeters` from the pickup before the rider got in).
  bool get _waitPausedAway =>
      !_paidStopWait &&
      _stage == ActiveRideStage.waitingForRider &&
      _live?.waiting?.paused == true;

  /// v0.18.93 round 2 (`contract.json#autoArrive.back`, supervisor M2):
  /// "I'm back at the pickup" while the waiting is paused — the server's
  /// back tap (within the trip's leaveMeters; farther it says "You are not
  /// at the pickup yet"). The clock goes on from the server's answer.
  Future<void> _onBackAtPickupTap() async {
    if (!_waitPausedAway || !LiveDriverServices.active) return;
    await _whileStepBusy(
      () => _AcceptRideLive(
        this,
      )._serverStep((trips) => trips.resumeWaiting(widget.tripId)),
    );
  }

  /// `autoArrive.texts.driverPaused` with the trip's own distances; the
  /// contract defaults (200 / 100 m) only for a trip booked before v0.18.93,
  /// whose terms carry none.
  String get _waitPausedText =>
      tr.waitingPausedAway(_live?.terms?.leaveMeters ?? 200, _arriveMeters);

  /// BQ-V42 (contract v0.18.93 `TripTerms.autoArriveMeters`, the zone's
  /// admin setting kept at booking; decisions/driver-g7.md:84 "tap Framme
  /// himself (only within that distance)"): how near the pickup or a stop
  /// counts for the Arrive button and what its hint names. 100 m (the
  /// contract default) only when the server sends none.
  int get _arriveMeters => _live?.terms?.autoArriveMeters ?? 100;

  /// "I'm back at the pickup / stop" under the paused note.
  Widget _backButton({
    required Key key,
    required String label,
    required Future<void> Function() onTap,
  }) => HeightOrMore(
    width: double.infinity,
    height: 48,
    from: 1.2,
    child: OutlinedButton(
      key: key,
      onPressed: _stepBusy ? null : () => unawaited(onTap()),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF146B45),
        side: const BorderSide(color: Color(0xFF146B45)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: ButtonLabel(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
  );
}
