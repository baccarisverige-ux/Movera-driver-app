part of 'home.dart';

extension _HomeMapIsland on _DriverHomeState {
  /// Online on Home with no offer, no trip and no request up.
  bool get _waitingForTrips =>
      _isOnline &&
      _islandWake >= 2 &&
      _driverSession.activeTripId == null &&
      !_hasRideOffers &&
      _radarHomeOffers.isEmpty &&
      _outsideRadarOffer == null &&
      !_HomeExclusive(this)._exclusiveLive &&
      !_HomeReservation(this)._reservationOnDock;

  /// New Year design 1 (owner 29 Dec 2026): last trip hidden, last trip
  /// shown, today; the eye button says whether the money shows.
  Widget _islandFaceView(double width) {
    switch (_islandFace) {
      case _IslandFace.hidden:
        return ValueListenableBuilder<String?>(
          key: const ValueKey<String>('island-hidden'),
          valueListenable: Money.zoneCurrencyChanges,
          builder: (context, _, _) => ValueListenableBuilder<String?>(
            valueListenable: TodayEarnings.label,
            builder: (context, _, _) => IslandMoneyFace(
              label: tr.lastTrip,
              value: '',
              unit: DigitalIslandParts.unitOf(_waybills.last?.fare),
              islandWidth: width,
              hidden: true,
              onEye: _onIslandEyeTap,
            ),
          ),
        );
      case _IslandFace.lastTrip:
        if (_lastTripSettling) {
          return DigitalUpdatingFace(
            key: const ValueKey<String>('island-updating'),
            unit: DigitalIslandParts.unitOf(_waybills.last?.fare),
            light: true,
          );
        }
        return IslandMoneyFace(
          key: const ValueKey<String>('island-last-trip'),
          label: tr.lastTrip,
          value: _lastTripFareLabel,
          unit: DigitalIslandParts.unitOf(_waybills.last?.fare),
          islandWidth: width,
          onEye: _onIslandEyeTap,
        );
      case _IslandFace.today:
        return ValueListenableBuilder<String?>(
          key: const ValueKey<String>('island-today'),
          valueListenable: TodayEarnings.label,
          builder: (context, total, _) => IslandMoneyFace(
            key: const ValueKey<String>('island-today-amount'),
            label: tr.todayCaps,
            value: total ?? TodayEarnings.unknown,
            unit: DigitalIslandParts.unitOf(total),
            islandWidth: width,
            onEye: _onIslandEyeTap,
          ),
        );
    }
  }

  Widget _islandMessageView(
    IslandMessage message, {
    required double width,
    bool hold = false,
  }) {
    // New Year designs 1 to 18: the icon 19 and the words 13.5 semi-bold,
    // the island fitted to them (a hold's tap still opens what fixes it).
    return IslandNoticeFace(
      key: ValueKey<String>(
        hold
            ? 'island-hold-${message.title}'
            : 'island-message-$_islandMessageSeq',
      ),
      message: message,
    );
  }

  /// The island's "Radar online" and the radar button have one source, the
  /// session: true when [message] says online and the button is off.
  bool _onlineWordsUntrue(IslandMessage message) =>
      message.live &&
      message.group == HomeIslandNotices.online.group &&
      !_driverSession.availableForOffers &&
      !_driverSession.isGoingOnline;

  /// The session changed under the words on the island, or under "You're
  /// offline" in the sheet: online again, from any button, ends that one.
  void _dropUntrueOnlineWords() {
    if (_driverSession.isOnline) DriverSetOfflineNotice.instance.clear();
    final shown = _islandMessage;
    if (shown == null || !_onlineWordsUntrue(shown)) return;
    _endIslandMessage();
  }

  /// The next message; "Radar online" may have waited under a ride and be
  /// untrue by now.
  IslandMessage? _takeTrueMessage() {
    var next = IslandMessages.take();
    while (next != null && _onlineWordsUntrue(next)) {
      next = IslandMessages.take();
    }
    return next;
  }

  void _endIslandMessage() {
    _islandMessageTimer?.cancel();
    if (!mounted) {
      return;
    }
    _rebuild(() => _islandMessage = null);
    _showNextIslandMessage();
  }

  /// Tapping a message closes it; the first-launch hint and notification
  /// popups also open what they are about.
  void _onIslandMessageTap(IslandMessage message) {
    _endIslandMessage();
    message.onTap?.call();
  }

  /// Hidden total → last trip → today's total → hidden (New Year design 1:
  /// Ride history left the island; holding it offline still opens it).
  /// Left untouched for 5 s, the island goes back to the hidden total.
  void _onIslandEarningsTap() {
    // The touch only closed "Finding trips" or a waiting message.
    if (_islandWaiting.takeSwallowedTap()) {
      return;
    }
    // A screen reader's tap sends no pointer: it closes the waiting face
    // like a touch, so Menu and Search come back (driver-u124).
    if (_islandWaiting.touch()) {
      _islandWaiting.takeSwallowedTap();
      return;
    }
    if (_islandWake < 2) {
      // A tap during the launch animation just finishes it.
      _islandWakeTimer?.cancel();
      _rebuild(() => _islandWake = 2);
      return;
    }
    HapticFeedback.selectionClick();
    _rebuild(() {
      _islandFace = _IslandFace
          .values[(_islandFace.index + 1) % _IslandFace.values.length];
    });
    if (_islandFace == _IslandFace.today) {
      unawaited(DigitalIslandParts.refreshToday());
    }
    if (_islandFace == _IslandFace.lastTrip) {
      _refreshLastTripTip();
    }
    _restartIslandIdle();
  }

  /// ny-eye-fix (owner, TestFlight 118): the eye shows the money (the last
  /// trip, the island's first shown face) and, tapped again, hides it. The
  /// island's own tap keeps the cycle above.
  void _onIslandEyeTap() {
    if (_islandWaiting.takeSwallowedTap()) {
      return;
    }
    HapticFeedback.selectionClick();
    final show = _islandFace == _IslandFace.hidden;
    _rebuild(() {
      _islandFace = show ? _IslandFace.lastTrip : _IslandFace.hidden;
    });
    if (show) {
      _refreshLastTripTip();
    }
    _restartIslandIdle();
  }

  void _restartIslandIdle() {
    _islandIdleTimer?.cancel();
    if (_islandFace == _IslandFace.hidden) {
      return;
    }
    _islandIdleTimer = Timer(_islandIdleTimeout, () {
      if (!mounted || _islandFace == _IslandFace.hidden) {
        return;
      }
      _rebuild(() => _islandFace = _IslandFace.hidden);
    });
  }

  /// First launch only: tell the driver the middle shows the earnings.
  Future<void> _showIslandHintOnce() async {
    if (!DriverRuntimeConfig.current.islandHint) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || (prefs.getBool(_islandHintSeenKey) ?? false)) {
      return;
    }
    await prefs.setBool(_islandHintSeenKey, true);
    IslandMessages.show(HomeIslandNotices.earningsHint(_onIslandEarningsTap));
  }

  /// Owner 2026-11-07: LAST TRIP is fare + tip, a tip given after the trip
  /// included. [auto]: Home shown, back on top or back to the front.
  void _refreshLastTripTip({bool auto = false}) {
    // Owner 2026-11-26: after a restart the island's last trip is read
    // back (phone, then server) before the tip check.
    unawaited(
      LastTripRestore.restore(
        _waybills,
      ).then((_) => LastTripTip.refresh(_waybills, auto: auto)),
    );
  }

  /// A trip that just ended still has its money updating.
  bool get _lastTripSettling {
    final pending = _lastTripPendingId;
    return pending != null && pending == _waybills.last?.tripId;
  }

  String get _lastTripFareLabel {
    final fare = _waybills.last?.fare;
    if (fare == null || !fare.contains(RegExp(r'\d'))) {
      return DigitalIslandParts.noAmount;
    }
    return fare;
  }

  void _scheduleLastTripSettle() {
    _lastTripSettleTimer?.cancel();
    final last = _waybills.last;
    final left = last == null
        ? Duration.zero
        : _lastTripSettleTime - DateTime.now().difference(last.issuedAt);
    if (left <= Duration.zero) {
      _lastTripPendingId = null;
      return;
    }
    _lastTripPendingId = last!.tripId;
    _lastTripSettleTimer = Timer(left, () {
      if (!mounted) {
        return;
      }
      // The money is in: show it, and give the driver 5 s to read it.
      _rebuild(() => _lastTripPendingId = null);
      if (_islandFace == _IslandFace.lastTrip) {
        _restartIslandIdle();
      }
    });
  }

  void _openRideHistoryFromIsland() {
    _islandIdleTimer?.cancel();
    _rebuild(() => _islandFace = _IslandFace.hidden);
    pushSingle(
      context,
      MaterialPageRoute<void>(builder: (_) => rideHistoryScreen()),
    );
  }

  void _onRadarSheetDragStart(DragStartDetails details) {
    _sheetPointerStartPos = _panelController.isAttached
        ? _panelController.panelPosition
        : 0;
  }
}
