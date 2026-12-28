part of 'accept_ride.dart';

/// Owner 2026-12-23 (decision 319): what the ride sheet does by itself: it
/// opens at the right moments, says "Trip started" and closes, and shows
/// the radar's and the messages' card. What is sent to the server stays in
/// the trip code; this only calls it.
class _RideSheetControl {
  _RideSheetControl(this._s);

  final _AcceptRideState _s;

  static const opensAfterAccept = Duration(milliseconds: 1500);
  static const _opening = Duration(milliseconds: 550);

  /// As high as the sheet may go, as laid out last: what moves the sheet
  /// must not count with another screen than the one that is shown.
  double? cap;

  /// How far the finger is past the highest place, in pixels.
  final ValueNotifier<double> over = ValueNotifier<double>(0);
  AnimationController? _overBack;

  Timer? _openTimer, _noticeTimer, _doneTimer;
  Completer<void>? _read;

  /// The point the sheet opened itself at (never twice at the same one).
  String? _openedAt;
  bool _openWaiting = false;
  late ActiveRideStage _stageSeen = _s._stage;

  /// When the driver came to the drop-off.
  final ValueNotifier<DateTime?> arrivedAt = ValueNotifier<DateTime?>(null);

  /// The driver turned the radar off for this ride (also before the rider
  /// is in the car).
  bool radarOff = false;

  /// "Radar is off" / "Radar is on" over the buttons; null for none.
  bool? notice;

  /// The small safety button is there: while [notice] stands and until the
  /// white card's own button is back.
  bool smallSafety = false;

  /// Suggestions after the arrival at the pickup; [sent]: what he sent.
  bool suggest = false, sending = false;
  String? sent, sentId;

  /// "Trip started" in the button's place.
  String? done;

  /// Finish trip was held: "Trip finished" shows before the next page.
  bool finishHeld = false;

  /// The rolling button starts at cancel again when this changes.
  int rolls = 0;

  void dispose() {
    _openTimer?.cancel();
    _noticeTimer?.cancel();
    _doneTimer?.cancel();
    if (_read?.isCompleted == false) _read!.complete();
    _overBack?.dispose();
    over.dispose();
    arrivedAt.dispose();
  }

  // --- opening and closing ---------------------------------------------

  /// The screen is there: 1.5 seconds after an accept the sheet opens. A
  /// ride that comes back after a restart stays as it is.
  void start() {
    if (_s.widget.bookedStart) unawaited(_s._showBookedStart());
    _s._ridePanelPosition.addListener(_followPosition);
    _openedAt = _here ? _point : null;
    if (!_s.widget.justAccepted ||
        _s._stage != ActiveRideStage.headingToPickup) {
      return;
    }
    _openTimer = Timer(opensAfterAccept, () {
      // Not over a map he is looking around on.
      if (!_s.mounted || _s._browsing) return;
      // The start sheet is over the ride: it opens when that has gone.
      _openWhenBack = _s._tripCovered;
      if (!_openWhenBack) open();
    });
  }

  bool _openWhenBack = false;

  /// Nothing covers the ride any more.
  void uncovered() {
    if (!_openWhenBack) return;
    _openWhenBack = false;
    if (_s._stage == ActiveRideStage.headingToPickup && !_s._browsing) open();
  }

  /// The driver took the sheet himself.
  void touched() {
    _openTimer?.cancel();
    _openWhenBack = false;
  }

  String get _point =>
      _s._stage == ActiveRideStage.onTrip ? 'on-${_s._stopCursor}' : 'pickup';

  bool get _here => _AcceptRideStateGetters(_s)._arrivalApproachArrived;

  /// After every build and every position: at the pickup, a stop or the
  /// drop-off the sheet opens by itself, once at each.
  void look() {
    if (!_s.mounted || _s._rideLifecycle.terminal) return;
    if (_s._stage != _stageSeen) {
      _stageSeen = _s._stage;
      if (_s._stage == ActiveRideStage.waitingForRider) arrivedAtPickup();
    }
    if (!_here || _openedAt == _point) return;
    _openedAt = _point;
    if (_s._approachKind == ArrivalPointKind.destination) {
      arrivedAt.value = DateTime.now();
    }
    open();
  }

  /// Opens by itself: the approved film's 0.55 s, without a vibration.
  void open() {
    _openTimer?.cancel();
    if (!_s.mounted || _s._rideLifecycle.terminal) return;
    if (_s._incomingOfferOpen) {
      _openWaiting = true;
      return;
    }
    _openWaiting = false;
    if (!_s._ridePanelController.isAttached || done != null) return;
    final target = _s._rideSnapPoint(_s.context);
    if (_s._ridePanelController.panelPosition >= target - .02) return;
    unawaited(
      _s._snapSheet.easeTo(
        target,
        duration: _opening,
        curve: Curves.easeInOutCubic,
      ),
    );
  }

  /// The next-trip offer left: a waiting opening comes now.
  void offerGone() {
    if (_openWaiting) open();
  }

  void close() {
    if (!_s.mounted || !_s._ridePanelController.isAttached) return;
    unawaited(
      _s._snapSheet.easeTo(0, duration: _opening, curve: Curves.easeInOutCubic),
    );
  }

  /// Past the highest place the sheet springs back softly.
  void letGoOver() {
    final from = over.value;
    if (from <= 0) return;
    _overBack?.dispose();
    final back = AnimationController.unbounded(vsync: _s);
    _overBack = back;
    back.addListener(() => over.value = back.value);
    if (MediaQuery.disableAnimationsOf(_s.context)) {
      over.value = 0;
      return;
    }
    unawaited(
      back.animateWith(SpringSimulation(RideSheetRest.spring, from, 0, 0)),
    );
  }

  void holdOver(double pixels) {
    _overBack?.stop();
    over.value = pixels;
  }

  /// A new sheet: the rolling button is at cancel again.
  void _followPosition() {
    final down = _s._ridePanelPosition.value < .002;
    if (down && !_down) rolls++;
    _down = down;
  }

  bool _down = true;

  // --- the held button --------------------------------------------------

  /// The finger stayed long enough (or a screen reader pressed): the same
  /// step as the slide before. Only a step that really happened is
  /// confirmed; a refused one leaves the sheet as it is.
  Future<void> step() async {
    final s = _s;
    final before = (s._stage, s._stopCursor, s._paidStopWait);
    final finishing =
        s._stage == ActiveRideStage.onTrip &&
        !s._paidStopWait &&
        s._stopCursor >= s._stopAddresses.length;
    _AcceptRidePanel(s)._setMapGesturesBlocked(false);
    finishHeld = finishing;
    try {
      await _AcceptRideTrip(s)._advanceRide();
    } finally {
      finishHeld = false;
    }
    if (!s.mounted ||
        finishing ||
        s._rideLifecycle.terminal ||
        before == (s._stage, s._stopCursor, s._paidStopWait)) {
      return;
    }
    suggest = false;
    sent = sentId = null;
    await _confirm(
      before.$1 == ActiveRideStage.waitingForRider
          ? tr.rideHoldStarted
          : s._stopCursor < s._stopAddresses.length
          ? tr.nextStop
          : tr.toDropOff,
    );
    close();
  }

  Future<void> _confirm(String words) async {
    _s._rebuild(() => done = words);
    final read = _read = Completer<void>();
    _doneTimer = Timer(RideDoneButton.stays, read.complete);
    await read.future;
    if (_s.mounted) _s._rebuild(() => done = null);
  }

  /// "Trip finished", once the server and the save have it; then the page
  /// after the trip.
  Future<void> finished() async {
    if (finishHeld) await _confirm(tr.rideHoldFinished);
  }

  // --- the radar ---------------------------------------------------------

  bool get _tripRadar =>
      _s._stage == ActiveRideStage.onTrip &&
      _s._onTripRadarState != _OnTripRadarState.secured;

  bool get radarOn => _tripRadar ? _s._onTripRadarOn : !radarOff;

  void _setRadar(bool on) {
    final s = _s;
    if (_tripRadar) {
      if (s._onTripRadarOn != on) _AcceptRideTripRadar(s)._toggleOnTripRadar();
      s._rebuild(() => radarOff = !on);
    } else {
      s._rebuild(() => radarOff = !on);
      unawaited(s._rideLifecycle.persistNow());
      unawaited(s._serverNext.tellSwitch(on: on));
    }
    // Radar off = offline when the ride is over. Live, the server's own
    // plan says so (NextTripsSwitch); the demo keeps it here.
    if (!LiveDriverServices.active) s.widget.sessionController?.setOnline(on);
  }

  void tapRadar() {
    final on = !radarOn;
    HapticFeedback.lightImpact();
    _setRadar(on);
    _noticeTimer?.cancel();
    // First the beam stops (or starts), then the message comes.
    _noticeTimer = Timer(const Duration(milliseconds: 600), () {
      if (!_s.mounted) return;
      _s._rebuild(() {
        notice = on;
        smallSafety = true;
      });
      final seconds = MediaQuery.accessibleNavigationOf(_s.context)
          ? 10
          : on
          ? 2
          : 3;
      _noticeTimer = Timer(
        RidePushCard.time + Duration(seconds: seconds),
        hideNotice,
      );
    });
  }

  void undoRadar() {
    final was = notice;
    hideNotice();
    if (was != null) _setRadar(!was);
  }

  /// The server did not hear the switch: the button goes back.
  void refused({required bool on}) {
    hideNotice();
    _s._rebuild(() => radarOff = on);
  }

  void hideNotice() {
    _noticeTimer?.cancel();
    if (!_s.mounted || !smallSafety) return;
    if (notice != null) _s._rebuild(() => notice = null);
    _noticeTimer = Timer(RidePushCard.time, () {
      if (_s.mounted) _s._rebuild(() => smallSafety = false);
    });
  }

  // --- the messages ------------------------------------------------------

  /// At the pickup: suggestions, once, where the server has any.
  void arrivedAtPickup() {
    if (_s._chatAlerts == null) return;
    _s._rebuild(() => suggest = true);
  }

  void closeMessages() {
    _s._chatAlerts?.dismiss();
    if (!_s.mounted) return;
    _s._rebuild(() {
      suggest = false;
      sent = sentId = null;
    });
  }

  /// One touch sends the quick reply; the check mark comes when it is sent.
  Future<void> reply(QuickReply reply) async {
    final alerts = _s._chatAlerts;
    if (alerts == null || sending) return;
    final card = alerts.card;
    _s._rebuild(() => sending = true);
    final outcome = await alerts.chat.sendQuickReply(alerts.tripId, reply);
    if (!_s.mounted) return;
    _s._rebuild(() {
      sending = false;
      if (!outcome.ok) return;
      suggest = false;
      sent = reply.textIn(DriverAppTexts.language);
      sentId = reply.id;
    });
    if (!outcome.ok) {
      _AcceptRideLive(_s)._showServerRefusal(outcome.message!);
    } else if (identical(alerts.card, card)) {
      // A newer message of the rider stays.
      alerts.dismiss();
    }
  }
}
