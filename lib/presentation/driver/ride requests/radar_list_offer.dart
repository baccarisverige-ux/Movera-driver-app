import 'package:flutter/material.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/driver_distance.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/widgets/radar_offer_card.dart';

/// One offer of the Radar list (owner 24 Dec): the same white sheet as the
/// Exclusive offer, from edge to edge, its [matchBar] and a black line
/// under it. Every fact of [RadarOfferCard] shows under the same rule.
class RadarListOffer extends StatelessWidget {
  const RadarListOffer({
    super.key,
    required this.offer,
    required this.matchBar,
    this.onDismiss,
    this.details,
  });

  final RadarOfferView offer;
  final Widget matchBar;

  /// The ×; null while it takes no touch.
  final VoidCallback? onDismiss;

  /// Which details show (Q14); the admin's choice by default.
  final OfferCardDetails? details;

  @override
  Widget build(BuildContext context) {
    // As the Exclusive sheet: text above 2.0 is held at 2.0.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: RideLetters(
        child: DecoratedBox(
          key: ValueKey<String>('radar-offer-card-${offer.id}'),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: MoveraPageColors.ink, width: 7 / 3),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 7 / 3),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        49 / 3,
                        92 / 3,
                        62 / 3,
                        20,
                      ),
                      child: _details(),
                    ),
                    Positioned(
                      // 21 pt drawn, 48 pt to touch.
                      top: 0,
                      right: 50 / 3 + 32 / 3 - 24,
                      child: _Dismiss(id: offer.id, onTap: onDismiss),
                    ),
                  ],
                ),
                matchBar,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _details() {
    final show = details ?? DriverOfferRules.current.card;
    final id = offer.id;
    // G4 decision 3: only a real rating, and only while the zone's switch
    // (`offers.offerCard.riderRating`) is on.
    final rating = show.riderRating ? offer.shownRating : null;
    final trips = show.riderRating && offer.riderTrips > 0
        ? tr.tripsCount(offer.riderTrips)
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (show.netFare)
          Padding(
            // Clear of the ×.
            padding: const EdgeInsets.only(right: 40),
            child: Text(
              driverText(DriverTexts.offerYourShare),
              key: const ValueKey<String>('radar-offer-net-fare'),
              style: _quiet,
            ),
          ),
        _headLine(show),
        if (offer.priority ||
            offer.reservationTime != null ||
            (show.badges && (offer.fareBoost != null || offer.bags > 0)))
          const SizedBox(height: 6),
        ExclusiveStops(
          pickup: ExclusiveStop(
            label: tr.pickup,
            place: show.pickupAddress
                ? RadarOfferView.street(offer.pickup)
                : driverText(DriverTexts.offerPickupNearby),
            trailing: show.pickupDistance
                ? '${offer.pickupMinutes} min · '
                      '${driverDistanceKm(offer.pickupKm)}'
                : '${offer.pickupMinutes} min',
          ),
          stops: show.stops && offer.stops > 0 ? offer.stopsLabel : null,
          dropoff: ExclusiveStop(
            label: tr.dropOff,
            place: RadarOfferView.area(offer.dropoff),
            trailing: show.tripMinutesKm
                ? '${offer.tripMinutes} min · '
                      '${driverDistanceKm(offer.tripKm)}'
                : null,
          ),
        ),
        if (rating != null) ...[
          const SizedBox(height: 9.5),
          Semantics(
            label: [
              '${tr.riderRatingLabel} $rating',
              if (trips != null) trips,
            ].join(', '),
            excludeSemantics: true,
            child: ExclusiveFact(
              key: ValueKey<String>('radar-offer-rating-$id'),
              icon: AppAssets.offerGoldStar,
              text: [rating, if (trips != null) trips].join(' · '),
            ),
          ),
        ] else if (trips != null) ...[
          const SizedBox(height: 9.5),
          Text(
            trips,
            key: ValueKey<String>('radar-offer-trips-$id'),
            style: _quiet,
          ),
        ],
        if (show.badges && offer.cash) ...[
          const SizedBox(height: 10),
          ExclusiveFact(
            key: ValueKey<String>('radar-offer-cash-$id'),
            icon: AppAssets.offerCash,
            text: tr.cash,
          ),
        ],
        if (offer.onYourWay) ...[
          const SizedBox(height: 10),
          ExclusiveFact(
            key: ValueKey<String>('radar-offer-on-your-way-$id'),
            icon: AppAssets.offerOnYourWay,
            text: driverText(DriverTexts.offerOnYourWay),
          ),
        ],
      ],
    );
  }

  /// The price with the category, and any other badge after it.
  Widget _headLine(OfferCardDetails show) {
    final id = offer.id;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            // The fare with any pickup pay added: one total.
            child: Text(
              offer.shownFare(show),
              key: ValueKey<String>('radar-offer-fare-$id'),
              maxLines: 1,
              style: const TextStyle(
                color: ExclusiveLook.ink,
                fontSize: 92 / 3,
                height: 117 / 92,
                fontWeight: FontWeight.w700,
                letterSpacing: -.43,
              ),
            ),
          ),
        ),
        ExclusiveTag.dark(
          categoryNameText(offer.category),
          key: ValueKey<String>('radar-offer-category-$id'),
        ),
        // Q18: admin's priority or added money; the fare has it.
        if (offer.priority)
          ExclusiveTag.of(
            const OfferBadge.priority(),
            key: ValueKey<String>('radar-offer-priority-$id'),
          ),
        // Owner 2026-11-03: a booked ride always shows its badge.
        if (offer.reservationTime case final time?)
          ExclusiveTag.of(
            OfferBadge.reservation(time),
            key: ValueKey<String>('radar-offer-reservation-$id'),
          ),
        if (offer.fareBoost case final boost? when show.badges)
          ExclusiveTag.of(
            OfferBadge.boost(boost),
            key: ValueKey<String>('radar-offer-boost-$id'),
          ),
        if (show.badges && offer.bags > 0)
          ExclusiveTag.of(
            OfferBadge(label: '${offer.bags}', icon: AppAssets.offerBags),
            key: ValueKey<String>('radar-offer-bags-$id'),
          ),
      ],
    );
  }

  static const _quiet = TextStyle(
    color: ExclusiveLook.quiet,
    fontSize: 43 / 3,
    height: 1.24,
    letterSpacing: -.2,
  );
}

enum RadarListMatch { open, matching, gone }

/// Holds the place of the shared Match bar (claude/dm4-offers) until that is
/// pushed: no movement of its own.
class RadarListMatchBar extends StatelessWidget {
  const RadarListMatchBar({super.key, required this.state, this.onTap});

  final RadarListMatch state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 176 / 3),
        alignment: Alignment.center,
        color: ExclusiveLook.accept.withValues(alpha: onTap == null ? .45 : 1),
        child: Text(
          driverText(
            state == RadarListMatch.matching
                ? DriverTexts.offerMatching
                : DriverTexts.offerMatch,
          ),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 64 / 3,
            height: 1.24,
            fontWeight: FontWeight.w700,
            letterSpacing: -.3,
          ),
        ),
      ),
    ),
  );
}

/// The small × at the top right: hides the offer.
class _Dismiss extends StatelessWidget {
  const _Dismiss({required this.id, required this.onTap});

  final String id;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: tr.closeOffer,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      key: ValueKey<String>('radar-offer-dismiss-$id'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: Align(
          alignment: const Alignment(0, -.45),
          child: Container(
            width: 64 / 3,
            height: 64 / 3,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: MoveraPageColors.body,
              shape: BoxShape.circle,
            ),
            child: MoveraStrokeIcon(
              MoveraStroke.close,
              size: 34 / 3,
              color: onTap == null
                  ? const Color(0xFFB4B8BF)
                  : ExclusiveLook.quiet,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Around an offer of the list. When it is [gone] its bar says so first,
/// then the offer fades and the next one moves up in its place; without
/// movement it just leaves.
class RadarListLeaving extends StatefulWidget {
  const RadarListLeaving({super.key, required this.gone, required this.child});

  final bool gone;
  final Widget child;

  /// The words stay this long, then the offer leaves.
  static const Duration words = Duration(milliseconds: 1300);
  static const Duration leaving = Duration(milliseconds: 700);

  @override
  State<RadarListLeaving> createState() => _RadarListLeavingState();
}

class _RadarListLeavingState extends State<RadarListLeaving>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    // The words stay as long with reduced motion.
    animationBehavior: AnimationBehavior.preserve,
    duration: RadarListLeaving.words + RadarListLeaving.leaving,
  );

  /// 1 = all of it, 0 = gone.
  late final Animation<double> _left = Tween<double>(begin: 1, end: 0).animate(
    CurvedAnimation(
      parent: _time,
      curve: const Interval(1300 / 2000, 1, curve: Curves.easeOutCubic),
    ),
  );

  @override
  void initState() {
    super.initState();
    if (widget.gone) _time.forward();
  }

  @override
  void didUpdateWidget(RadarListLeaving old) {
    super.didUpdateWidget(old);
    if (widget.gone == old.gone) return;
    if (widget.gone) {
      _time.forward(from: 0);
    } else {
      _time.value = 0;
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _left,
      builder: (context, child) {
        final left = still && _left.value < 1 ? 0.0 : _left.value;
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: left,
            child: Opacity(opacity: left, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}
