part of 'home.dart';

/// The restored ride's page was pushed and has not begun its trip yet.
final _ridesOpening = Expando<bool>('rideOpening');

/// One check of a held trip at a time.
final _heldTripChecks = Expando<bool>('heldTripCheck');

/// A saved trip Home could not simply resume, and the timers a resumed
/// app arms again.
extension _HomeRecovery on _DriverHomeState {
  /// The ride's page is on its way and does not hold the session yet.
  bool get _rideOpening =>
      (_ridesOpening[this] ?? false) && _driverSession.activeTripId == null;

  void _rideOpens(Future<void> page) {
    _ridesOpening[this] = true;
    unawaited(page.whenComplete(() => _ridesOpening[this] = false));
  }

  /// Going online does nothing under a trip: the island never says it did.
  bool _heldTripBlocksOnline() {
    if (_driverSession.activeTripId == null) return false;
    unawaited(_recheckHeldTrip());
    return true;
  }

  /// L-RADAR-STUCK: Home is in front while the session still holds a trip
  /// (its page went without ending it). No offer comes and Go online does
  /// nothing, so the trip is looked up again: it opens, or it is dropped.
  /// With no answer from the server nothing changes; the next look asks
  /// again.
  Future<void> _recheckHeldTrip({Duration wait = Duration.zero}) async {
    final tripId = _driverSession.activeTripId;
    if (tripId == null || (_heldTripChecks[this] ?? false)) return;
    bool held() =>
        mounted &&
        _routeVisible &&
        !_rideOpening &&
        _recoveryResolved &&
        _driverSession.activeTripId == tripId &&
        !OpenTripScreens.isOpen(tripId);
    _heldTripChecks[this] = true;
    try {
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      if (!held()) return;
      final repo = widget.activeRideRepository;
      final saved = repo == null
          ? null
          : await _HomeLive(this)._savedTripUnlessOver(repo);
      if (!held()) return;
      _tripReadFailed[this] = false;
      final ride = saved ?? await _HomeLive(this)._serverActiveTrip();
      if (!held()) return;
      if (ride == null && (_tripReadFailed[this] ?? false)) return;
      DriverLog.warn('Held trip $tripId without its page', name: 'live');
      if (ride == null || ride.tripId != tripId) {
        _driverSession.endTrip(tripId);
      }
      if (ride != null) _openRestoredRide(repo, ride);
    } catch (error) {
      DriverLog.warn('Held trip $tripId not looked up: $error');
    } finally {
      _heldTripChecks[this] = false;
    }
  }

  /// The app is back. Home's one-shot timers for wall-clock moments
  /// count monotonic time, which stops while the phone sleeps, so they
  /// would fire late by the time asleep: they are worked out again from
  /// the wall clock, and what is due runs now.
  void _rearmWallClockTimers() {
    if (!mounted) {
      return;
    }
    // The driving limit, its warnings and the end of a rest
    // (driver-r5-6).
    _HomeAccount(this)._syncDrivingLimit();
    // Scheduled rides: reminders, "Be online", "Leave now", the backup
    // and the request refreshes (driver-r5-7).
    _HomeScheduled(this)._planScheduled(catchUp: true);
  }

  /// "Close trip" on a stale or endpoint-less saved trip. Its secured
  /// next trip is handed off through the completion journal, as every
  /// other exit from the trip does, and Home then asks about it: it is
  /// never dropped with the snapshot (driver-r5-36).
  Future<void> _closeSavedTrip(
    ActiveRideRepository repo,
    PersistedActiveRide snapshot,
  ) async {
    final status =
        TripTransitions.target(
          snapshot.stage.tripStatus,
          TripCommand.cancel,
          TripActor.driver,
        ) ??
        TripStatus.cancelledByDriver;
    final next = snapshot.next;
    try {
      if (next != null) {
        await CompletionJournal(active: repo).finish(
          _waybillFromSnapshot(snapshot),
          status: status,
          cancellationActor: 'driver',
          next: _queuedAsActive(next),
          // As old as the trip it came with: Home still asks first.
          endedAt: snapshot.savedAt,
        );
        _didAttemptActiveRideRestore = false;
        if (mounted) {
          await _restoreActiveRideIfNeeded();
        }
        return;
      }
      if (repo is TerminalRideRepository) {
        await (repo as TerminalRideRepository).markTerminal(
          snapshot.tripId,
          status,
        );
      }
      if (repo is TerminalRideRepository) {
        await (repo as TerminalRideRepository).clearForTrip(snapshot.tripId);
      } else {
        await repo.clear();
      }
      if (mounted) {
        _rebuild(() => _recoveryResolved = true);
        // v0.18.154 P16c: the saved trip is closed; the server was not
        // asked, so only the demo (no live server) counts it as "no trip".
        MinAppVersion.answerTripCheck(
          askedServer: false,
          serverReadFailed: false,
          liveServer: LiveDriverServices.instance != null,
        );
      }
    } catch (_) {
      _didAttemptActiveRideRestore = false;
      if (mounted) {
        _HomeMapSheet(this)._tripProblem(
          HomeIslandNotices.savedTripNotClosed,
          tr.savedTripCouldNotBeClosed,
        );
      }
    }
  }

  /// [next] as the trip it becomes, heading to its pickup, with the
  /// terms its secured offer had (driver-12): on live the server's saved
  /// driverTotal, bonus and pickup pay, never a sum worked out on the
  /// phone (BQ-F1c, [PersistedQueuedTrip.asHeadingToPickup]).
  PersistedActiveRide _queuedAsActive(PersistedQueuedTrip next) =>
      next.asHeadingToPickup(matchedVia: WaybillRecord.exclusiveOfferSource);
}
