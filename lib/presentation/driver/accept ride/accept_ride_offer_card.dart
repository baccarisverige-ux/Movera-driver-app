part of 'accept_ride.dart';

// Rule 25 split (owner 2026-11-07, "split first"): moved word for word out of
// accept_ride_panel.dart (no behaviour change). The incoming next-trip offer card.
extension _AcceptRideOfferCard on _AcceptRideState {
  /// The next-trip offer over the ride. A rider is on board, so the shield
  /// (Call 112) stands above the card, never under it, with room between
  /// them so that no finger takes the offer by mistake. The sheet is away
  /// while the offer is up, so its red button stands on the other side.
  Widget _buildOfferLayer(BuildContext context) => Positioned(
    key: const ValueKey<String>('on-trip-radar-layer'),
    left: 12,
    right: 12,
    top: RideTop.blackBottom(context) + 8,
    bottom: MediaQuery.paddingOf(context).bottom + 12,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _AcceptRidePanel(this)._mapOverlay(
              child: RideRedButton(
                key: const ValueKey<String>('active-ride-cancel-above-offer'),
                label: _AcceptRideNewSheet(this)._cancelWord,
                onTap: _AcceptRideTripOptions(this)._showCancellationReasons,
              ),
            ),
            _AcceptRidePanel(this)._mapOverlay(
              child: _AcceptRidePanel(
                this,
              )._shieldButton('active-ride-safety-above-offer'),
            ),
          ],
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

  static bool _offerTextLarge(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 12;

  Widget _buildIncomingRideCard() {
    final offer = _nextTripRadarOffer;
    if (offer == null) {
      return const SizedBox.shrink();
    }
    const alertCoral = Color(0xFFFF765C);
    // On-trip Exclusive (2026-11-08): a server offer counts down to its
    // own `expiresAt`; a demo offer has the whole admin time.
    final (:left, :span) = _offerTimeLeft(offer);

    // Large text: what the offer is scrolls; the count-down, Deny and Accept
    // stay whole.
    final large = _offerTextLarge(context);
    // Tapping machine (seed 52): at large text the category and "On your
    // way" badges alone were wider than the card. Normal text: the row as
    // before. Large text: the same row, drawn smaller where it does not fit
    // (never cut); the last badge keeps its ellipsis at the card's width.
    Widget badgeRow(Widget Function(Widget) wrapLast) => Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFE9EEF1),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            categoryNameText(offer.category),
            style: const TextStyle(
              color: _AcceptRideState._ink,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (_destinationActive) ...[
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: _AcceptRideState._ink,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              tr.onYourWay,
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
        const SizedBox(width: 7),
        wrapLast(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: alertCoral.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              tr.afterThisDropOff,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(0xFFB84F3D),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
    final badges = <Widget>[
      if (large)
        LayoutBuilder(
          builder: (context, box) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: badgeRow(
              (badge) => ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth),
                child: badge,
              ),
            ),
          ),
        )
      else
        badgeRow((badge) => Flexible(child: badge)),
      const SizedBox(height: 10),
      // Q18: while driving a rider, only Exclusive offers. G4-E7: the
      // mark alone, no "why you got this trip" line.
      const Row(
        children: [
          OfferBadge.exclusive(key: ValueKey<String>('on-trip-exclusive-mark')),
        ],
      ),
    ];
    final price = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // L-DRIVER-LARGE-TEXT: the whole price with its currency on one
          // line. Where it fits (normal text) nothing changes; where it did
          // not, it is drawn smaller instead of cut to "10…".
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Text(
                offer.shownFare,
                key: const ValueKey<String>('on-trip-offer-price'),
                maxLines: 1,
                style: const TextStyle(
                  color: _AcceptRideState._ink,
                  fontSize: 30,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.9,
                ),
              ),
            ),
          ),
          // G4 decision 3: no made-up rating when the server sent none.
          if (offer.rating > 0) ...[
            const SizedBox(width: 8),
            const MoveraLineIcon(
              mark: MoveraMark.star,
              color: Color(0xFFD7A02C),
              size: 16,
            ),
            const SizedBox(width: 4),
            Text(
              offer.rating.toStringAsFixed(2),
              // L-OFFER-MINUTES-SV-FR: above text 2.0 the rating is held at
              // 2.0 like the rest of the card; only the price grows.
              textScaler: MediaQuery.textScalerOf(context).scale(1) > 2.0
                  ? const TextScaler.linear(2.0)
                  : null,
              style: const TextStyle(
                color: Color(0xFF6F7B82),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    ];
    final after = <Widget>[
      const SizedBox(height: 5),
      Text(
        tr.availableAfterYourCurrentDropOff,
        style: TextStyle(
          color: _AcceptRideState._muted,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ];
    final countDown = <Widget>[
      const SizedBox(height: 10),
      TweenAnimationBuilder<double>(
        key: ValueKey<String>('on-trip-offer-${offer.id}'),
        tween: Tween<double>(
          begin: left.inMilliseconds / span.inMilliseconds,
          end: 0,
        ),
        duration: left,
        builder: (context, remaining, _) {
          final seconds = (remaining * (span.inMilliseconds / 1000)).ceil();
          return Column(
            children: [
              Row(
                children: [
                  const MoveraLineIcon(
                    mark: MoveraMark.timer,
                    color: _AcceptRideState._ink,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr.exclusiveSecondsS(seconds),
                      maxLines: large ? null : 1,
                      overflow: large ? null : TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _AcceptRideState._ink,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (!large) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        tr.onThisRide,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF8A9499),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  value: remaining,
                  backgroundColor: const Color(0xFFF0E8E5),
                  valueColor: const AlwaysStoppedAnimation<Color>(alertCoral),
                ),
              ),
            ],
          );
        },
      ),
    ];
    // L-OFFER-MINUTES-SV-FR: above text 1.5 a minute line may take a second
    // line, so "Durée de la course : 16 min" keeps its number. At text 1.0
    // and 1.5 it stays one line as before.
    final wrapMinutes = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    final places = <Widget>[
      const SizedBox(height: 12),
      const Divider(height: 1, color: Color(0xFFE4E8EA)),
      const SizedBox(height: 11),
      _offerLocationRow(
        color: const Color(0xFF215277),
        title: tr.pickupMinutesMinAway(offer.pickupMinutes),
        subtitle: offer.pickup,
        wrapTitle: wrapMinutes,
      ),
      const SizedBox(height: 9),
      _offerLocationRow(
        color: _AcceptRideState._ink,
        title: tr.tripMinutesMinTrip(offer.tripMinutes),
        subtitle: offer.dropoff,
        wrapTitle: wrapMinutes,
      ),
    ];
    // L-ACCEPT-BREAKS-SV-FR: above text 1.5 a button word ("Acceptera",
    // "Accepter") stays whole on one line; where it is too wide it is drawn
    // a little smaller, never smaller than at text 1.0 (the button is wider
    // than the word at 1.0). At text 1.0 and 1.5 nothing changes.
    Widget wholeWordLabel(Widget label) =>
        wrapMinutes ? FittedBox(fit: BoxFit.scaleDown, child: label) : label;
    final buttons = <Widget>[
      const SizedBox(height: 13),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: const ValueKey<String>('on-trip-radar-deny'),
              onPressed: _AcceptRideTripRadar(this)._denyNextTripRadar,
              style: OutlinedButton.styleFrom(
                foregroundColor: _AcceptRideState._ink,
                side: const BorderSide(color: Color(0xFFD5DCDF)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                minimumSize: const Size(0, 42),
              ),
              child: wholeWordLabel(
                Text(
                  tr.deny,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              key: const ValueKey<String>('on-trip-radar-match-next'),
              onPressed: _AcceptRideTripRadar(this)._acceptNextTripRadar,
              style: FilledButton.styleFrom(
                elevation: 0,
                backgroundColor: const Color(0xFF252E3A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                minimumSize: const Size(0, 42),
              ),
              child: wholeWordLabel(
                Text(
                  driverText(DriverTexts.offerAccept),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ];

    return Material(
      key: const ValueKey<String>('on-trip-radar-offer-button'),
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: alertCoral.withValues(alpha: 0.55),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: alertCoral.withValues(alpha: 0.12),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: const Color(0xFF11181C).withValues(alpha: 0.14),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        // L-DRIVER-LARGE-TEXT: where the minutes or the price did not fit
        // (above text 2.0, or at 2.0 on a short screen such as 375 x 667) the
        // price and the two minute lines come first in the scrolling part,
        // the badges after them, and the buttons are held at text 2.0.
        // Everywhere else the order is as before.
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            // Job 19 (a): above text 1.5 on a short box (320 x 568) the
            // minutes come first too, so they are in sight without a scroll.
            final first =
                large &&
                (scale > 2.0 ||
                    (scale >= 2.0 && box.maxHeight < 560) ||
                    (scale > 1.5 && box.maxHeight < 480));
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: first
                  ? [
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ...price,
                              // Above text 2.0 the minute lines and the
                              // addresses are held at text 2.0 (choice A).
                              MediaQuery.withClampedTextScaling(
                                maxScaleFactor: 2.0,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  // L-OFFER-MINUTES-SV-FR: a smaller gap
                                  // around the line (6 + 6, not 12 + 11),
                                  // so a two-line French trip minute stays
                                  // in view at 320 x 568.
                                  children: [
                                    const SizedBox(height: 6),
                                    places[1],
                                    const SizedBox(height: 6),
                                    ...places.skip(3),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              // L-OFFER-MINUTES-SV-FR: the badges, the
                              // count-down and the buttons held at text 2.0
                              // too ("Offre exclusive" did not fit at 3.12,
                              // and a two-line count-down hid the minutes).
                              MediaQuery.withClampedTextScaling(
                                maxScaleFactor: 2.0,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [...badges, ...after],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 2.0,
                        child: Column(children: countDown),
                      ),
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 2.0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: buttons,
                        ),
                      ),
                    ]
                  : large
                  ? [
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ...badges,
                              const SizedBox(height: 11),
                              ...price,
                              ...after,
                              ...places,
                            ],
                          ),
                        ),
                      ),
                      ...countDown,
                      ...buttons,
                    ]
                  : [
                      ...badges,
                      const SizedBox(height: 11),
                      ...price,
                      ...after,
                      ...countDown,
                      ...places,
                      ...buttons,
                    ],
            );
          },
        ),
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

  Widget _offerLocationRow({
    required Color color,
    required String title,
    required String subtitle,
    bool wrapTitle = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 10,
          height: 10,
          margin: const EdgeInsets.only(top: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2.5),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: wrapTitle ? null : 1,
                overflow: wrapTitle ? null : TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _AcceptRideState._ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _AcceptRideState._muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
