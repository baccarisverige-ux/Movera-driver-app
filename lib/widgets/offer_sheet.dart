import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/pull_up_end.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/driver_distance.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/scheduled/reservation_when.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/booked_ride_badges.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/widgets/offer_sheet_parts.dart';
import 'package:movera/widgets/radar_offer_card.dart';

export 'package:movera/widgets/offer_sheet_parts.dart';

/// The white sheet of one offer (owner 24 Dec), the same for Exclusive, a
/// Radar trip on Home and a row of the Radar list: [details] with the ×
/// in the corner, a [foot] and the [bar]. The details scroll when they are
/// too tall; the foot and the bar always stay in sight.
class OfferSheet extends StatelessWidget {
  const OfferSheet({
    super.key,
    required this.cardKey,
    required this.details,
    required this.bar,
    required this.close,
    this.foot,
    this.listed = false,
    this.handle = true,
  });

  final Key cardKey;
  final Widget details;
  final Widget? foot;
  final OfferActionBar bar;
  final OfferCloseButton? close;

  /// A row of the Radar list: no handle, no round corners, no shadow, and
  /// a black line under it.
  final bool listed;

  /// Not on the edges behind the front sheet.
  final bool handle;

  /// The smallest phones: with large text the price and the foot grow less
  /// there, so both stops stay in view.
  static bool shortScreen(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 600;

  static const _corner = BorderRadius.vertical(top: Radius.circular(46 / 3));

  /// A row starts this much higher than a sheet with its handle.
  static const double _noHandle = 26 / 3;

  @override
  Widget build(BuildContext context) {
    final up = listed ? _noHandle : 0.0;
    // Nothing pulls on an offer card (owner 2026-12-25).
    final face = PullUpEndGate(
      child: Material(
        key: cardKey,
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: listed ? null : _corner,
        clipBehavior: listed ? Clip.none : Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, box) {
            final body = Padding(
              padding: EdgeInsets.only(top: 118 / 3 - up),
              child: details,
            );
            return Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (box.hasBoundedHeight)
                      Flexible(
                        child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: body,
                        ),
                      )
                    else
                      body,
                    if (foot case final foot?)
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: shortScreen(context) ? 1.5 : 2,
                        child: foot,
                      ),
                    bar,
                    if (listed)
                      // Dark mode (owner 30 Dec): the line colour between
                      // listed offers, not the text colour (no light seam).
                      ColoredBox(
                        color: MoveraTokens.of(context).offerListLine,
                        child: SizedBox(height: 7 / 3),
                      ),
                  ],
                ),
                if (!listed && handle)
                  const Positioned(
                    top: 29 / 3,
                    left: 0,
                    right: 0,
                    child: Center(child: OfferHandle()),
                  ),
                if (close case final close?)
                  Positioned(
                    // 21 pt drawn, 48 pt to touch.
                    top: listed ? 0 : 16 + 32 / 3 - 24,
                    right: 50 / 3 + 32 / 3 - 24,
                    child: close,
                  ),
              ],
            );
          },
        ),
      ),
    );
    // L-DRIVER-LARGE-TEXT (job 7b): text above 2.0 is held at 2.0.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: RideLetters(
        child: listed
            ? face
            : DecoratedBox(
                decoration: const BoxDecoration(
                  borderRadius: _corner,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x29141923),
                      blurRadius: 26 / 3,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: face,
              ),
      ),
    );
  }
}

/// What an offer says: the price with the category and its badges, the two
/// stops with their minutes and km, the rider's rating, "Cash" and "On
/// your way". Which of them show is the zone's rule ([show]).
class OfferSheetDetails extends StatelessWidget {
  const OfferSheetDetails({
    super.key,
    required this.offer,
    required this.show,
    required this.dropoff,
    required this.keyOf,
    required this.badgeKeyOf,
    this.caption,
    this.booked = false,
    this.bookedTime,
    this.onYourWay = false,
    this.trips = 0,
    this.bags = 0,
    this.bottom = 38 / 3,
  });

  final RadarOfferView offer;
  final OfferCardDetails show;

  /// The drop-off as the offer's rule writes it: the street or the area.
  final String dropoff;

  /// A part ('fare', 'pickup', 'cash') to its key.
  final String Function(String part) keyOf;
  final String Function(String part) badgeKeyOf;

  /// "Your share" over the price, when the zone shows it.
  final Widget? caption;

  /// A booked ride, and its time.
  final bool booked;
  final String? bookedTime;
  final bool onYourWay;

  /// The rider's trips and bags; 0 says nothing.
  final int trips;
  final int bags;

  /// Room under the last line.
  final double bottom;

  bool get _moreBadges =>
      offer.priority || bags > 0 || (show.badges && offer.fareBoost != null);

  Key _badge(String part) => ValueKey<String>(badgeKeyOf(part));

  @override
  Widget build(BuildContext context) {
    final pickup = show.pickupAddress
        ? RadarOfferView.street(offer.pickup)
        : driverText(DriverTexts.offerPickupNearby);
    final rating = show.riderRating ? offer.shownRating : null;
    final facts = <Widget>[
      // G4 decision 3: the rider's real rating while the zone shows it
      // (`offers.offerCard.riderRating`); none at all without one.
      if (rating != null || trips > 0)
        Wrap(
          spacing: 10,
          children: [
            if (rating != null)
              Semantics(
                label: '${tr.riderRatingLabel} $rating',
                excludeSemantics: true,
                child: OfferFact(
                  key: _badge('rating'),
                  icon: AppAssets.offerGoldStar,
                  text: rating,
                ),
              ),
            if (trips > 0)
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(20),
                child: OfferFact(
                  icon: null,
                  text: tr.tripsCount(trips),
                  textKey: _badge('trips'),
                ),
              ),
          ],
        ),
      if (show.badges && offer.cash)
        OfferFact(
          key: _badge('cash'),
          icon: AppAssets.offerCash,
          text: tr.cash,
        ),
      if (onYourWay)
        OfferFact(
          key: _badge('on-your-way'),
          icon: AppAssets.offerOnTheWay,
          text: driverText(DriverTexts.offerOnYourWay),
        ),
    ];
    return Padding(
      padding: EdgeInsets.only(left: 49 / 3, right: 62 / 3, bottom: bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?caption,
          // Large text on the smallest phones: the price is big already.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: OfferSheet.shortScreen(context) ? 1.3 : 2,
            child: _headLine(context),
          ),
          if (_moreBadges) const SizedBox(height: 6),
          OfferStops(
            keyOf: keyOf,
            pickup: OfferStopLine(
              label: driverText(DriverTexts.offerPickup),
              place: pickup,
              // How far the pickup is, unless the zone hides it; a zero is
              // a distance nobody sent.
              trailing: show.pickupDistance && offer.pickupKm > 0
                  ? '${offer.pickupMinutes} min · '
                        '${driverDistanceKm(offer.pickupKm)}'
                  : '${offer.pickupMinutes} min',
              spoken: show.pickupDistance && offer.pickupKm > 0
                  ? '${offer.pickupMinutes} min · '
                        '${_distanceText(DriverTexts.offerKmAway, offer.pickupKm)}'
                  : null,
            ),
            stops: show.stops && offer.stops > 0 ? offer.stopsLabel : null,
            dropoff: OfferStopLine(
              label: driverText(DriverTexts.offerDropoff),
              place: dropoff,
              trailing: show.tripMinutesKm
                  ? '${offer.tripMinutes} min · '
                        '${driverDistanceKm(offer.tripKm)}'
                  : null,
              spoken: show.tripMinutesKm
                  ? _distanceText(DriverTexts.offerTripLength, offer.tripKm, {
                      'minutes': offer.tripMinutes,
                    })
                  : null,
            ),
          ),
          for (final (i, fact) in facts.indexed) ...[
            SizedBox(height: i == 0 ? 9.5 : 10),
            fact,
          ],
          // Owner 2026-11-03: a booked ride always shows its badge; when it
          // is stands beside it (owner 24 Dec, wbook3).
          if (booked) ...[
            const SizedBox(height: 12),
            BookedRideBadges(
              time: bookedTime,
              when: () => ReservationWhen.ofOffer(offer.bookedAt),
              keyOf: (part) =>
                  badgeKeyOf(part == 'booked' ? 'reservation' : part),
            ),
          ],
        ],
      ),
    );
  }

  /// The price with the category, and any other badge after it.
  Widget _headLine(BuildContext context) => Wrap(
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
            key: ValueKey<String>(keyOf('fare')),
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
      OfferTag.dark(
        categoryNameText(offer.category),
        key: ValueKey<String>(keyOf('category')),
      ),
      // Q18: admin's priority or added money; the fare has it.
      if (offer.priority)
        OfferTag.of(const OfferBadge.priority(), key: _badge('priority')),
      // Admin raised the fare (Q13); the price has it.
      if (offer.fareBoost case final boost? when show.badges)
        OfferTag.of(OfferBadge.boost(boost), key: _badge('boost')),
      if (bags > 0)
        OfferTag.quiet('$bags', icon: AppAssets.offerBags, key: _badge('bags')),
    ],
  );
}

/// One stop: "Pickup", the place, and its minutes and km.
@immutable
class OfferStopLine {
  const OfferStopLine({
    required this.label,
    required this.place,
    this.trailing,
    this.spoken,
  });

  final String label;
  final String place;
  final String? trailing;

  /// [trailing] for a screen reader, in admin's words: "4 min · 1.2 km
  /// away", "16 min trip · 7.8 km". The sheet itself shows it short.
  final String? spoken;
}

/// Q20: an offer text whose "{km} km" ("{km} km away") says the distance
/// as the app writes it: "650 m away", "4.2 km away". An admin text that
/// uses {km} without the unit still gets the km number.
String _distanceText(
  DriverTextKey key,
  double km, [
  Map<String, Object> values = const {},
]) {
  const mark = '\u{E000}';
  return driverText(key, {...values, 'km': mark})
      .replaceAll('$mark km', driverDistanceKm(km))
      .replaceAll(mark, km.toStringAsFixed(1));
}

/// The two stop lines. The place is shortened before its minutes, never
/// the minutes. Where a line would leave the place too little room (small
/// phones, large text, long words) both places get a line of their own.
class OfferStops extends StatelessWidget {
  const OfferStops({
    super.key,
    required this.pickup,
    required this.dropoff,
    required this.keyOf,
    this.stops,
  });

  /// 'pickup', 'dropoff', 'stops' to a key's text.
  final String Function(String part) keyOf;

  final OfferStopLine pickup;
  final OfferStopLine dropoff;

  /// "1 stop" between them.
  final String? stops;

  static const double _gap = 14 / 3;
  static const double _sides = 10;

  static TextStyle _label(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).offerText,
    fontSize: 15,
    height: 20 / 15,
    letterSpacing: -.21,
  );
  static TextStyle _place(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).text,
    fontSize: 47 / 3,
    height: 60 / 47,
    fontWeight: FontWeight.w600,
    letterSpacing: -.22,
  );
  static TextStyle _value(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).offerText,
    fontSize: 43 / 3,
    height: 60 / 43,
    letterSpacing: -.2,
  );

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    double wide(String? text, TextStyle style) {
      if (text == null) return 0;
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return LayoutBuilder(
      builder: (context, box) {
        bool tight(OfferStopLine s) {
          final room =
              box.maxWidth -
              wide(s.label, _label(context)) -
              _gap -
              (s.trailing == null
                  ? 0
                  : wide(s.trailing, _value(context)) + _sides);
          return room <
              math.min(wide(s.place, _place(context)) + 1, scaler.scale(96));
        }

        final two = tight(pickup) || tight(dropoff);
        bool shared(OfferStopLine s) =>
            (wide(s.label, _label(context)) +
                    _sides +
                    wide(s.trailing, _value(context))) *
                _least <=
            box.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _line(
              context,
              pickup,
              keyOf('pickup'),
              box.maxWidth,
              two: two,
              shared: shared(pickup),
            ),
            if (stops case final stops?)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  stops,
                  key: ValueKey<String>(keyOf('stops')),
                  style: _value(context),
                ),
              ),
            SizedBox(height: two ? 6 : 1.5),
            _line(
              context,
              dropoff,
              keyOf('dropoff'),
              box.maxWidth,
              two: two,
              shared: shared(dropoff),
            ),
          ],
        );
      },
    );
  }

  /// How much smaller a label and its minutes may be drawn to share one
  /// line; under this the minutes take the next line.
  static const double _least = .72;

  Widget _line(
    BuildContext context,
    OfferStopLine stop,
    String key,
    double width, {
    required bool two,
    required bool shared,
  }) {
    final place = Text(
      stop.place,
      key: ValueKey<String>('$key-place'),
      maxLines: two ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: _place(context),
    );
    final value = stop.trailing == null
        ? null
        : Text(
            stop.trailing!,
            key: ValueKey<String>('$key-trailing'),
            semanticsLabel: stop.spoken,
            maxLines: 1,
            style: _value(context),
          );
    final label = Text(stop.label, style: _label(context));
    return MergeSemantics(
      child: Column(
        key: ValueKey<String>(key),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: two
            ? [
                if (value == null)
                  label
                else if (shared)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: width),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          label,
                          const SizedBox(width: _sides),
                          value,
                        ],
                      ),
                    ),
                  )
                else ...[
                  label,
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: value,
                  ),
                ],
                place,
              ]
            : [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    label,
                    const SizedBox(width: _gap),
                    Expanded(child: place),
                    if (value != null) ...[
                      const SizedBox(width: _sides),
                      value,
                    ],
                  ],
                ),
              ],
      ),
    );
  }
}
