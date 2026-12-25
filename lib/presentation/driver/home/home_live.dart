part of 'home.dart';

/// v0.18.198 (`contract.json#reopenGrace`): how long a resume after a quick
/// reopen waits for this start's saved-trip check before it gives up
/// (offline + the restart card, as decision 3).
const _resumeWaitsForTripCheck = Duration(seconds: 30);

/// A live build (`MOVERA_AUTH_REQUIRED`): Home's switch is the server's
/// availability (`POST /driver/availability`). The demo has no
/// [LiveDriverServices]; nothing here runs there.
extension _HomeLive on _DriverHomeState {
  /// v0.18.154 P16c (review S-D1): the active-trip check found no trip;
  /// only a server read that worked confirms it.
  void _tripCheckAnswered(bool askServer) {
    final live = LiveDriverServices.instance;
    MinAppVersion.answerTripCheck(
      askedServer: askServer,
      // Review: this check's own read, not a shared field.
      serverReadFailed: _tripReadFailed[this] ?? false,
      liveServer: live != null,
      askedAt: _tripAskedAt[this],
    );
  }

  /// Review S-D6: the trip generation this check was asked at.
  void _tripCheckAsked() {
    _tripAskedAt[this] = MinAppVersion.tripGeneration;
    _tripReadFailed[this] = false;
  }

  /// D11 on the server too: a driver the server still holds online from
  /// before this start is set offline, as Home shows (once per start).
  /// v0.18.198 (`contract.json#reopenGrace`, owner 2026-12-03 "Stay online
  /// if quick"): reopened within the zone's grace (the server says
  /// resumeOnline), Home goes online again as a Go online does with the
  /// server already online (the feed and location start again, no offline
  /// card). A resume Home cannot start (on hold, a saved trip, not
  /// activated…) is offline + the restart card, as before; a resume the
  /// server or the phone refuses goes offline through [_serverAgreed].
  void _settleServerAfterStart() {
    final presence = LiveDriverServices.instance?.presence;
    if (presence == null) return;
    presence.onResumeAfterTrip = () {
      if (mounted) {
        unawaited(_resumeAfterReopen(presence));
      } else {
        unawaited(presence.settleOfflineNow());
      }
    };
    if (_driverSession.isOnline) return;
    unawaited(
      presence.settleAfterStart().then((resume) {
        if (resume) return _resumeAfterReopen(presence);
      }),
    );
  }

  /// v0.18.198: the resume waits for the saved-trip check of this start
  /// (at most [_resumeWaitsForTripCheck]); then the usual Go online.
  /// L-RADAR-STUCK: a ride that check opens holds the session only from its
  /// first frame; before it, Go online would end under the ride. A held ride
  /// skips the resume here; its end asks the server again
  /// ([LivePresence.onResumeAfterTrip]).
  Future<void> _resumeAfterReopen(LivePresence presence) async {
    final until = DateTime.now().add(_resumeWaitsForTripCheck);
    while (mounted &&
        (!_recoveryResolved || _HomeRecovery(this)._rideOpening) &&
        DateTime.now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    final step = reopenResumeStep(
      mounted: mounted,
      tripCheckDone: _recoveryResolved,
      onlineOrGoing:
          mounted && (_driverSession.isOnline || _driverSession.isGoingOnline),
      tripHeld: mounted && _driverSession.activeTripId != null,
      homeCovered: mounted && ModalRoute.of(context)?.isCurrent == false,
    );
    if (step == ReopenResumeStep.offline) {
      await presence.settleOfflineNow();
      return;
    }
    if (step == ReopenResumeStep.skip) return;
    TraceLog.instance.online('reopen_resume', 'grace'); // v0.18.198
    _goOnline();
    if (!_driverSession.isGoingOnline) await presence.settleOfflineNow();
  }

  /// D-3: the trip the server holds for this driver when the device has
  /// none saved; null in the demo, with no trip, or no answer.
  Future<PersistedActiveRide?> _serverActiveTrip() async {
    final live = LiveDriverServices.instance;
    if (live == null) return null;
    // G27: through the account's shared profile read (the badges' read of
    // the same back press is shared, not sent twice).
    final account = mounted ? accountSessionOf(context) : null;
    final read = await live.activeTrip.fetchChecked(
      activeTripId: account == null
          ? null
          : () async => (await account.refresh()).activeTripId,
    );
    _tripReadFailed[this] = read.failed;
    final found = read.found;
    if (found == null) return null;
    live.trips.observe(found.projection, tripRead: true);
    // Audit 2026-11-07 B2: a server slower than this phone still names a
    // trip that is over here (a newer projection is kept): not re-opened.
    if (_tripIsOver(found.ride.tripId)) return null;
    // W1-4: this phone may have marked it as given back; the server says it
    // is his, so it opens and can be saved again.
    if (mounted) {
      if (widget.activeRideRepository
          case final ReopenableRideRepository repo) {
        await repo.reopen(found.ride.tripId);
      }
    }
    return found.ride.stamped();
  }

  /// The trip's newest known status is terminal
  /// (`contract.json#tripStatus.terminal`); false in the demo.
  bool _tripIsOver(String tripId) => _finishedStatus(tripId) != null;

  TripStatus? _finishedStatus(String tripId) {
    final status = TripStatusWire.tryParse(
      LiveDriverServices.instance?.trips.statusOf(tripId),
    );
    return status != null && status.isTerminal ? status : null;
  }

  /// Clears the saved snapshot of [tripId], a trip already over, and marks
  /// it terminal so it never comes back.
  /// Audit 2026-11-07 B2: the saved trip, unless it is already over; a stale
  /// snapshot of a finished trip is cleared and never re-opened.
  Future<PersistedActiveRide?> _savedTripUnlessOver(
    ActiveRideRepository repo,
  ) async {
    final saved = await repo.read();
    if (saved == null || !_tripIsOver(saved.tripId)) return saved;
    await _clearFinishedTrip(repo, saved.tripId);
    return null;
  }

  Future<void> _clearFinishedTrip(
    ActiveRideRepository repo,
    String tripId,
  ) async {
    DriverLog.info('Saved trip $tripId is already over: not re-opened');
    if (repo is TerminalRideRepository) {
      final terminal = repo as TerminalRideRepository;
      final status = _finishedStatus(tripId);
      if (status != null) await terminal.markTerminal(tripId, status);
      await terminal.clearForTrip(tripId);
    } else {
      await repo.clear();
    }
  }

  /// Asks the server to go online while the switch animates; null in the
  /// demo.
  Future<String?>? _askServerOnline() {
    final presence = LiveDriverServices.instance?.presence;
    if (presence == null) return null;
    presence.position.onFound = () {
      if (mounted && _isGoingOnline) _HomeOnlineGate(this)._serverWaitStarted();
    };
    final answer = presence.goOnline();
    _HomeOnlineGate(this)._serverWaitStarted();
    late final Future<String?> mine;
    mine = answer.whenComplete(() {
      if (!identical(_gate.onlineAnswer, mine)) return;
      _HomeOnlineGate(this)._serverWaitEnded();
    });
    return _gate.onlineAnswer = mine;
  }

  /// After the animation: true when Home may go online. A refusal (no car,
  /// fleet not approved, no connection…) is said plainly and Home goes back
  /// offline.
  Future<bool> _serverAgreed(Future<String?> answer) async {
    final refused = await answer;
    if (!mounted ||
        !_driverSession.isGoingOnline ||
        !identical(_gate.onlineAnswer, answer)) {
      return false;
    }
    if (refused == null) {
      return true;
    }
    await _goOffline(notice: false);
    // Driver group 3: a permanent reason card, not a 6 s snackbar.
    _HomeOnlineGate(this)._showServerRefusal(refused);
    return false;
  }

  /// Offline on the server too; Home goes offline either way (the feed
  /// closes at once), and a refusal is shown.
  void _tellServerOffline() {
    final answer = LiveDriverServices.instance?.presence.goOffline();
    if (answer == null) {
      return;
    }
    unawaited(
      answer.then((refused) {
        if (refused != null) {
          _showLiveProblem(refused);
        }
      }),
    );
  }

  void _showLiveProblem(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
      ),
    );
  }
}

/// v0.18.154 P16c review S-D6: per Home, the generation its trip check was
/// asked at and whether that check's own server read failed.
final Expando<int> _tripAskedAt = Expando<int>();
final Expando<bool> _tripReadFailed = Expando<bool>();
