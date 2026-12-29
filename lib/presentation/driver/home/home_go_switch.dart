part of 'home.dart';

// New Year designs 22, 25 and 27 (owner approved 29 Dec 2026,
// plan/NEW-YEAR-DESIGN.md): going offline with the sheet up. A tap on the
// red button: the slow low thump; the driver is offline at once, as
// before (the server is told, the feed closes, no offer can come). The
// button lets "OFF" fade out and turns its small loading circle; when it
// ends the red button disappears (today's offline sound starts then);
// then the sheet slides down and the blue "Go" comes down on top of the
// sheet and stops in its place.

class _GoSwitchState {
  /// The red button's going-offline look is playing.
  bool stopping = false;

  /// "Go" rides down on the sheet's top edge.
  bool riding = false;

  /// Today's offline sound was played for this going offline.
  bool sounded = false;

  /// "Go" was tapped: today's online sound is due when "ON" shows up.
  bool onlineSoundDue = false;

  /// The sheet comes down even if the button never says it is gone (a
  /// covered Home pauses its animation).
  Timer? watchdog;
}

/// One per Home state (kept out of home.dart: its size budget).
final _goSwitches = Expando<_GoSwitchState>('go-switch');

extension _HomeGoSwitch on _DriverHomeState {
  _GoSwitchState get _goSwitch => _goSwitches[this] ??= _GoSwitchState();

  bool get _goStopping => _goSwitch.stopping;
  bool get _goRiding => _goSwitch.riding;

  /// The red button was tapped and the driver may go offline.
  Future<void> _goOfflineFromRedButton() async {
    unawaited(OnlineSwitchSound.tapped());
    final sheetUp = _mainPanelPosition > 0.04 || isPanelOpen;
    if (!sheetUp) {
      // No sheet to bring down: as before.
      unawaited(OnlineSwitchSound.wentOffline());
      await _goOffline();
      return;
    }
    _goSwitch.watchdog?.cancel();
    _rebuild(() {
      _goSwitch
        ..stopping = true
        ..riding = false
        ..sounded = false;
    });
    _goSwitch.watchdog = Timer(
      HomeGoLook.stopping + const Duration(seconds: 1),
      () {
        if (!mounted || !_goSwitch.stopping) return;
        _goStopVanishing();
        unawaited(_goStopped());
      },
    );
    await _goOffline(sheetDown: false);
  }

  /// The red button starts to disappear: today's offline sound (design 27).
  void _goStopVanishing() {
    if (!_goSwitch.stopping || _goSwitch.sounded) return;
    _goSwitch.sounded = true;
    unawaited(OnlineSwitchSound.wentOffline());
  }

  /// The red button is gone: the sheet slides down with "Go" on its top
  /// edge, then "Go" stays in its place.
  Future<void> _goStopped() async {
    _goSwitch.watchdog?.cancel();
    if (!mounted || !_goSwitch.stopping) return;
    _rebuild(() {
      _goSwitch
        ..stopping = false
        ..riding = true;
    });
    // The radar list closes on going offline; its sheet is not mounted.
    if (!showRideRequests) {
      await _HomeMapSheet(this)._radarSheetDown();
    }
    if (!mounted || !_goSwitch.riding) return;
    _rebuild(() => _goSwitch.riding = false);
  }

  /// Going online (a tap on "Go"): ends a going-offline look still
  /// playing; the online sound becomes due.
  void _goSwitchReset() {
    _goSwitch
      ..watchdog?.cancel()
      ..stopping = false
      ..riding = false
      ..onlineSoundDue = true;
  }

  /// Design 27: "ON" shows up: today's online sound, once, only after a
  /// tap on "Go" (never when the radar comes back by itself: the trace's
  /// radar_on detector, contract v0.18.193).
  void _goOnShown() {
    if (!_goSwitch.onlineSoundDue || !_isOnline) return;
    _goSwitch.onlineSoundDue = false;
    unawaited(OnlineSwitchSound.wentOnline());
  }

  /// Going offline (refused, stopped or tapped off): no online sound due.
  void _goOnlineSoundCancel() => _goSwitch.onlineSoundDue = false;

  /// How far "Go" stands above its place while it rides the sheet down:
  /// the open part of the sheet ([position] of the panel's range).
  double _goRideLift(double position) {
    if (!_goSwitch.riding) return 0;
    final range =
        _homeExpandedHeight(context) - MoveraSheetMetrics.collapsedHeight;
    return range <= 0 ? 0 : position.clamp(0.0, 1.0) * range;
  }

  void _disposeGoSwitch() => _goSwitch.watchdog?.cancel();
}
