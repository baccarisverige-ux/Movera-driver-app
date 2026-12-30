part of 'accept_ride.dart';

// Rule 25 split (owner 2026-11-07, "split first"): moved word for word out of
// accept_ride_panel.dart (no behaviour change). The incoming next-trip offer card.
extension _AcceptRideOfferCard on _AcceptRideState {
  /// The next-trip offer over the ride (owner 24 Dec, wnext1): N5's
  /// offer sheet from edge to edge at the bottom. A rider is on board, so
  /// the shield (Call 112) stands above the sheet, never under it. The red
  /// cancel button no longer stands above the offer (owner's picture): the
  /// driver answers the offer first, then the ride sheet is back.
  Widget _buildOfferLayer(BuildContext context) => Positioned(
    key: const ValueKey<String>('on-trip-radar-layer'),
    left: 0,
    right: 0,
    top: RideTop.blackBottom(context) + 8,
    bottom: 0,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: _AcceptRidePanel(this)._mapOverlay(
            child: _AcceptRidePanel(
              this,
            )._shieldButton('active-ride-safety-above-offer'),
          ),
        ),
        const SizedBox(height: 12),
        Flexible(
          child: _AcceptRidePanel(
            this,
          )._mapOverlay(child: _buildIncomingRideCard()),
        ),
      ],
    ),
  );

  /// The offer leaves the grey space under the black top free.
  bool _greyFree(BuildContext context) =>
      MediaQuery.sizeOf(context).height >= 700 &&
      MediaQuery.textScalerOf(context).scale(10) <= 15;

  /// Above the sheet and offers; nothing under it works until the driver
  /// answers.
  Widget _buildRideCheckLayer(BuildContext context, double viewport) =>
      Positioned.fill(
        child: ListenableBuilder(
          listenable: _rideCheck,
          builder: (context, _) => !_rideCheck.active
              ? const SizedBox.shrink()
              : _AcceptRidePanel(this)._mapOverlay(
                  child: RideCheckLayer(
                    key: const ValueKey<String>('ride-check-layer'),
                    controller: _rideCheck,
                    top: AdaptiveTripIsland.islandTop(context),
                    maxHeight:
                        viewport -
                        AdaptiveTripIsland.islandTop(context) -
                        math.max(
                          12.0,
                          MediaQuery.paddingOf(context).bottom + 8,
                        ),
                  ),
                ),
        ),
      );

  /// The offer as N5's sheet: today's facts only (no km: this offer has
  /// none). The × is Deny, the blue bar is Accept; the handlers, their
  /// locks and every state (taken, expired, refused) are as before.
  Widget _buildIncomingRideCard() {
    final offer = _nextTripRadarOffer;
    if (offer == null) {
      return const SizedBox.shrink();
    }
    // On-trip Exclusive (2026-11-08): a server offer counts down to its
    // own `expiresAt`; a demo offer has the whole admin time.
    final (:left, :span) = _offerTimeLeft(offer);
    final asking = _onTripRadarState == _OnTripRadarState.matching;
    final gate = _FirstMoment.of(offer);
    return OfferSheet(
      cardKey: const ValueKey<String>('on-trip-radar-offer-button'),
      details: _offerDetails(offer),
      foot: TweenAnimationBuilder<double>(
        key: ValueKey<String>('on-trip-offer-${offer.id}'),
        tween: Tween<double>(
          begin: left.inMilliseconds / span.inMilliseconds,
          end: 0,
        ),
        duration: left,
        builder: (context, remaining, _) => _offerFoot(
          OfferClock.still(
            (remaining * (span.inMilliseconds / 1000)).ceil(),
            share: remaining,
          ),
        ),
      ),
      bar: OfferActionBar(
        key: const ValueKey<String>('on-trip-radar-accept-bar'),
        touchKey: const ValueKey<String>('on-trip-radar-match-next'),
        word: driverText(DriverTexts.offerAccept),
        askingWord: tr.offerAccepting,
        answer: asking ? OfferAnswer.asking : OfferAnswer.ready,
        breathes: true,
        onTap: _AcceptRideTripRadar(this)._acceptNextTripRadar,
      ),
      close: OfferCloseButton(
        touchKey: const ValueKey<String>('on-trip-radar-deny'),
        label: tr.deny,
        // Still drawn and spoken as Deny; only the first moment's tap waits.
        onTap: asking
            ? null
            : () {
                if (gate.open) _AcceptRideTripRadar(this)._denyNextTripRadar();
              },
      ),
    );
  }

  /// The price with the category, the two stops with their minutes, and
  /// the rider's rating when the server sent one.
  Widget _offerDetails(_NextTripRadarOffer offer) {
    final head = MediaQuery.withClampedTextScaling(
      maxScaleFactor: OfferSheet.shortScreen(context) ? 1.3 : 2,
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                offer.shownFare,
                key: const ValueKey<String>('on-trip-offer-price'),
                maxLines: 1,
                style: TextStyle(
                  color: MoveraTokens.of(context).text,
                  fontSize: 92 / 3,
                  height: 117 / 92,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.43,
                ),
              ),
            ),
          ),
          OfferTag.dark(categoryNameText(offer.category)),
        ],
      ),
    );
    // As N5's sheet holds the price (1.3) and the foot (1.5) on the
    // smallest phones, the stops are held at 1.5 on phones under 700 pt.
    final short = MediaQuery.sizeOf(context).height < 700;
    final stops = MediaQuery.withClampedTextScaling(
      maxScaleFactor: short ? 1.5 : 2,
      child: OfferStops(
        keyOf: (part) => 'on-trip-offer-$part',
        pickup: OfferStopLine(
          label: driverText(DriverTexts.offerPickup),
          place: offer.pickup,
          trailing: '${offer.pickupMinutes} min',
          spoken: tr.pickupMinutesMinAway(offer.pickupMinutes),
        ),
        dropoff: OfferStopLine(
          label: driverText(DriverTexts.offerDropoff),
          place: offer.dropoff,
          trailing: '${offer.tripMinutes} min',
          spoken: tr.tripMinutesMinTrip(offer.tripMinutes),
        ),
      ),
    );
    // L-DRIVER-LARGE-TEXT (as the card before): on short phones (under 700)
    // with large text the two stops and their minutes come first, so they
    // are in sight without a scroll; the price follows.
    final stopsFirst = short && _labelsInDetails(context);
    return Padding(
      padding: const EdgeInsets.only(
        left: 49 / 3,
        right: 62 / 3,
        bottom: 38 / 3,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stopsFirst) ...[
            stops,
            const SizedBox(height: 10),
            head,
          ] else ...[
            head,
            stops,
          ],
          // G4 decision 3: no made-up rating when the server sent none.
          if (offer.rating > 0) ...[
            const SizedBox(height: 9.5),
            Semantics(
              label:
                  '${tr.riderRatingLabel} ${offer.rating.toStringAsFixed(2)}',
              excludeSemantics: true,
              child: OfferFact(
                icon: AppAssets.offerGoldStar,
                text: offer.rating.toStringAsFixed(2),
              ),
            ),
          ],
          if (_labelsInDetails(context)) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 6, children: _tripLabels()),
          ],
        ],
      ),
    );
  }

  /// Above text 1.5 "After this drop-off" and "On your way" go with the
  /// details (they scroll), so the foot keeps the minutes in sight.
  bool _labelsInDetails(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 15;

  /// "After this drop-off", and "On your way" while the driver's
  /// destination is on.
  List<Widget> _tripLabels() => [
    Semantics(
      label: tr.availableAfterYourCurrentDropOff,
      excludeSemantics: true,
      child: OfferLabel(
        key: const ValueKey<String>('on-trip-offer-after-drop-off'),
        icon: const SizedBox.shrink(),
        child: KeepWordsText(
          tr.afterThisDropOff,
          maxLines: 2,
          style: OfferLook.labelOf(context),
        ),
      ),
    ),
    if (_destinationActive)
      OfferLabel(
        key: const ValueKey<String>('on-trip-offer-on-your-way'),
        icon: SvgPicture.asset(
          AppAssets.offerOnTheWay,
          width: 46 / 3,
          height: 46 / 3,
          excludeFromSemantics: true,
        ),
        child: Text(tr.onYourWay, style: OfferLook.labelOf(context)),
      ),
  ];

  /// Exclusive, the trip labels (normal text), and the ring with the
  /// seconds left.
  Widget _offerFoot(OfferClock clock) {
    final exclusive = OfferLabel(
      key: const ValueKey<String>('on-trip-exclusive-mark'),
      icon: SvgPicture.asset(
        AppAssets.offerExclusive,
        width: 46 / 3,
        height: 46 / 3,
        excludeFromSemantics: true,
      ),
      child: Text(
        OfferBadge.exclusive().label,
        maxLines: 1,
        style: OfferLook.labelOf(context),
      ),
    );
    final timer = Semantics(
      label:
          '${tr.exclusiveSecondsS(math.max(0, clock.seconds()))}, '
          '${tr.onThisRide}',
      excludeSemantics: true,
      child: OfferTimer(clock: clock),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(49 / 3, 4, 62 / 3, 22),
      child: _labelsInDetails(context)
          // Large text: Exclusive and the time on one line, drawn smaller
          // where they do not fit (never cut), as the badges before.
          ? LayoutBuilder(
              builder: (context, box) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: box.maxWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [exclusive, const SizedBox(width: 8), timer],
                  ),
                ),
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    // Q18: while driving a rider, only Exclusive offers.
                    children: [exclusive, ..._tripLabels()],
                  ),
                ),
                const SizedBox(width: 8),
                timer,
              ],
            ),
    );
  }

  /// The offer's time to answer: [left] of a bar [span] long.
  ({Duration left, Duration span}) _offerTimeLeft(_NextTripRadarOffer offer) {
    final lifetime = _AcceptRideState._onTripOfferLifetime;
    final expires = offer.expiresAt;
    if (expires == null) return (left: lifetime, span: lifetime);
    final left = expires.difference(_AcceptRideTrip(this)._offerNow());
    if (left <= Duration.zero) {
      return (left: const Duration(milliseconds: 1), span: lifetime);
    }
    return (left: left, span: left > lifetime ? left : lifetime);
  }
}

/// The × of the next offer (owner 24 Dec): a tap in the first half second
/// after the sheet comes up refuses nothing, so a finger on its way to the
/// shield, which stands just above the sheet, never denies the offer. The
/// sheet appears in one frame (no slide), so the half second is the
/// driver's own time to see it. Each offer has its own half second.
class _FirstMoment {
  _FirstMoment() : _shown = _now();

  static const length = Duration(milliseconds: 500);
  static final _of = Expando<_FirstMoment>('next-offer first moment');

  /// The gate of [offer], started the first time its sheet is built.
  static _FirstMoment of(Object offer) => _of[offer] ??= _FirstMoment();

  /// The time of the newest frame: no timer is left behind.
  static Duration _now() => WidgetsBinding.instance.currentSystemFrameTimeStamp;

  final Duration _shown;

  bool get open => _now() - _shown >= length;
}
