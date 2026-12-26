part of 'home.dart';

extension _HomeMapPanels on _DriverHomeState {
  /// The Radar list takes the sheet away: nothing may move it any more.
  void _stopSheetForList() {
    _homeSheetPositionGuardTimer?.cancel();
    _snapSheet.stopSpring();
  }

  void _onRadarSheetDragUpdate(DragUpdateDetails details) {
    if (!_panelController.isAttached || _outsideRadarOffer != null) {
      return;
    }
    _snapSheet.stopSpring();
    final range =
        _homeExpandedHeight(context) - MoveraSheetMetrics.collapsedHeight;
    if (range <= 0) {
      return;
    }
    final next = (_panelController.panelPosition - details.delta.dy / range)
        .clamp(0.0, 1.0);
    _panelController.panelPosition = next;
  }

  void _onRadarSheetDragEnd(DragEndDetails details) {
    if (_sheetFingerTaken) {
      if (_panelController.isAttached && _outsideRadarOffer == null) {
        unawaited(_springPanelTo(_sheetPointerStartPos));
      }
      return;
    }
    _settleHomeSheet(velocity: details.primaryVelocity ?? 0);
  }

  Widget _radarDragToSheet({required Widget child}) {
    return Listener(
      onPointerDown: (event) {
        _sheetFinger = event.pointer;
        _sheetFingerTaken = false;
        _sheetPointerStartPos = _panelController.isAttached
            ? _panelController.panelPosition
            : 0;
      },
      onPointerUp: (_) => _sheetFinger = null,
      onPointerCancel: (_) {
        _sheetFinger = null;
        _sheetFingerTaken = true;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: _onRadarSheetDragStart,
        onVerticalDragUpdate: _onRadarSheetDragUpdate,
        onVerticalDragEnd: _onRadarSheetDragEnd,
        child: child,
      ),
    );
  }

  /// Owner 2026-12-26: the app goes away in the middle of a drag (an app
  /// switch, a call). The finger is no longer the sheet's, and the sheet
  /// goes back to where it was; it is never left half open. A finger that
  /// has not moved the sheet keeps its tap or its scroll.
  void _letGoOfSheet() {
    final finger = _sheetFinger;
    if (finger == null ||
        !_panelController.isAttached ||
        (_panelController.panelPosition - _sheetPointerStartPos).abs() < .003) {
      return;
    }
    GestureBinding.instance.cancelPointer(finger);
  }

  /// One quiet row of the Home sheet list: line icon, label, and a value
  /// or a chevron when the row opens something.
  Widget _todayRow({
    Key? key,
    required MoveraMark mark,
    required String label,
    String? value,
    Color valueColor = const Color(0xFF111614),
    bool dot = false,
    VoidCallback? onTap,
    bool last = false,
  }) {
    const ink = Color(0xFF111614);
    // From text 1.6 the row grows and the value stands under its label.
    final large = isLargeText(context);
    final words = value == null
        ? null
        : Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          );
    return InkWell(
      key: key,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Color(0xFFEDEFF0))),
        ),
        child: Row(
          children: [
            MoveraLineIcon(mark: mark, size: 20, color: ink),
            const SizedBox(width: 14),
            Expanded(
              child: _rowLabel(
                label,
                const TextStyle(
                  color: ink,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w500,
                ),
                under: words,
              ),
            ),
            if (dot) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: valueColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (words != null && !large) ...[const SizedBox(width: 6), words],
            if (onTap != null)
              const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFB4BBB8),
                  size: 22,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// A row's label with all its words, on a second line where they do not
  /// fit; from text 1.6 [under] stands below it.
  Widget _rowLabel(String label, TextStyle style, {Widget? under}) {
    if (!isLargeText(context)) {
      return KeepWordsText(label, from: 1, style: style);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeepWordsText(label, style: style),
          ?under,
        ],
      ),
    );
  }

  Widget _todayGroup(List<Widget Function(bool last)> rows) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9EA)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) rows[i](i == rows.length - 1),
        ],
      ),
    );
  }

  /// Height of the strip at the very bottom where a finger belongs to the
  /// phone (owner 2026-12-26): the phone's own line, 34 pt on an iPhone
  /// without a home button. Android's gesture strip counts too, up to the
  /// 4 pt under the dock's icons, so it never covers one. A phone without
  /// such a line keeps the 8 pt (about 2 mm) of 2026-12-03.
  static double sheetDeadZone(BuildContext context) {
    final line = MediaQuery.paddingOf(context).bottom;
    if (line <= 0) return 8;
    final gestures = MediaQuery.systemGestureInsetsOf(context).bottom;
    return math.max(8, math.min(math.max(line, gestures), line + 4));
  }

  /// A finger that starts on that strip (the swipe to another app) reaches
  /// neither the sheet's drag nor the dock, however far it goes; only the
  /// start counts. Nothing else changes above it.
  Widget _sheetDeadZoneLayer() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: sheetDeadZone(context),
      child: PointerInterceptor(
        child: const AbsorbPointer(
          key: ValueKey<String>('home-sheet-dead-zone'),
          child: SizedBox.expand(),
        ),
      ),
    );
  }

  Widget _sheetPointer(Widget child) {
    return PointerInterceptor(
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onSheetPointerDown,
        onPointerMove: _onSheetPointerMove,
        onPointerUp: _onSheetPointerEnd,
        onPointerCancel: _onSheetPointerEnd,
        child: child,
      ),
    );
  }

  /// Owner 2026-11-26 ("Pas de confirmation pour aller off"): the Radar
  /// takes the driver offline at once, no "Go offline?" question (its
  /// texts stay in l10n, Rule 21), with the offline sound. An open sheet
  /// comes down by itself ([_goOffline] closes it).
  Future<void> _confirmGoOffline() async {
    if (!mounted || !_isOnline || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    // A Match or Accept already sent is answered first: won, its trip
    // opens; the driver can go offline after that (driver-u131: the
    // island's long press reaches here with an Exclusive Accept out).
    if (_HomeOfferRules(this)._claimInFlight) {
      IslandMessages.show(
        HomeIslandNotices.matching.forRide(
          _HomeOfferRules(this)._claimInFlightId,
        ),
      );
      return;
    }
    unawaited(OnlineSwitchSound.wentOffline());
    await _goOffline();
  }

  /// The radar button with the sheet closed: a long press goes offline;
  /// a tap does what the face says (scanning: go offline, 2026-11-26).
  Widget _radarLongPressOff(Widget radar) => GestureDetector(
    key: const ValueKey<String>('home-radar-long-press'),
    // One haptic only: going offline plays its own (OnlineSwitchSound,
    // follow-up 2026-11-26: the hold gave two).
    onLongPress: () => unawaited(_confirmGoOffline()),
    child: radar,
  );

  /// Trips found for the Home radar, sheet up or down: the same test the
  /// sheet-down face uses for "Trip found · Tap for all".
  bool get _radarTripsFound =>
      _hasRideOffers ||
      _pendingRadarHomeOffers.isNotEmpty ||
      _radarHomeOffers.any(
        (offer) =>
            _homeRadarMatchStates[offer.id] !=
            _HomeRadarMatchState.claimedElsewhere,
      );

  /// Sheet up: the trip list opens over Home with the sheet down, as it
  /// does from the sheet-down radar.
  Future<void> _openTripsFromSheet() async {
    await _HomeMapSheet(this)._radarSheetDown();
    if (mounted) _openRideOffers();
  }

  /// The online radar with the sheet closed (owner correction,
  /// session-2026-11-06 end, 2026-11-28): works like sheet up, only a
  /// 1 s hold (ring) goes offline, no hint. Scanning: a short tap does
  /// nothing. A trip found ("Tap for all", owner 2026-11-28): a tap
  /// still opens the list. Texts stay as they are.
  Widget _sheetDownRadar(Widget orb, {required bool offer}) {
    return RadarHoldOff(
      holdKey: ValueKey<String>(
        offer ? 'home-radar-trip-found-hold' : 'home-radar-sheet-down-hold',
      ),
      tapGoes: false,
      tapHint: false,
      ownHaptics: false,
      onTap: offer ? _openRideOffers : null,
      onHoldStart: _offerPauseOn,
      onHoldEnd: _offerPauseOff,
      semanticsLabel: tr.tapToGoOffline,
      onConfirmed: () => unawaited(_confirmGoOffline()),
      child: orb,
    );
  }

  /// The online radar with the sheet open: "Hold · OFF · Go offline",
  /// like the trip radar. Only a 1 s hold (green ring) goes offline; a
  /// short tap does nothing and shows no hint (owner 2026-11-28,
  /// replaces the 2026-11-26 tap-goes rule). Semantics label unchanged.
  Widget _holdOffRadar() {
    return RadarHoldOff(
      tapGoes: false,
      tapHint: false,
      ownHaptics: false,
      // Same as sheet down (owner 2026-11-28): trips found, a tap opens
      // the trip list; otherwise a tap does nothing.
      onTap: _radarTripsFound ? () => unawaited(_openTripsFromSheet()) : null,
      onHoldStart: _offerPauseOn,
      onHoldEnd: _offerPauseOff,
      semanticsLabel: tr.tapToGoOffline,
      onConfirmed: () => unawaited(_confirmGoOffline()),
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _goOnlinePulseController,
          _radarSweepController,
        ]),
        builder: (context, child) => _buildRadarOrb(
          title: tr.hold,
          status: tr.orbOff,
          subtitle: tr.goOffline,
          active: true,
          offer:
              _hasRideOffers ||
              _radarHomeOffers.isNotEmpty ||
              _pendingRadarHomeOffers.isNotEmpty,
          pulse: _goOnlinePulseController.value,
          sweep: _radarSweepController.value,
        ),
      ),
    );
  }

  /// While offers show, the radar reads "Accept · MATCH" and tapping it
  /// matches the deck's front trip, same as its Match button.
  Widget _acceptRadar(_HomeDirectOffer front) {
    final busy = _homeRadarMatchingOfferId != null;
    return KeyedSubtree(
      key: const ValueKey<String>('home-radar-accept'),
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _goOnlinePulseController,
          _radarSweepController,
          _radarMotionController,
        ]),
        builder: (context, child) => _buildRadarOrb(
          title: busy ? tr.matching : tr.accept,
          status: tr.orbMatch,
          subtitle: busy ? tr.pleaseWait : tr.tapToAccept,
          active: true,
          offer: true,
          pulse: _goOnlinePulseController.value,
          sweep: _radarSweepController.value,
          wedge: _radarWedge(found: true),
          statusPulse: _matchPulse,
          onTap: busy
              ? null
              : () => _HomeOfferRadar(this)._startHomeRadarMatch(front),
        ),
      ),
    );
  }

  Widget _sheetRow({
    required Key key,
    required String asset,
    required String label,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      child: HeightOrMore(
        height: HomeSheetLook.rowHeight,
        from: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: HomeSheetLook.pad),
          child: Row(
            children: [
              HomeSheetIcon(asset),
              const SizedBox(width: HomeSheetLook.gap),
              Expanded(
                child: _rowLabel(
                  label,
                  HomeSheetLook.rowStyle,
                  under: trailing,
                ),
              ),
              if (trailing != null && !isLargeText(context)) ...[
                const SizedBox(width: 8),
                // At the right edge; the label keeps the rest of the line.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.36,
                  ),
                  child: trailing,
                ),
              ],
              // 18 between a value and the arrow, as in the picture.
              SizedBox(width: trailing == null ? 8 : 17),
              const HomeSheetChevron(),
            ],
          ),
        ),
      ),
    );
  }

  /// Home sheet, open: "Today", then one band with driving time,
  /// Performance and the latest waybill. Each row opens its details.
  List<Widget> _todayList() {
    final performance = DriverPerformanceConfig.current;
    final showPerformance =
        performance.showRating ||
        performance.showAcceptanceRate ||
        performance.showCancellationRate;
    return [
      // Contract v0.17.0 (owner group 2 items 2, 3 and 9): "Important
      // reminders (N)" first (live builds; the demo has none).
      _HomeAccount(this)._remindersBox(),
      // Contract v0.10.0 §19: the Content page's driver-home and
      // driver-event texts (live builds; the demo has none).
      for (final item in DriverContentStore.instance.home)
        DriverContentCard(item: item, onHomeSheet: true),
      HomeSheetSection(tr.rightNow),
      HomeSheetBand(
        child: Column(
          children: [
            DrivingTimeRow(
              clock: DrivingTimeClock.instance,
              // SV: the seconds run only while the clock counts (driving
              // to the pickup or on the trip), not while just online.
              running: _isOnline && DrivingTimeClock.instance.running,
              onTap: _openDrivingTime,
            ),
            // Contract 0.18.185: no Cash rides switch here any more; cash
            // is always on (locked row in Ride preferences).
            if (showPerformance) ...[
              const HomeSheetLine(),
              _sheetRow(
                key: const ValueKey<String>('home-sheet-performance'),
                asset: AppAssets.homeBoldMedal,
                label: tr.performance,
                onTap: _openPerformance,
              ),
            ],
            const HomeSheetLine(),
            ValueListenableBuilder<WaybillRecord?>(
              valueListenable: _waybills.lastListenable,
              // Owner 2026-11-26: a last trip restored after a restart
              // holds only the island's amount: no waybill to open.
              builder: (context, last, _) {
                final lastWaybill = last == null || last.restoredAmountOnly
                    ? null
                    : last;
                return _sheetRow(
                  key: const ValueKey<String>('home-sheet-last-waybill'),
                  asset: AppAssets.homeBoldReceipt,
                  label: tr.latestWaybill,
                  trailing: lastWaybill == null
                      ? Text(
                          tr.noneYet,
                          maxLines: isLargeText(context) ? null : 1,
                          overflow: isLargeText(context)
                              ? null
                              : TextOverflow.ellipsis,
                          style: HomeSheetLook.valueStyle,
                        )
                      : null,
                  onTap: lastWaybill == null
                      ? null
                      : () => showMoveraWaybillSheet(
                          context,
                          lastWaybill,
                          title: tr.latestWaybill,
                        ),
                );
              },
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _openDetailsSheet({
    required String title,
    required List<Widget Function(bool last)> rows,
    String? note,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        // SV: the Driving time sheet has five rows (+ Break); on a small
        // phone the default sheet height is too short, so the rows scroll.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: KeepWordsText(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _HomeMapSheet._sheetInk,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _todayGroup(rows),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                  child: Text(
                    note,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _HomeMapSheet._sheetSub,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPerformance() {
    final performance = DriverPerformanceConfig.current;
    unawaited(
      _openDetailsSheet(
        title: tr.performance,
        rows: [
          if (performance.showRating)
            (last) => _todayRow(
              mark: MoveraMark.star,
              label: tr.rating,
              value: performance.ratingLabel,
              last: last,
            ),
          if (performance.showAcceptanceRate)
            (last) => _todayRow(
              mark: MoveraMark.check,
              label: tr.acceptance,
              value: performance.acceptanceLabel,
              last: last,
            ),
          if (performance.showCancellationRate)
            (last) => _todayRow(
              mark: MoveraMark.close,
              label: tr.cancellation,
              value: performance.cancellationLabel,
              last: last,
            ),
        ],
      ),
    );
  }
}
