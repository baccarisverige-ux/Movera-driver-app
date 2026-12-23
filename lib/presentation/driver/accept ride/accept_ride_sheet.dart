part of 'accept_ride.dart';

// R13 trip sheet: the current and next trip cards with their ••• menus,
// cancelling the next trip, the next-trip radar dock, and a full sheet
// that fits its content.

/// L-START-TRIP-HIDDEN: the full sheet's height last laid out without a
/// keyboard, per trip screen.
final Expando<double> _rideExpandedNoKeyboard = Expando<double>();

extension _AcceptRideSheet on _AcceptRideState {
  /// The full sheet's height: its content, never taller than [expanded]
  /// and never lower than just above the middle sheet.
  ///
  /// L-START-TRIP-HIDDEN: while a keyboard is up (the rider's code page
  /// over the trip), the height stays as it was without the keyboard. Else
  /// the shorter screen moved the middle stop near the top, the sheet ended
  /// fully up when the page closed, and "Start trip" was out of sight.
  double _fitRideExpanded(double expanded) {
    final fitted = _fitRideExpandedNow(expanded);
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return _rideExpandedNoKeyboard[this] ?? fitted;
    }
    _rideExpandedNoKeyboard[this] = fitted;
    return fitted;
  }

  double _fitRideExpandedNow(double expanded) {
    final measured = _fullMeasured;
    if (measured == null) {
      return expanded;
    }
    final floor = math.min(
      expanded,
      _AcceptRidePanel(this)._rideMiddleTotal(context) + 40,
    );
    return measured.clamp(floor, expanded);
  }

  /// The full sheet's details, laid out but not shown, under the middle
  /// sheet's header: measured ahead, the full sheet's height is right
  /// from the first pull and never jumps when the sheet gets there.
  Widget _buildFullAhead() {
    return Offstage(
      child: TickerMode(
        enabled: false,
        child: ExcludeSemantics(
          child: Column(
            key: _tripMotion.aheadKey,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _AcceptRidePanel(this)._fullDetails(),
          ),
        ),
      ),
    );
  }

  void _measureRideFull({bool ahead = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final scroll = (ahead ? _tripMotion.aheadKey : _fullScrollKey)
          .currentContext
          ?.findRenderObject();
      final content = (ahead ? _tripMotion.aheadKey : _fullContentKey)
          .currentContext
          ?.findRenderObject();
      final panel = _ridePanelKey.currentContext?.findRenderObject();
      if (scroll is! RenderBox ||
          content is! RenderBox ||
          panel is! RenderBox ||
          !scroll.attached ||
          !content.attached ||
          !panel.attached) {
        return;
      }
      final top =
          scroll.localToGlobal(Offset.zero).dy -
          panel.localToGlobal(Offset.zero).dy;
      // Content, the scroll's bottom padding and the safe area.
      final measured =
          top +
          _tripMotion.gripMissing() +
          content.size.height +
          16 +
          MediaQuery.paddingOf(context).bottom;
      final old = _fullMeasured;
      // Fine: a change keeps the sheet's height and glides (see keep).
      if (old != null && (old - measured).abs() < 0.5) {
        return;
      }
      _rebuild(() => _fullMeasured = measured);
    });
  }

  /// The server's ETA counts even when the phone's own route failed.
  String? get _etaLabel => _routeDurationSeconds == null && _serverEta == null
      ? null
      : _routeEtaText;
  String _withEta(String label, String? eta) =>
      eta == null ? label : '$label · $eta';

  /// The trip being driven, in the same card as a secured next trip.
  Widget _buildCurrentTripCard() {
    final onTrip = _stage == ActiveRideStage.onTrip;
    final eta = _etaLabel;
    final stops = _stopAddresses;
    final toDropoff = onTrip && !_paidStopWait && _stopCursor >= stops.length;
    final points = <TripCardPoint>[
      TripCardPoint(
        label: switch (_stage) {
          ActiveRideStage.headingToPickup => _withEta(tr.pickup, eta),
          ActiveRideStage.waitingForRider => tr.pickupArrived,
          ActiveRideStage.onTrip => tr.pickupPickedUp,
        },
        address: _pickupAddress,
        color: TripCard.pickupGreen,
      ),
      for (var i = 0; i < stops.length; i++)
        TripCardPoint(
          label: onTrip && i < _stopCursor
              ? tr.stopNumberDone(i + 1)
              : onTrip && i == _stopCursor && !_paidStopWait
              ? _withEta(tr.stopNumber(i + 1), eta)
              : tr.stopNumber(i + 1),
          address: stops[i],
          color: TripCard.stopGrey,
        ),
      TripCardPoint(
        label: toDropoff ? _withEta(tr.dropOff, eta) : tr.dropOff,
        address: _dropoffAddress,
        color: TripCard.ink,
        square: true,
      ),
    ];
    return ValueListenableBuilder<WaybillRecord?>(
      valueListenable: _waybills.currentListenable,
      builder: (context, record, _) => TripCard(
        key: const ValueKey<String>('active-ride-current-trip-card'),
        title: onTrip ? tr.currentTrip : tr.yourTrip,
        fare: _fare,
        points: points,
        footer:
            '${categoryNameText(widget.category)} · ${_passengerName.split(' ').first}',
        moreKey: const ValueKey<String>('current-trip-more'),
        onMore: _AcceptRideTripOptions(this)._showTripOptions,
        waybillKey: const ValueKey<String>('current-waybill-shortcut'),
        onWaybill: record == null
            ? null
            : () => showMoveraWaybillSheet(
                context,
                record,
                title: tr.currentTripWaybill,
              ),
      ),
    );
  }

  /// The secured next trip, under the current one.
  Widget _buildNextTripCard() {
    final offer = _nextTripRadarOffer;
    if (_stage != ActiveRideStage.onTrip ||
        _onTripRadarState != _OnTripRadarState.secured ||
        offer == null) {
      // Fix job 5 (v0.18.33, owner Q7 + 2026-11-05): a live trip queued
      // behind this one, or a booked ride whose time to drive is near.
      return NextTripCard(
        key: const ValueKey<String>('next-trip'),
        currentTripId: widget.tripId,
        // On-trip Exclusive: read again the moment one is accepted here.
        refresh: _serverNext.accepted,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TripCard(
        key: const ValueKey<String>('secured-next-trip-details'),
        title: tr.nextTripSecured,
        fare: offer.shownFare,
        points: [
          TripCardPoint(
            label: tr.pickupPickupMinutesMin(offer.pickupMinutes),
            address: offer.pickup,
            color: TripCard.pickupGreen,
          ),
          TripCardPoint(
            label: tr.dropOffTripMinutesMinTrip(offer.tripMinutes),
            address: offer.dropoff,
            color: TripCard.ink,
            square: true,
          ),
        ],
        footer: '${categoryNameText(offer.category)} · ${offer.riderName}',
        moreKey: const ValueKey<String>('next-trip-more'),
        moreTooltip: tr.nextTripOptions,
        onMore: _showNextTripOptions,
        waybillKey: const ValueKey<String>('next-trip-waybill'),
        onWaybill: _openNextWaybill,
      ),
    );
  }

  void _openNextWaybill() {
    final record = _waybills.next;
    if (record == null) {
      return;
    }
    showMoveraWaybillSheet(context, record, title: tr.nextTripWaybill);
  }

  /// Next trips are possible now: on the trip, allowed by admin, and
  /// none secured or on screen yet.
  bool get _nextTripOffersPossible =>
      _stage == ActiveRideStage.onTrip &&
      DriverOfferRules.current.exclusiveWhileDriving &&
      DriverOfferRules.current.exclusiveWhileDrivingCount >= 1 &&
      (_onTripRadarState == _OnTripRadarState.scanning ||
          _onTripRadarState == _OnTripRadarState.off ||
          _onTripRadarState == _OnTripRadarState.stopped);

  /// The next-trip radar at the bottom middle; hold it to stop or start
  /// next-trip offers (the island's long-press menu does the same).
  Widget _buildRadarDock() {
    if (!_nextTripOffersPossible) {
      return const SizedBox.shrink();
    }
    return Padding(
      key: const ValueKey<String>('trip-radar-dock'),
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: SizedBox(
        width: double.infinity,
        child: TripRadarDock(
          on: _onTripRadarOn,
          onToggle: _AcceptRideTripRadar(this)._toggleOnTripRadar,
        ),
      ),
    );
  }

  /// ••• on the next trip card.
  Future<void> _showNextTripOptions() async {
    final offer = _nextTripRadarOffer;
    if (offer == null) {
      return;
    }
    await showMoveraModalSheet<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      heightFactor: 0.78,
      fitContent: true,
      builder: (sheetContext) {
        return _CleanSheet(
          key: const ValueKey<String>('next-trip-options-sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_waybills.next != null)
                _CleanRow(
                  key: const ValueKey<String>('next-trip-open-waybill'),
                  title: tr.openWaybill,
                  subtitle: '${offer.pickup} → ${offer.dropoff}',
                  onTap: () {
                    if (popOwned(sheetContext)) {
                      _openNextWaybill();
                    }
                  },
                ),
              _CleanRow(
                key: const ValueKey<String>('next-trip-contact-rider'),
                title: tr.contactRider,
                subtitle: offer.riderName,
                onTap: () {
                  if (!popOwned(sheetContext)) {
                    return;
                  }
                  pushSingle(
                    context,
                    BottomToTopTransition(
                      chatScreen(
                        riderDisplayName: offer.riderName,
                        tripId: offer.id,
                      ),
                    ),
                  );
                },
              ),
              _CleanRow(
                title: tr.safetyToolkit,
                subtitle: SafetyAudioOption.toolkitSubtitle,
                onTap: () {
                  if (popOwned(sheetContext)) {
                    showSafetyToolKitSheet(context, duringTrip: true);
                  }
                },
              ),
              _CleanRow(
                key: const ValueKey<String>('next-trip-cancel-option'),
                title: tr.cancelNextTrip,
                subtitle: tr.yourCurrentTripContinuesReasonRequired,
                danger: true,
                last: true,
                onTap: () {
                  if (!popOwned(sheetContext)) {
                    return;
                  }
                  _AcceptRideTripOptions(
                    this,
                  )._showCancellationReasons(nextTrip: true);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// Drops the secured next trip; the current trip goes on. The next trip
  /// goes back to dispatch (`searching`; demo: it is dropped). It is kept in
  /// history as a driver cancel with its reason, so it counts like any other
  /// driver cancel (L-c: whatever the reason).
  void _cancelNextTrip(_TripCancellationReason reason) {
    final offer = _nextTripRadarOffer;
    if (!mounted ||
        offer == null ||
        _onTripRadarState != _OnTripRadarState.secured) {
      return;
    }
    final record = _waybills.next;
    _rebuild(() {
      _nextTripRadarOffer = null;
      _onTripRadarState = _OnTripRadarState.scanning;
    });
    _waybills.clearNext();
    unawaited(_rideLifecycle.persistNow());
    if (record != null) {
      unawaited(
        PrefsTripHistoryRepository()
            .archive(
              record,
              // Contract v0.3: the queued trip goes back to dispatch.
              status: TripTransitions.apply(
                TripStatus.accepted,
                TripCommand.cancel,
                TripActor.driver,
              ),
              cancellationActor: 'driver',
              cancellationReasonCode: reason.code,
            )
            .catchError((Object error, StackTrace stack) {
              DriverLog.error(
                'Next trip cancel was not archived',
                error,
                stack,
              );
            }),
      );
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        key: const ValueKey<String>('next-trip-cancelled-notice'),
        content: Text(tr.nextTripCancelledTitle(reason.title)),
        backgroundColor: _AcceptRideState._ink,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class _NextTripRadarOffer {
  const _NextTripRadarOffer({
    required this.id,
    required this.category,
    required this.fare,
    required this.rating,
    required this.pickupMinutes,
    required this.tripMinutes,
    required this.riderName,
    required this.pickup,
    required this.dropoff,
    required this.pickupPosition,
    required this.dropoffPosition,
    this.pickupKm = 1.6,
    this.securedPickupPay,
    this.driverEarnings,
    this.serverOfferId,
    this.serverPickupPay,
    this.serverDriverTotal,
    this.serverDriverBonus,
    this.expiresAt,
    this.cash = false,
    this.paymentMethod,
  });

  /// Fable review 2026-12-14: the rider pays this next trip in the car
  /// (from the server offer's payment), and the server's wire
  /// paymentMethod (only card / apple_pay means collect nothing).
  final bool cash;
  final String? paymentMethod;

  /// On-trip Exclusive (2026-11-08): the server's offer id (accept and
  /// decline go to it); null for a demo or restored offer, whose [id] is
  /// the trip.
  final String? serverOfferId;

  /// The server offer's own `pickupPay` (the local rates are for demo
  /// offers) and `expiresAt` (its time to answer).
  final Money? serverPickupPay;
  final DateTime? expiresAt;

  /// Contract v0.18.89 `Offer.driverTotal`: what the driver gets, pickup
  /// pay included; when sent, the only number the card shows.
  final Money? serverDriverTotal;

  /// BQ-F1b: the server offer's own `Offer.driverBonus` (Movera's bonus,
  /// inside its earnings); null for none or a demo offer.
  final Money? serverDriverBonus;

  final String id;
  final String category;

  /// The rider's fare label; the driver sees [driverPay] (owner decision
  /// 2026-10-26). A restored secured trip carries its pay here and in
  /// [driverEarnings] both, so it is not reduced twice.
  final String fare;

  /// The driver's money when known as such (the server's earnings, or a
  /// restored secured trip's pay); null for a demo offer, whose [fare]
  /// is reduced by the demo's commission.
  final String? driverEarnings;

  /// What the rider pays, for the waybill: [fare] without Movera's bonus
  /// (contract `Offer.cashToCollect`: "Offer.fare without driverBonus");
  /// null on a restored trip, whose save holds only the driver's pay.
  String? get riderFare {
    if (driverEarnings == fare) return null;
    final money = Money.parseLabel(fare);
    return money == null
        ? fare
        : RideOffer.riderCashOf(money, serverDriverBonus).formatted;
  }

  final double rating;
  final int pickupMinutes;

  /// From the current trip's drop-off to this pickup.
  final double pickupKm;

  /// The pickup pay the driver accepted, kept from the moment the trip
  /// was secured; null while it is only offered.
  final Money? securedPickupPay;

  /// Pickup pay as the server sent it (none when it sent none, price audit
  /// 2026-11-14 gap 2; the local rates only for the demo's own offer);
  /// once secured, the accepted one.
  PickupPayQuote get pickupPay {
    final leg = PickupLeg(km: pickupKm, minutes: pickupMinutes);
    final secured = securedPickupPay;
    return secured == null
        ? PickupPayCalculator.quote(
            category: category,
            kind: PickupPayOfferKind.nextTripWhileDriving,
            leg: leg,
            serverPay: serverPickupPay,
            serverTotal: serverDriverTotal,
          )
        : PickupPayQuote(
            pay: secured,
            leg: leg,
            display: PickupPayConfig.current.display,
            serverTotal: serverDriverTotal,
          );
  }

  /// The driver's own money for the trip ([OfferCardDetails.fare]):
  /// [driverEarnings]; "—" without them (owner decision 2026-11-10).
  String get driverPay =>
      DriverOfferRules.current.card.fare(fare, earnings: driverEarnings);

  /// The driver's pay plus the pickup pay: one total.
  String get shownFare => pickupPay.totalOf(driverPay);

  /// The trip's terms once accepted: the total the card showed (driver-12).
  /// BQ-F1b: on live the server offer's own bonus and pickup pay lines
  /// ([serverDriverBonus], [serverPickupPay]), never one sum.
  AcceptedTerms get terms =>
      pickupPay.termsOf(fare: driverPay, driverBonus: serverDriverBonus);

  /// This offer, secured: its pickup pay no longer changes.
  _NextTripRadarOffer secured() => _NextTripRadarOffer(
    id: id,
    category: category,
    fare: fare,
    driverEarnings: driverEarnings,
    rating: rating,
    pickupMinutes: pickupMinutes,
    tripMinutes: tripMinutes,
    riderName: riderName,
    pickup: pickup,
    dropoff: dropoff,
    pickupPosition: pickupPosition,
    dropoffPosition: dropoffPosition,
    pickupKm: pickupKm,
    securedPickupPay: pickupPay.pay,
    serverOfferId: serverOfferId,
    serverPickupPay: serverPickupPay,
    serverDriverTotal: serverDriverTotal,
    serverDriverBonus: serverDriverBonus,
    expiresAt: expiresAt,
    cash: cash,
    paymentMethod: paymentMethod,
  );
  final int tripMinutes;
  final String riderName;
  final String pickup;
  final String dropoff;
  final LatLng pickupPosition;
  final LatLng dropoffPosition;
}
