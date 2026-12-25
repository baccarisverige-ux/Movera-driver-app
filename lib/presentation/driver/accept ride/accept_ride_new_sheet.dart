part of 'accept_ride.dart';

/// Owner 2026-12-23 (decision 319): the ride sheet in two layers. The upper
/// part (head, where to, the way, the white card, the waybill) slides
/// behind the lower part with the buttons.
extension _AcceptRideNewSheet on _AcceptRideState {
  RideSheetSizes get _sizes => RideSheetSizes(context);

  double _openness(double pos) {
    // A spring ends a hair from its place.
    if (pos < .002) return 0;
    final small = _sizes.small;
    final height =
        small +
        pos * (_AcceptRidePanel(this)._rideExpandedHeight(context) - small);
    return _sizes
        .openness(
          height,
          math.min(
            _AcceptRidePanel(this)._rideMiddleTotal(context),
            _AcceptRidePanel(this)._rideExpandedHeight(context),
          ),
        )
        .clamp(0.0, 1.0);
  }

  // --- the head ----------------------------------------------------------

  RideSheetHeadline get _headline {
    String two(int v) => v.toString().padLeft(2, '0');
    String clock(DateTime at) => '${two(at.hour)}:${two(at.minute)}';
    final arrived = _sheet.arrivedAt.value;
    final (time, way) = _countingWait
        ? (
            '${two(_waitSeconds ~/ 60)}:${two(_waitSeconds % 60)}',
            [tr.waitingTime],
          )
        : arrived != null && _approachKind == ArrivalPointKind.destination
        ? (clock(arrived), [tr.rideSheetArrived])
        : _wayLeft(clock);
    return RideSheetHeadline(
      time: time,
      way: way,
      paidInCash: _AcceptRidePayment(this)._paidByCashNow,
      name: _firstName,
    );
  }

  (String, List<String>) _wayLeft(String Function(DateTime) clock) {
    final server = _AcceptRidePickup(this)._serverEta;
    final now = DateTime.now();
    if (server != null) {
      return (
        clock(now.add(Duration(minutes: server.minutes))),
        [
          server.isStale
              ? tr.etaLastKnown(server.minutesLabel)
              : server.minutesLabel,
          server.distanceLabel,
        ],
      );
    }
    final road = _routeDurationSeconds;
    if (road == null) return ('--:--', [tr.enRoute]);
    final left = road * (1 - (_navigation.routeFraction ?? 0));
    final minutes = math.max(1, (left / 60).ceil());
    final meters = _remainingMeters;
    return (
      clock(now.add(Duration(minutes: minutes))),
      [
        '$minutes min',
        if (meters != null) TripEta.formatDistance(meters.round()),
      ],
    );
  }

  /// Who is driven, in one word; a guest ride says the guest.
  String get _firstName => _passengerName.trim().split(RegExp(r'\s+')).first;

  // --- the upper part ----------------------------------------------------

  Widget _buildRidePanel() {
    final sizes = _sizes;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureSheet();
      _sheet.look();
    });
    // The empty vertical drag keeps a sheet drag in the gesture arena, so a
    // tap under it gives way; TripSheetMotion moves the sheet itself.
    return GestureDetector(
      onVerticalDragUpdate: (_) {},
      child: ListenableBuilder(
        listenable: Listenable.merge([_ridePanelPosition, _sheet.over]),
        child: ListenableBuilder(
          listenable: Listenable.merge([
            _chatAlerts,
            _chatAlerts?.thread,
            OfflineAfterTrips.pending,
          ]),
          builder: (context, _) => _sheetBody(),
        ),
        builder: (context, body) {
          final open = _openness(_ridePanelPosition.value);
          return Transform.translate(
            offset: Offset(0, -RideSheetRest.stretch(_sheet.over.value)),
            child: RideLetters(
              child: DecoratedBox(
                key: const ValueKey<String>('active-ride-panel'),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(RideSheet.corner),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 8,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    KeyedSubtree(
                      key: ValueKey<String>('active-ride-panel-${_stage.name}'),
                      child: const SizedBox.shrink(),
                    ),
                    Positioned.fill(
                      top: sizes.head,
                      child: Opacity(
                        opacity: open,
                        child: TickerMode(
                          enabled: open > 0,
                          child: IgnorePointer(
                            ignoring: open < .5,
                            child: ExcludeSemantics(
                              excluding: open < .5,
                              child: body,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: sizes.head,
                      child: Opacity(
                        opacity: open,
                        child: RideHeadEdge(scroll: _tripMotion.fullScroll),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          _navigation,
                          _sheet.arrivedAt,
                        ]),
                        builder: (context, _) => KeyedSubtree(
                          key: ValueKey<String>(
                            open < .5
                                ? 'active-ride-compact-dock'
                                : 'active-ride-expanded-header',
                          ),
                          child: _sheetHead(open),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sheetHead(double open) => RideSheetHead(
    open: open,
    sizes: _sizes,
    line: _headline,
    onTap: () {
      _sheet.touched();
      if (open >= .5) {
        unawaited(_snapSheet.springTo(0, noOvershoot: true));
        return;
      }
      HapticFeedback.lightImpact();
      _AcceptRidePanel(this)._showRideMiddle();
    },
    onSearch: _AcceptRidePanel(this)._openDestinationPicker,
    onMenu: () => _rideScaffoldKey.currentState?.openDrawer(),
    onSettings: _AcceptRidePanel(this)._openTripSettings,
  );

  Widget _sheetBody() => ColoredBox(
    color: RideSheet.grey,
    child: PullUpEndGate(
      open: () => _tripMotion.atTop.value,
      covered: _sizes.foot,
      child: ScrollConfiguration(
        behavior: const MoveraScrollBehavior(stretch: false),
        // Scrolls only when the sheet is as high as it goes and there is more
        // (a small phone, large text, the trip's details).
        child: ValueListenableBuilder<bool>(
          valueListenable: _tripMotion.atTop,
          builder: (context, atTop, child) => SingleChildScrollView(
            key: _fullScrollKey,
            controller: _tripMotion.fullScroll,
            physics: atTop
                ? const ClampingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: _sizes.foot),
            child: child,
          ),
          child: NotificationListener<SizeChangedLayoutNotification>(
            onNotification: (_) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _measureSheet(),
              );
              return true;
            },
            child: SizeChangedLayoutNotifier(
              child: Column(
                key: _fullContentKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _sheetRows(),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  List<RidePin> get _pinsLeft {
    final stops = [
      for (
        var i = _stage == ActiveRideStage.onTrip ? _stopCursor : 0;
        i < _stopAddresses.length;
        i++
      )
        RidePin.stop,
    ];
    if (_stage == ActiveRideStage.onTrip) return [...stops, RidePin.dropoff];
    // On the way to the pickup the line ends there, as drawn; a ride with
    // stops shows the whole way that is left.
    return [
      RidePin.pickup,
      if (stops.isNotEmpty) ...[...stops, RidePin.dropoff],
    ];
  }

  List<Widget> _sheetRows() {
    final where = shortRideAddress(
      _stage == ActiveRideStage.waitingForRider
          ? _pickupAddress
          : _nextStopAddress,
    );
    final pins = _pinsLeft;
    final notes = _sheetNotes();
    final waybill = _waybills.current;
    // A short phone: less air, so that the white card is in sight.
    final short = MediaQuery.sizeOf(context).height < 640;
    final long = _tripBarInstruction.length > 40;
    final (size, line) = long
        ? (19.0, 26.0)
        : short
        ? (22.0, 28.0)
        : (26.0, 36.0);
    return [
      SizedBox(height: short ? 8 : 20),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: KeepWordsText(
          _countingWait ? where : tr.rideSheetTo(where),
          textKey: const ValueKey<String>('trip-bar-next-address'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: RideSheet.text,
            fontSize: 17.5,
            fontWeight: FontWeight.w500,
            height: 26 / 17.5,
            letterSpacing: -.2,
          ),
        ),
      ),
      const SizedBox(height: 3),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: KeepWordsText(
          _tripBarInstruction,
          textKey: const ValueKey<String>('trip-bar-instruction'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: RideSheet.ink,
            fontSize: size,
            fontWeight: FontWeight.w700,
            height: line / size,
            letterSpacing: -.4,
          ),
        ),
      ),
      if (notes.isEmpty)
        SizedBox(
          height: short
              ? 6
              : pins.length > 1
              ? 15
              : 28,
        )
      else ...[
        const SizedBox(height: 4),
        ...notes,
        const SizedBox(height: 6),
      ],
      RideSheetLine(pins: pins),
      if (!short) const SizedBox(height: 1),
      _contactLine(),
      Padding(
        key: _middleActionKey,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _contactCard(),
      ),
      const SizedBox(height: 11),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            _blueLink(
              const ValueKey<String>('current-waybill-shortcut'),
              tr.waybill,
              waybill == null
                  ? null
                  : () => showMoveraWaybillSheet(
                      context,
                      waybill,
                      title: tr.currentTripWaybill,
                    ),
            ),
            if (_nextWaybill case final next?)
              _blueLink(
                const ValueKey<String>('next-trip-waybill'),
                tr.nextTripWaybill,
                () => showMoveraWaybillSheet(
                  context,
                  next,
                  title: tr.nextTripWaybill,
                ),
              ),
          ],
        ),
      ),
      const GoingOfflineBanner(),
      SizedBox(key: _pulledEndKey, height: 6),
      // No picture for these: under the waybill, a further pull away.
      const SizedBox(height: 10),
      _AcceptRideLiveLocation(this)._riderLocationLine(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            _AcceptRideSheet(this)._buildCurrentTripCard(),
            _AcceptRideSheet(this)._buildNextTripCard(),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ];
  }

  Widget _blueLink(Key key, String text, VoidCallback? onTap) => Semantics(
    button: true,
    child: InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Text(
          text,
          style: const TextStyle(
            color: RideSheet.blue,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 24 / 16,
            letterSpacing: 0,
          ),
        ),
      ),
    ),
  );

  /// The secured next trip's waybill (the demo's, or the live trip queued
  /// behind this one as the server sent it).
  WaybillRecord? get _nextWaybill {
    if (_waybills.next case final own?) return own;
    final queued = _liveTrips?.queuedAfter(widget.tripId);
    if (queued == null) return null;
    final ride = LiveActiveTrip.snapshotOf(queued);
    if (ride == null) return null;
    return WaybillRecord(
      tripId: ride.tripId,
      statusLabel: WaybillRecord.nextTripSecured,
      issuedAt: ride.acceptedAt ?? DateTime.now(),
      fare: ride.fare ?? '—',
      riderFare: ride.riderFare,
      driverBonus: WaybillRecord.bonusLabel(ride.driverBonus),
      pickupPay: WaybillRecord.bonusLabel(ride.pickupPay),
      service: ride.category ?? 'Movera',
      riderName: ride.riderName ?? WaybillRecord.riderUnavailable,
      guestName: ride.guestName,
      pickup: ride.pickupAddress ?? '',
      dropoff: waybillRouteLabel(ride.dropoffAddress ?? '', ride.stopAddresses),
      source: ride.matchedVia ?? WaybillRecord.exclusiveOfferSource,
      driverName: _driverName,
      vehicle: _vehicleLabel,
      licensePlate: _vehiclePlate,
      passengerCapacity: 4,
      paidByCash: ride.paidByCash,
      paymentMethod: ride.paymentMethod,
    );
  }

  /// What today's sheet says and the pictures do not show, in the free room
  /// under the big words: the booked ride, the waiting, the rider's code,
  /// "I'm back" and the taximeter.
  List<Widget> _sheetNotes() {
    final paused = _AcceptRidePickup(this)._waitPausedAway;
    final stopPaused = _AcceptRideRouteChange(this)._stopPausedAway;
    final booked = widget.bookedTime ?? widget.restoredSnapshot?.badgeTime;
    final chips = [
      if (booked != null)
        OfferBadge.reservation(
          booked,
          key: const ValueKey<String>('trip-bar-booked'),
        ),
      if (_countingWait && !paused && !stopPaused)
        _AcceptRideWaitPanel(this)._waitPhaseChip(
          key: ValueKey<String>(
            _paidStopWait
                ? 'active-ride-stop-wait-line'
                : 'active-ride-wait-phase',
          ),
        ),
      if (_pinNeeded) _pinChip(),
    ];
    final taximeter = _AcceptRideTaximeter(this)._taximeterBlock();
    Widget wide(Widget child) =>
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: child);
    return [
      if (chips.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: chips,
          ),
        ),
      if (stopPaused)
        wide(
          _AcceptRideWaitPanel(this)._backButton(
            key: const ValueKey<String>('active-ride-back-at-stop'),
            label: tr.waitingBackAtStop,
            onTap: () => _AcceptRideRouteChange(this)._onBackAtStopTap(),
          ),
        ),
      if (paused)
        KeyedSubtree(
          key: const ValueKey<String>('active-ride-wait-paused'),
          child: wide(
            _AcceptRideWaitPanel(this)._backButton(
              key: const ValueKey<String>('active-ride-back-at-pickup'),
              label: tr.waitingBackAtPickup,
              onTap: () => _AcceptRidePickup(this)._onBackAtPickupTap(),
            ),
          ),
        ),
      if (taximeter.isNotEmpty) wide(Column(children: taximeter)),
    ];
  }

  bool get _pinNeeded =>
      _stage == ActiveRideStage.waitingForRider &&
      (_liveTrips?.needsPin(widget.tripId) ?? false);

  /// Owner FINAL PIN UX 2026-11-29: the chip opens the same code page as
  /// Start trip.
  Widget _pinChip() => Material(
    color: Colors.white,
    shape: const StadiumBorder(),
    child: InkWell(
      key: const ValueKey<String>('pin-required-chip'),
      customBorder: const StadiumBorder(),
      onTap: () => unawaited(_sheet.step()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 16,
              color: RideSheet.ink,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tr.pinRequiredChip,
                style: const TextStyle(
                  color: RideSheet.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // --- contact -----------------------------------------------------------

  bool get _messageShown =>
      _chatAlerts?.card != null ||
      _sheet.sent != null ||
      _suggestions.isNotEmpty;

  List<QuickReply> get _suggestions =>
      !_sheet.suggest || _stage != ActiveRideStage.waitingForRider
      ? const []
      : RideReplies.of(
          _chatAlerts!.thread.options,
          atPickup: true,
          first: RideReplies.here,
        );

  static const _contactStyle = TextStyle(
    color: RideSheet.text,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 22 / 16,
    letterSpacing: 0,
  );

  /// "Contact Anna" with the rating; a touch opens the rider's page. Over a
  /// message: "Message", with call and safety as two small buttons.
  Widget _contactLine() {
    final message = _messageShown;
    final rating = _riderRating;
    Text title(String text) => Text(text, style: _contactStyle);
    return Padding(
      key: const ValueKey<String>('active-ride-rider-card'),
      padding: const EdgeInsetsDirectional.only(start: 24, end: 12),
      // Drawn 32 high; the space around it belongs to the touch (48).
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: message
                  ? Padding(
                      padding: const EdgeInsets.only(top: 11, bottom: 5),
                      child: title(tr.rideMessage),
                    )
                  : Semantics(
                      button: true,
                      child: InkWell(
                        key: const ValueKey<String>('active-ride-rider-name'),
                        onTap: _AcceptRideTripOptions(this)._showRiderProfile,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 16, bottom: 10),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              // D3 (v0.18.205): a guest ride says the guest
                              // and a grey "Guest of <holder>".
                              if (_guestName != null)
                                GuestNameBlock(
                                  guestName: tr.rideSheetContact(_firstName),
                                  holderName: _riderName,
                                  nameStyle: _contactStyle,
                                )
                              else
                                title(tr.rideSheetContact(_firstName)),
                              if (rating != null &&
                                  DriverOfferRules.current.card.riderRating)
                                Semantics(
                                  label:
                                      '${tr.riderRatingLabel} ${rating.toStringAsFixed(1)}',
                                  excludeSemantics: true,
                                  child: OfferBadge.riderRating(
                                    rating.toStringAsFixed(1),
                                    key: const ValueKey<String>(
                                      'active-ride-rider-rating',
                                    ),
                                    vertical: 1,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
            if (message) ...[
              CallsOnGate(
                tripId: widget.tripId,
                child: _smallButton(
                  'active-ride-call-rider',
                  tr.callRider,
                  RideSheet.picture(RideSheet.call, 15),
                  _callRider,
                ),
              ),
            ],
            // Also over the radar's own message: safety never leaves.
            if (message || _sheet.smallSafety)
              _smallButton(
                'ride-sheet-safety',
                tr.safetyToolkit,
                RideSheet.picture(RideSheet.shield, 17),
                _openSafety,
              ),
          ],
        ),
      ),
    );
  }

  /// 32 as drawn, with a touch area of 40 by 48.
  Widget _smallButton(
    String key,
    String tooltip,
    Widget icon,
    VoidCallback onTap,
  ) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 11, 4, 5),
      child: RideRoundButton(
        key: ValueKey<String>(key),
        tooltip: tooltip,
        size: 32,
        color: Colors.white,
        onTap: onTap,
        child: icon,
      ),
    ),
  );

  void _openSafety() => showSafetyToolKitSheet(context, duringTrip: true);

  Widget _contactCard() {
    if (_messageCard() case (final String id, final Widget card)?) {
      return RidePushCard(
        key: const ValueKey<String>('ride-white-card'),
        id: id,
        level: 1,
        corner: 14,
        child: card,
      );
    }
    final notice = _sheet.notice;
    return RidePushCard(
      key: const ValueKey<String>('ride-white-card'),
      id: notice == null ? 'buttons' : 'radar-$notice',
      level: notice == null ? 0 : 1,
      corner: 9,
      child: notice != null
          ? RideRadarNotice(on: notice, onUndo: _sheet.undoRadar)
          : RideContactButtons(
              call: CallsOnGate(
                tripId: widget.tripId,
                child: RideRoundButton(
                  key: const ValueKey<String>('active-ride-call-rider'),
                  tooltip: tr.callRider,
                  size: 52,
                  onTap: _callRider,
                  child: RideSheet.picture(RideSheet.call, 25),
                ),
              ),
              message: _AcceptRideTripChat(this)._chatButton(),
              safety: RideRoundButton(
                key: const ValueKey<String>('ride-sheet-safety'),
                tooltip: tr.safetyToolkit,
                size: 52,
                onTap: _openSafety,
                child: RideSheet.picture(RideSheet.shield, 27),
              ),
              radar: RideRadarButton(
                on: _sheet.radarOn,
                onTap: _sheet.tapRadar,
              ),
            ),
    );
  }

  (String, Widget)? _messageCard() {
    final alerts = _chatAlerts;
    if (alerts == null) return null;
    final atPickup = _stage == ActiveRideStage.waitingForRider;
    final options = alerts.thread.options;
    final closed = alerts.thread.closed;
    void send(QuickReply reply) => unawaited(_sheet.reply(reply));
    void write() {
      _sheet.closeMessages();
      _messageRider();
    }

    if (alerts.card case final message?) {
      final from = message.fromSupport ? tr.chatSupportSender : _riderFirst;
      final minutes = DateTime.now().toUtc().difference(message.at).inMinutes;
      return (
        'message-${message.messageId}',
        RideMessageCard(
          kind: RideMessageKind.received,
          small: [
            minutes < 1
                ? tr.rideMessageNow(from)
                : tr.rideMessageMinutes(from, minutes),
            if (message.automatic) tr.chatAutomatic,
          ].join(' · '),
          text: alerts.thread.shownText(message),
          initial: from.isEmpty ? '' : from.characters.first.toUpperCase(),
          replies: closed
              ? const []
              : RideReplies.of(
                  options,
                  atPickup: atPickup || _stage == ActiveRideStage.onTrip,
                  first: RideReplies.gotIt,
                ),
          onReply: _sheet.sending ? null : send,
          onClose: _sheet.closeMessages,
          onWrite: write,
          onOpen: write,
        ),
      );
    }
    if (_sheet.sent case final sent?) {
      return (
        'message-sent',
        RideMessageCard(
          kind: RideMessageKind.sent,
          small: tr.rideMessageSentTo(_riderFirst),
          text: sent,
          initial: '',
          replies: closed
              ? const []
              : RideReplies.of(
                  options,
                  atPickup: atPickup || _stage == ActiveRideStage.onTrip,
                  sent: _sheet.sentId,
                ),
          onReply: _sheet.sending ? null : send,
          onClose: _sheet.closeMessages,
          onWrite: write,
        ),
      );
    }
    final replies = _suggestions;
    if (replies.isEmpty || closed) return null;
    return (
      'message-suggestions',
      RideMessageCard(
        kind: RideMessageKind.suggestions,
        small: tr.rideMessageOneTouch,
        text: replies.first.id == RideReplies.here
            ? tr.rideMessageHere(_riderFirst)
            : tr.rideMessageTo(_riderFirst),
        initial: '',
        replies: replies,
        onReply: _sheet.sending ? null : send,
        onClose: _sheet.closeMessages,
      ),
    );
  }

  /// Who reads the messages: the account holder, also on a guest ride.
  String get _riderFirst => _riderName.trim().split(RegExp(r'\s+')).first;

  // --- the lower part ----------------------------------------------------

  /// Fixed at the bottom, in front of the upper part. It comes up while the
  /// sheet opens.
  Widget _buildRideFoot() => ValueListenableBuilder<double>(
    valueListenable: _ridePanelPosition,
    builder: (context, pos, _) {
      final open = _incomingOfferOpen ? 0.0 : _openness(pos);
      final sizes = _sizes;
      return Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: sizes.foot + 20,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Keys: a sheet that moves a hair must not make a new button
            // under a finger that holds it.
            if (open < 1 && !_incomingOfferOpen)
              Positioned(
                key: const ValueKey<String>('ride-foot-corners'),
                left: 0,
                right: 0,
                bottom: 0,
                height: RideSheet.corner,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 1 - open,
                    child: const CustomPaint(painter: _BottomCorners()),
                  ),
                ),
              ),
            if (open > 0)
              Positioned.fill(
                key: const ValueKey<String>('ride-foot-parts'),
                child: Transform.translate(
                  offset: Offset(0, (sizes.foot + 20) * (1 - open)),
                  child: RideLetters(child: _footParts(sizes)),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _footParts(RideSheetSizes sizes) => Column(
    children: [
      const IgnorePointer(
        child: SizedBox(
          height: 20,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Color.fromRGBO(18, 22, 34, .165),
                  Color.fromRGBO(18, 22, 34, .125),
                  Color.fromRGBO(18, 22, 34, .095),
                  Color.fromRGBO(18, 22, 34, .066),
                  Color.fromRGBO(18, 22, 34, .04),
                  Color.fromRGBO(18, 22, 34, .016),
                  Color.fromRGBO(18, 22, 34, 0),
                ],
                stops: [0, .1, .2, .32, .48, .68, 1],
              ),
            ),
          ),
        ),
      ),
      Expanded(
        child: _AcceptRidePanel(this)._mapOverlay(
          child: Container(
            key: const ValueKey<String>('ride-sheet-foot'),
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            alignment: Alignment.topCenter,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RideRollButton(
                  key: ValueKey<String>(
                    'ride-roll-${_stage.name}-${_sheet.rolls}',
                  ),
                  cancelLabel: _cancelWord,
                  onCancel: _AcceptRideTripOptions(
                    this,
                  )._showCancellationReasons,
                  onMenu: () => _rideScaffoldKey.currentState?.openDrawer(),
                  onDestination: _AcceptRidePanel(this)._openDestinationPicker,
                ),
                const SizedBox(width: 8),
                Expanded(child: _buildPrimaryAction()),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  String get _cancelWord => _stage == ActiveRideStage.onTrip
      ? tr.rideSheetEndEarly
      : tr.rideSheetCancel;

  /// The blue button of this moment.
  Widget _buildPrimaryAction() {
    if (_sheet.done case final words?) {
      return RideDoneButton(
        key: const ValueKey<String>('ride-step-done'),
        label: words,
      );
    }
    final toStop =
        _stage == ActiveRideStage.onTrip &&
        !_paidStopWait &&
        _stopCursor < _stopAddresses.length;
    if (_stage == ActiveRideStage.headingToPickup || toStop) {
      // G7 live fix: an aged fix is no reason to refuse; the tap asks for a
      // fresh one and only then decides near or far (and says why).
      final near = _nearArrivalTarget || _AcceptRideTrip(this)._arrivalFixAged;
      final meters = _AcceptRidePickup(this)._arriveMeters;
      return RideTapButton(
        buttonKey: const ValueKey<String>('active-ride-arrived-button'),
        label: driverText(
          toStop ? DriverTexts.tripArriveAtStop : DriverTexts.tripArrived,
        ),
        busy: _stepBusy,
        semanticsHint: near
            ? null
            : toStop
            ? tr.moveWithin100MOfStop(meters)
            : tr.moveWithin100MOfPickup(meters),
        onPressed: () {
          _AcceptRidePanel(this)._setMapGesturesBlocked(false);
          unawaited(_AcceptRideTrip(this)._onArrivedTap());
        },
      );
    }
    // Q24 / G18: a cash trip's last leg: Finish trip first, then "Collect
    // cash", whose steps stay as they are.
    if (_collectsCashNow) {
      return RideTapButton(
        buttonKey: const ValueKey<String>('active-ride-collect-cash'),
        label: driverText(DriverTexts.tripCollectCash),
        busy: _stepBusy,
        onPressed: () {
          _AcceptRidePanel(this)._setMapGesturesBlocked(false);
          unawaited(_AcceptRideTrip(this)._collectCash());
        },
      );
    }
    if (_cashFinalLeg) {
      return RideHoldButton(
        key: const ValueKey<String>('active-ride-finish-trip'),
        label: driverText(DriverTexts.tripFinishTrip),
        hint: tr.rideHoldFinish,
        askFirst: false,
        onDone: () async {
          _AcceptRidePanel(this)._setMapGesturesBlocked(false);
          _rebuild(() => _cashFinishTappedAt = _stopAddresses.length);
        },
      );
    }
    final start = _stage == ActiveRideStage.waitingForRider;
    return KeyedSubtree(
      key: const ValueKey<String>('active-ride-slide-action'),
      child: RideHoldButton(
        key: const ValueKey<String>('active-ride-primary-action'),
        label: !start && !_paidStopWait
            ? driverText(DriverTexts.tripFinishTrip)
            : _slideLabel,
        hint: start
            ? tr.rideHoldStart
            : _paidStopWait
            ? tr.rideHoldDriveOn
            : tr.rideHoldFinish,
        // Job 30 (owner decision 95): Start trip by a screen reader or the
        // keyboard starts at once; the other steps keep the question.
        askFirst: !start,
        tapOnly: _pinNeeded,
        onDone: _sheet.step,
      ),
    );
  }

  // --- behind the sheet --------------------------------------------------

  /// The map and the words of the black top go dark behind the open sheet;
  /// a touch there lowers it.
  Widget _buildSheetDim() => ValueListenableBuilder<double>(
    valueListenable: _ridePanelPosition,
    builder: (context, pos, _) {
      final open = _incomingOfferOpen ? 0.0 : _openness(pos);
      if (open == 0) return const SizedBox.shrink();
      return Positioned.fill(
        child: IgnorePointer(
          ignoring: open < .5,
          child: _AcceptRidePanel(this)._mapOverlay(
            child: Semantics(
              button: true,
              label: tr.rideSheetLower,
              onTap: _lowerSheet,
              child: GestureDetector(
                key: const ValueKey<String>('ride-sheet-dim'),
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onTap: _lowerSheet,
                child: Column(
                  children: [
                    Container(
                      height: RideTop.blackBottom(context),
                      color: Color.fromRGBO(0, 0, 0, RideSheet.topDim * open),
                    ),
                    Expanded(
                      child: Container(
                        color: Color.fromRGBO(0, 0, 0, RideSheet.mapDim * open),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  void _lowerSheet() {
    _sheet.touched();
    unawaited(_snapSheet.springTo(0, noOvershoot: true));
  }

  /// The white card's own safety button is whole on the screen: the sheet
  /// is up to it (its circle ends 11 above the place of the cut), and it is
  /// not scrolled away.
  bool _safetyInSight(double pos) {
    final small = _sizes.small;
    final height =
        small +
        pos * (_AcceptRidePanel(this)._rideExpandedHeight(context) - small);
    final scroll = _tripMotion.fullScroll;
    final away = scroll.hasClients ? scroll.offset : 0.0;
    final card = _middleMeasured;
    // Over a message it is the small one, above that message.
    final up = _messageShown
        ? 150
        : _sheet.smallSafety
        ? MediaQuery.textScalerOf(context).scale(150)
        : 72;
    return height + away >=
            _AcceptRidePanel(this)._rideMiddleTotal(context) - 11 &&
        (card == null || away <= card - up);
  }

  // --- heights -----------------------------------------------------------

  /// The sheet's two heights from the laid-out content: open ends inside
  /// the white card, pulled ends under the waybill.
  void _measureSheet() {
    if (!mounted) return;
    final content = _fullContentKey.currentContext?.findRenderObject();
    final card = _middleActionKey.currentContext?.findRenderObject();
    final end = _pulledEndKey.currentContext?.findRenderObject();
    if (content is! RenderBox ||
        card is! RenderBox ||
        end is! RenderBox ||
        !content.attached ||
        !card.attached ||
        !end.attached ||
        !content.hasSize) {
      return;
    }
    double bottomOf(RenderBox box) =>
        box.localToGlobal(Offset(0, box.size.height), ancestor: content).dy;
    final middle = bottomOf(card) - (_messageShown ? 5 : 8);
    final full = bottomOf(end);
    if (((_middleMeasured ?? -9) - middle).abs() < .5 &&
        ((_fullMeasured ?? -9) - full).abs() < .5) {
      return;
    }
    _rebuild(() {
      _middleMeasured = middle;
      _fullMeasured = full;
    });
  }
}

/// The small sheet's two round corners at the bottom.
class _BottomCorners extends CustomPainter {
  const _BottomCorners();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(box),
        Path()..addRRect(
          RRect.fromRectAndCorners(
            box,
            bottomLeft: const Radius.circular(RideSheet.corner),
            bottomRight: const Radius.circular(RideSheet.corner),
          ),
        ),
      ),
      Paint()..color = const Color(0xFF000000),
    );
  }

  @override
  bool shouldRepaint(_BottomCorners old) => false;
}
