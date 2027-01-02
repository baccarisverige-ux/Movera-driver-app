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
    if (_driverSession.activeTripId == null) {
      // This start could not ask the server for his trip: asked first.
      if (LiveDriverServices.instance == null ||
          !(_tripReadFailed[this] ?? false)) {
        return false;
      }
      unawaited(_askTripThenOnline());
      return true;
    }
    unawaited(_recheckHeldTrip());
    return true;
  }

  /// Go online after a start whose read of the server's trip failed: his
  /// running trip opens instead; without one he goes online; with still no
  /// answer he stays offline and is told.
  Future<void> _askTripThenOnline() async {
    if (_heldTripChecks[this] ?? false) return;
    _heldTripChecks[this] = true;
    PersistedActiveRide? ride;
    try {
      _tripReadFailed[this] = false;
      ride = await _HomeLive(this)._serverActiveTrip();
    } catch (error) {
      DriverLog.warn('Trip before going online not read: $error');
      _tripReadFailed[this] = true;
    } finally {
      _heldTripChecks[this] = false;
    }
    if (!mounted || !_routeVisible || _driverSession.activeTripId != null) {
      return;
    }
    if (_tripReadFailed[this] ?? false) {
      _HomeOnlineGate(this)._showServerRefusal(tr.liveOnlineFailed);
    } else if (ride != null) {
      _openRestoredRide(widget.activeRideRepository, ride);
    } else {
      _goOnline();
    }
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
    _HomeAcceptNet(this)._askLostStartAgain();
  }

  /// "Close trip" on a stale or endpoint-less saved trip. Its secured
  /// next trip is handed off through the completion journal, as every
  /// other exit from the trip does, and Home then asks about it: it is
  /// never dropped with the snapshot (driver-r5-36).
  Future<void> _closeSavedTrip(
    ActiveRideRepository repo,
    PersistedActiveRide snapshot,
  ) async {
    // Live: only the server ends a trip. It is asked first; the phone's copy
    // is closed only when the server no longer has it with this driver.
    final live = LiveDriverServices.instance != null;
    PersistedActiveRide? running;
    if (live) {
      try {
        _HomeLive(this)._tripCheckAsked();
        running = await _HomeLive(this)._serverActiveTrip();
      } catch (error) {
        DriverLog.warn('Trip to close not looked up: $error');
        _tripReadFailed[this] = true;
      }
      if (!mounted) return;
      // Still his, but it cannot be shown (a place is missing).
      final heldUnseen =
          running == null &&
          accountSessionOf(context)?.account?.activeTripId == snapshot.tripId &&
          !_HomeLive(this)._tripIsOver(snapshot.tripId);
      if ((_tripReadFailed[this] ?? false) || heldUnseen) {
        _didAttemptActiveRideRestore = false;
        _HomeMapSheet(this)._tripProblem(
          HomeIslandNotices.savedTripNotClosed,
          tr.savedTripCouldNotBeClosed,
        );
        return;
      }
    }
    if (running != null && running.tripId == snapshot.tripId) {
      try {
        // The old copy goes: the server's stage may be behind it.
        if (repo is TerminalRideRepository) {
          await (repo as TerminalRideRepository).clearForTrip(snapshot.tripId);
        } else {
          await repo.clear();
        }
      } catch (error) {
        DriverLog.warn('Old copy of the running trip kept: $error');
      }
      if (!mounted) return;
      _rebuild(() => _recoveryResolved = true);
      _openRestoredRide(repo, running);
      return;
    }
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
        if (running != null) {
          // The old one is over; another trip of his runs.
          _openRestoredRide(repo, running);
          return;
        }
        // v0.18.154 P16c: the saved trip is closed and there is no other.
        _HomeLive(this)._tripCheckAnswered(live);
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
