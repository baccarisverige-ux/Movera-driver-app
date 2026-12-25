part of 'home.dart';

// Driver group 3 (owner decisions 1–3, G3-R1, R2, R5; contract v0.18.4
// §29 `driverHome`): what Home tells the driver about going online.
// - One reason card above the radar (never over Go online) instead of
//   snackbars: the server's refusal, the one-time battery saver warning.
// - Location off, not allowed or approximate: a reminder in the Home sheet,
//   which opens by itself (owner 2026-12-25).
// - Owner 2026-10-31 ("new set offline message"): set offline without
//   asking, the Home sheet shows the "You're offline" card in place of its
//   icons (real reason, Check my phone, Go online, OK) for 2 minutes.
// - "Starting the server…" while going online waits more than 5 s.
// - "You are not eligible to drive in this area" when the server says the
//   driver is outside his zones (once per entry).

/// One reason on the card; [id] tells which one it is.
class _HomeReason {
  const _HomeReason(
    this.id,
    this.text, {
    this.onTap,
    this.closable = false,
    this.tone = HomeReasonTone.problem,
  });

  final String id;
  final String text;
  final VoidCallback? onTap;
  final bool closable;
  final HomeReasonTone tone;
}

/// The gate's own state on Home (extensions carry no fields).
class _HomeGateState {
  /// The reason card above the radar.
  _HomeReason? reason;

  /// Decision 2: Home's location read says location is off or not allowed.
  Object? locationBlock;

  /// The location reminder in the Home sheet; the sheet opened for it.
  PhoneReminder? location;
  bool locationSheetOpened = false;

  /// The sheet opened for "Update Movera to continue".
  bool updateSheetOpened = false;
  Timer? slowServerTimer;
  bool slowServerShown = false;

  /// The Go online under way: an answer to an earlier one counts no more.
  Future<String?>? onlineAnswer;
  VoidCallback? areaListener;
  VoidCallback? setOfflineListener;

  /// "You're offline" is one of the sheet's reminders; it goes after
  /// [HomeOfflineCard.showsFor].
  bool offlineCard = false;
  Timer? offlineCardTimer;

  /// The card's reason for a held forced offline (`_offlineHeld`), shown
  /// once the driver is really offline.
  VoidCallback? offlineHeldNotice;

  /// The `offlineAt` the card was shown for on open.
  DateTime? offlineSeenAt;
}

/// Decision 2: the battery saver warning is shown once per install.
const String _batterySaverWarnedPref = 'g3_battery_saver_warned';

extension _HomeOnlineGate on _DriverHomeState {
  void _startOnlineGate() {
    final area = _gate.areaListener = _onAreaChanged;
    final setOffline = _gate.setOfflineListener = _onSetOfflineNotice;
    DriverAreaWatch.instance.addListener(area);
    MinAppVersion.mustUpdate.addListener(_onMustUpdate);
    DriverSetOfflineNotice.instance.addListener(setOffline);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onSetOfflineNotice();
      _onAreaChanged();
    });
  }

  /// This app became too old, or is fine again: never during a trip
  /// (DriverContentGate). Online he goes offline, as Home does it.
  void _onMustUpdate() {
    if (!mounted) return;
    final must = MinAppVersion.mustUpdate.value;
    if (!must) _gate.updateSheetOpened = false;
    if (must && (_isOnline || _isGoingOnline)) {
      unawaited(_goOffline(notice: false));
    } else {
      _rebuild(() {});
    }
  }

  void _stopOnlineGate() {
    MinAppVersion.mustUpdate.removeListener(_onMustUpdate);
    _gate.slowServerTimer?.cancel();
    _gate.offlineCardTimer?.cancel();
    if (_gate.areaListener case final listener?) {
      DriverAreaWatch.instance.removeListener(listener);
    }
    if (_gate.setOfflineListener case final listener?) {
      DriverSetOfflineNotice.instance.removeListener(listener);
    }
  }

  /// From Go online: location off or not allowed keeps the driver offline
  /// (decision 2); otherwise the last refusal or notice goes, and battery
  /// saver warns once; Android 13+ asks for notifications once (D14-7).
  bool _blocksOnline() {
    if (_locationBlocksOnline()) return true;
    DriverSetOfflineNotice.instance.clear();
    _clearReason();
    unawaited(_warnBatterySaverOnce());
    if (_driverLocationService is DriverLocationService) {
      unawaited(DriverLocationService.requestNotificationsOnce());
    }
    return false;
  }

  void _showReason(_HomeReason reason) {
    if (!mounted) return;
    _rebuild(() => _gate.reason = reason);
  }

  void _clearReason([String? id]) {
    if (!mounted || _gate.reason == null) return;
    if (id != null && _gate.reason?.id != id) return;
    _rebuild(() => _gate.reason = null);
  }

  // Location (decision 2).

  /// What Home's own location read said: off, not allowed, approximate.
  void _locationFailed(Object error) {
    // A read is only asked of a phone whose location is on and allowed:
    // no answer in time is a slow position, not "location is off".
    if (error is TimeoutException) {
      _locationWorks();
      return;
    }
    if (error is! DriverLocationException &&
        error is! LocationServiceDisabledException) {
      return;
    }
    _gate.locationBlock = error;
    _remindLocation(error);
  }

  /// Location is on and allowed again (a position arrived, or the phone
  /// says so): the reminder goes at once.
  void _locationWorks() {
    _gate.locationBlock = null;
    if (_gate.location == null) return;
    _gate.locationSheetOpened = false;
    if (mounted) _rebuild(() => _gate.location = null);
  }

  /// Owner 2026-12-25 (location-reminder.png): location off, not allowed or
  /// only approximate is a reminder in the Home sheet, no box on the map.
  /// The sheet opens by itself once ([_openReminderSheet]); with [open] (he
  /// touched the radar) every time.
  void _remindLocation(Object? block, {bool open = false}) {
    if (!mounted) return;
    _rebuild(() => _gate.location = _locationReminder(block));
    if (!open) return;
    _gate.locationSheetOpened = true;
    _HomeAccount(this)._showReminders();
  }

  PhoneReminder _locationReminder(Object? block) => switch (block) {
    PreciseLocationRequiredException() => PhoneReminder(
      text: tr.preciseLocationOff,
      action: tr.settings,
      onFix: () => unawaited(DriverLocationService.openSettings()),
    ),
    LocationPermissionDeniedException(forever: true) => PhoneReminder(
      text: tr.locationBlockedSettings,
      action: tr.settings,
      onFix: () => unawaited(DriverLocationService.openSettings()),
    ),
    LocationPermissionDeniedException() => PhoneReminder(
      text: tr.locationNotAllowed,
      action: tr.allowLocation,
      onFix: () {
        DriverLocationService.allowPrompt();
        if (mounted) unawaited(_HomeMapSheet(this)._startDriverLocation());
      },
    ),
    _ => PhoneReminder(
      text: tr.locationRequired,
      action: tr.locationOpenSettings,
      onFix: () => unawaited(DriverLocationService.openLocationSettings()),
    ),
  };

  bool get _locationWantsSheet =>
      _gate.location != null && !_gate.locationSheetOpened;

  bool get _updateWantsSheet =>
      MinAppVersion.mustUpdate.value && !_gate.updateSheetOpened;

  bool get _offlineWantsSheet =>
      _offlineCardShown && !DriverSetOfflineNotice.instance.opened;

  /// Once per time location is missing and once per time he was set offline
  /// (both together: once), never over a ride or an offer: it waits for them.
  void _openReminderSheet() {
    if (!_locationWantsSheet && !_offlineWantsSheet && !_updateWantsSheet) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_locationWantsSheet && !_offlineWantsSheet && !_updateWantsSheet ||
          !_liveVisible ||
          !_panelController.isAttached ||
          ModalRoute.of(context)?.isCurrent == false ||
          !isAccountActivated ||
          _driverSession.isSuspended ||
          _driverSession.activeTripId != null ||
          _HomeRecovery(this)._rideOpening ||
          _offerUp) {
        return;
      }
      _gate.updateSheetOpened = MinAppVersion.mustUpdate.value;
      if (_gate.location != null) _gate.locationSheetOpened = true;
      if (_offlineCardShown) DriverSetOfflineNotice.instance.opened = true;
      _HomeAccount(this)._showReminders();
    });
  }

  /// An offer (or a booked ride's sheet) is on Home.
  bool get _offerUp =>
      _isOnline &&
      (_hasRideOffers ||
          _radarHomeOffers.isNotEmpty ||
          _outsideRadarOffer != null ||
          _HomeReservation(this)._reservationUp);

  /// Decision 2: location off or not allowed blocks Go online before the
  /// server is asked; Home tries to read it again at once.
  bool _locationBlocksOnline() {
    final block = _gate.locationBlock;
    if (block == null) return false;
    if (_driverLocationService is DriverLocationService) {
      unawaited(_askPhoneAgain(goOnline: true));
      return true;
    }
    _remindLocation(block, open: true);
    unawaited(_HomeMapSheet(this)._startDriverLocation());
    return true;
  }

  /// He may have been in Settings (owner 2026-12-25: "change to always, the
  /// notification doesn't disappear"): the phone itself says it now, no
  /// position is waited for. With [goOnline] he touched the radar.
  Future<void> _askPhoneAgain({bool goOnline = false}) async {
    if (_driverLocationService is! DriverLocationService ||
        !goOnline && _gate.location == null) {
      return;
    }
    final block = await DriverLocationService.locationBlock();
    if (!mounted) return;
    if (block == null) {
      _locationWorks();
      // The stream that failed runs again now, not after the first read.
      if (_liveVisible && _driverLocationSubscription == null) {
        _HomeMapSheet(this)._listenToDriverLocation();
      }
      if (goOnline && !_isOnline && !_isGoingOnline) _goOnline();
      return;
    }
    _gate.locationBlock = block;
    _remindLocation(block, open: goOnline);
    if (goOnline) unawaited(_HomeMapSheet(this)._startDriverLocation());
  }

  /// Decision 2: battery saver on (where the phone tells) warns once per
  /// install; going online goes on.
  Future<void> _warnBatterySaverOnce() async {
    if (_driverLocationService is! DriverLocationService) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_batterySaverWarnedPref) ?? false) return;
      if (!await Battery().isInBatterySaveMode) return;
      await prefs.setBool(_batterySaverWarnedPref, true);
    } catch (_) {
      // Browsers and some phones cannot tell: nothing to warn about.
      return;
    }
    if (!mounted || _gate.reason != null) return;
    _showReason(
      _HomeReason(
        'battery-saver',
        tr.batterySaverWarning,
        closable: true,
        tone: HomeReasonTone.warning,
      ),
    );
  }

  // The server's answer.

  /// Going online was refused: the reason stays on the card until the
  /// next try (owner: no 6 s snackbar). A tap opens the reminders, where
  /// each fix is.
  void _showServerRefusal(String message) {
    // 426: the reminder says it, with its button.
    if (MinAppVersion.mustUpdate.value) {
      _HomeAccount(this)._showReminders();
      return;
    }
    if (message == tr.locationRequired || message == tr.preciseLocationOff) {
      final block = LiveDriverServices.instance?.presence.position.blocked;
      _gate.locationBlock = block;
      _remindLocation(block, open: true);
      return;
    }
    _showReason(
      _HomeReason(
        'server-refusal',
        message,
        onTap: _HomeAccount(this)._showReminders,
        closable: true,
      ),
    );
  }

  /// G3-R1: the profile read every 60 s says the server set the driver
  /// offline (no position for `autoOffline.noFixMinutes`, or an admin).
  void _checkServerSetOffline(DriverAccountSession session) {
    final presence = LiveDriverServices.instance?.presence;
    final account = session.account;
    if (presence == null || account == null || !_driverSession.isOnline) {
      return;
    }
    if (!presence.serverSetOffline(
      onlineStatus: account.onlineStatus,
      version: account.version,
    )) {
      return;
    }
    unawaited(_goOffline(notice: false));
    _explainServerOffline(session);
  }

  /// Why the server set him offline: `Driver.offlineReason` (+ note) of the
  /// profile (contract v0.18.6, owner "Send the real reason"), read only
  /// when sent (an older server: "Movera set you offline").
  void _explainServerOffline(DriverAccountSession session) {
    final account = session.account;
    _showServerReason(
      DriverOfflineReason.fromServer(account?.offlineReason) ??
          DriverOfflineReason.movera,
      note: account?.offlineNote,
    );
    if (account?.offlineAt case final at?) _gate.offlineSeenAt = at;
  }

  /// The card with a server reason; the counts are the zone's settings,
  /// as the server's (contract: minutes = noFixMinutes, count =
  /// missedExclusive).
  void _showServerReason(DriverOfflineReason reason, {String? note}) {
    DriverSetOfflineNotice.instance.show(
      reason: reason,
      count: switch (reason) {
        DriverOfflineReason.noPosition =>
          LiveDriverServices.instance?.config.current?.noFixMinutes,
        DriverOfflineReason.missedOffers =>
          DriverOfferRules.current.autoOfflineAfter,
        _ => null,
      },
      note: reason == DriverOfflineReason.vehicleBlocked ? note : null,
    );
  }

  /// Contract v0.18.6: the app opens (or comes back) offline and the
  /// server set him offline a short while ago (a push "You were set
  /// offline" brought him here): the card says why, once per time.
  void _serverOfflineOnOpen(DriverAccountSession session) {
    final account = session.account;
    final told = DriverOfflineReason.fromServer(account?.offlineReason);
    final at = account?.offlineAt;
    if (told == null ||
        at == null ||
        account?.onlineStatus != 'offline' ||
        _driverSession.isOnline ||
        _isGoingOnline ||
        _gate.offlineSeenAt == at ||
        _alreadyShownFor(at) ||
        DateTime.now().difference(at).abs() > serverOfflineFresh) {
      return;
    }
    _gate.offlineSeenAt = at;
    _showServerReason(told, note: account?.offlineNote);
  }

  /// Checker MEDIUM 1: the app showed the card itself (missed offers, a
  /// restart) and the server's offlineAt is from that same moment or
  /// later: the same offline, not told twice.
  bool _alreadyShownFor(DateTime at) {
    final shown = DriverSetOfflineNotice.instance.shownAt;
    return shown != null &&
        !at.isBefore(shown.subtract(const Duration(seconds: 10)));
  }

  /// How long after the server set him offline the card still comes when
  /// the app opens.
  static const serverOfflineFresh = Duration(minutes: 30);

  /// The notice changed: the "You're offline" reminder comes (for
  /// [HomeOfflineCard.showsFor]) or goes.
  void _onSetOfflineNotice() {
    if (!mounted) return;
    final notice = DriverSetOfflineNotice.instance;
    if (!notice.value) {
      _gate.offlineCardTimer?.cancel();
      _gate.offlineCardTimer = null;
      if (_gate.offlineCard) _rebuild(() => _gate.offlineCard = false);
      return;
    }
    if (_driverSession.isOnline || _isGoingOnline) {
      notice.clear();
      return;
    }
    _gate.offlineCardTimer?.cancel();
    _gate.offlineCardTimer = Timer(HomeOfflineCard.showsFor, notice.clear);
    _rebuild(() => _gate.offlineCard = true);
  }

  /// "You're offline" is in the sheet.
  /// Not while the radar must say HOLD, REST or paused: that is the
  /// reason then.
  bool get _offlineCardShown =>
      _gate.offlineCard &&
      !_isOnline &&
      !_HomeMapSheet(this)._homeSheetInactive &&
      !_driverSession.isSuspended &&
      _HomeAccount(this)._onlineHold() == null;

  /// It, for the Home sheet's reminders; null when there is none.
  OfflineReminder? _offlineReminder() {
    if (!_offlineCardShown) return null;
    final notice = DriverSetOfflineNotice.instance;
    return OfflineReminder(
      reason: offlineReasonText(notice),
      onOk: notice.clear,
      // Checker MEDIUM 2: no second prompt; the check already ran the
      // guarded one, Home only reads the location again.
      onLocationFixed: () {
        if (!mounted) return;
        unawaited(_HomeMapSheet(this)._startDriverLocation());
      },
    );
  }

  // Outside his zones (G3-R2).

  void _onAreaChanged() {
    if (!mounted) return;
    final zones = DriverAreaWatch.instance.take();
    if (zones == null) return;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => MoveraDialogTheme(
          child: AlertDialog(
            key: const ValueKey<String>('home-outside-area'),
            title: WholeWordsText(tr.outsideAreaTitle),
            content: Text(tr.outsideAreaBody(zones.join(', '))),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(tr.outsideAreaOk),
              ),
            ],
            // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
            scrollable: isLargeText(context),
          ),
        ),
      ),
    );
  }

  /// v0.18.4 `auth.slowStart` covers going online: after
  /// `showAfterSeconds` (5 s) without the server's answer, "Starting the
  /// server…" says why the driver waits (up to 60 s).
  /// While the phone still looks for its position the same place says
  /// "Location updating…"; the server's 5 s start when it is found.
  void _serverWaitStarted() {
    _serverWaitEnded();
    _gate.slowServerTimer = Timer(SlowServerNote.defaultShowAfter, () {
      if (mounted) _rebuild(() => _gate.slowServerShown = true);
    });
  }

  void _serverWaitEnded() {
    _gate.slowServerTimer?.cancel();
    _gate.slowServerTimer = null;
    if (mounted && _gate.slowServerShown) {
      _rebuild(() => _gate.slowServerShown = false);
    }
  }

  /// Go online waits for the position, and the note says so.
  bool get _tellsPositionWait =>
      _gate.slowServerShown &&
      (LiveDriverServices.instance?.presence.position.looking ?? false);

  /// It may look for long: a tap on the radar ends it.
  VoidCallback? get _stopLooking => _tellsPositionWait ? _goOffline : null;

  // Layout.

  /// The card and "Starting the server…", above the radar.
  Widget _reasonLayer() {
    _openReminderSheet();
    final reason = _gate.reason;
    final looking = _tellsPositionWait;
    final slow = _gate.slowServerShown && !looking;
    // Decision 274: the car on the map stands on an old place.
    final oldPlace =
        reason == null && (looking || _HomeStartPosition(this)._tellsOldPlace);
    if (reason == null && !slow && !oldPlace) return const SizedBox.shrink();
    // It would look out behind the booked ride's sheet.
    if (_offerUp) return const SizedBox.shrink();
    return Positioned(
      left: 16,
      right: 16,
      // Over the radar and the map buttons beside it, so Go online (and
      // recenter, safety) is never covered, and over the bell (live test
      // 2026-10-30: the location card covered it).
      bottom: math.max(
        MoveraSheetMetrics.collapsedHeight -
            50 +
            HomeOfferSheet.orbSize +
            14 +
            _homeMapButtonSize,
        HomeMapButtonLayout.reasonBottom,
      ),
      child: ValueListenableBuilder<double>(
        valueListenable: _panelSlidePosition,
        builder: (context, position, child) =>
            position > 0.05 ? const SizedBox.shrink() : child!,
        // As wide as its note on every phone, not only on the iPhone.
        child: Center(
          child: PointerInterceptor(
            child: Column(
              key: const ValueKey<String>('home-reason-layer'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (reason != null)
                  HomeReasonCard(
                    key: ValueKey<String>('home-reason-${reason.id}'),
                    text: reason.text,
                    onTap: reason.onTap,
                    tone: reason.tone,
                    onClose: reason.closable ? () => _clearReason() : null,
                  ),
                if (oldPlace)
                  _notePill(
                    key: const ValueKey<String>('home-location-updating'),
                    text: tr.locationUpdatingEllipsis,
                  ),
                if (slow)
                  Padding(
                    padding: EdgeInsets.only(
                      top: reason == null && !oldPlace ? 0 : 8,
                    ),
                    child: _notePill(
                      key: const ValueKey<String>('home-slow-server'),
                      text: tr.authStartingServer,
                      leading: const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF7D898F),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A small white note above the radar.
  Widget _notePill({required Key key, required String text, Widget? leading}) =>
      DecoratedBox(
        key: key,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8)],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Semantics(
            liveRegion: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading, const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: Color(0xFF1D2427),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
