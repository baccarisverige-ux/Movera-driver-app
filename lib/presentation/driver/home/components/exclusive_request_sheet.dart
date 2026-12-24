import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/driver_distance.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/home/components/exclusive_sheet_parts.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/widgets/radar_offer_card.dart';

export 'package:movera/presentation/driver/home/components/exclusive_sheet_parts.dart';

/// The Exclusive offer on Home (owner 24 Dec): the whole white sheet with
/// its handle and ×, the price with the category, "Pickup" and "Drop-off"
/// with their minutes and km, the rider's rating, "Cash", the words
/// "Exclusive for you" beside the time left, and the blue Accept bar down
/// to the screen's edge. The details scroll when they are too tall; the
/// time left and Accept always stay in sight.
class ExclusiveRequestSheet extends StatelessWidget {
  const ExclusiveRequestSheet({
    super.key,
    required this.offer,
    required this.clock,
    this.claiming = false,
    this.onAccept,
    this.onSkip,
    this.reservation = false,
    this.reservationTime,
    this.onYourWay = false,
    this.details,
    String? lead,
  }) : _lead = lead;

  final RadarOfferView offer;

  /// The time left to accept.
  final ExclusiveClock clock;

  /// Accept is with dispatch: the bar says "Accepting…".
  final bool claiming;

  /// The whole bar; null while it is locked.
  final VoidCallback? onAccept;

  /// The ×; null while a claim is deciding.
  final VoidCallback? onSkip;

  /// A reservation close to pickup with no driver yet, and its time.
  final bool reservation;
  final String? reservationTime;

  /// Destination mode is on and the trip goes the driver's way.
  final bool onYourWay;

  /// Which details show (Q14); the admin's choice by default.
  final OfferCardDetails? details;

  /// "Exclusive for you", or "Assigned by Movera" for a ride Movera
  /// assigned (Q29).
  final String? _lead;

  String get lead => _lead ?? defaultLead;

  static String get defaultLead => tr.exclusiveForYou;

  /// The sheet's height in the approved picture, until it is measured.
  static double usualHeight(BuildContext context) =>
      243 + ExclusiveAcceptBar.heightOf(context);

  static bool _short(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 600;

  static const _corner = BorderRadius.vertical(top: Radius.circular(46 / 3));

  @override
  Widget build(BuildContext context) {
    // L-DRIVER-LARGE-TEXT (job 7b): text above 2.0 is held at 2.0.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: RideLetters(
        child: DecoratedBox(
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
          child: Material(
            key: ValueKey<String>('exclusive-offer-card-${offer.id}'),
            color: Colors.white,
            borderRadius: _corner,
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, box) {
                final details = Padding(
                  padding: const EdgeInsets.only(top: 118 / 3),
                  child: _details(context),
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
                              child: details,
                            ),
                          )
                        else
                          details,
                        MediaQuery.withClampedTextScaling(
                          maxScaleFactor: _short(context) ? 1.5 : 2,
                          child: _foot(),
                        ),
                        ExclusiveAcceptBar(claiming: claiming, onTap: onAccept),
                      ],
                    ),
                    const Positioned(
                      top: 29 / 3,
                      left: 0,
                      right: 0,
                      child: Center(child: ExclusiveHandle()),
                    ),
                    Positioned(
                      // 21 pt drawn, 48 pt to touch.
                      top: 16 + 32 / 3 - 24,
                      right: 50 / 3 + 32 / 3 - 24,
                      child: ExclusiveSkipButton(onTap: onSkip),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(BuildContext context) {
    final show = details ?? DriverOfferRules.current.card;
    final id = offer.id;
    final pickup = show.pickupAddress
        ? RadarOfferView.street(offer.pickup)
        : driverText(DriverTexts.offerPickupNearby);
    final dropoff = show.dropoffAreaOnly
        ? RadarOfferView.area(offer.dropoff)
        : RadarOfferView.street(offer.dropoff);
    final rating = show.riderRating ? offer.shownRating : null;
    final cash = show.badges && offer.cash;
    return Padding(
      padding: const EdgeInsets.only(left: 49 / 3, right: 62 / 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Large text on the smallest phones: the price is big already, so
          // it grows less there and both stops stay in view.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: _short(context) ? 1.3 : 2,
            child: _headLine(show),
          ),
          if (offer.priority ||
              reservation ||
              onYourWay ||
              (show.badges && offer.fareBoost != null))
            const SizedBox(height: 6),
          ExclusiveStops(
            pickup: ExclusiveStop(
              label: tr.pickup,
              place: pickup,
              // How far the pickup is, unless the zone hides it; a zero is
              // a distance nobody sent.
              trailing: show.pickupDistance && offer.pickupKm > 0
                  ? '${offer.pickupMinutes} min · '
                        '${driverDistanceKm(offer.pickupKm)}'
                  : '${offer.pickupMinutes} min',
            ),
            stops: show.stops && offer.stops > 0 ? offer.stopsLabel : null,
            dropoff: ExclusiveStop(
              label: tr.dropOff,
              place: dropoff,
              trailing: show.tripMinutesKm
                  ? '${offer.tripMinutes} min · '
                        '${driverDistanceKm(offer.tripKm)}'
                  : null,
            ),
          ),
          // G4 decision 3: the rider's real rating while the zone shows it
          // (`offers.offerCard.riderRating`); none at all without one.
          if (rating != null) ...[
            const SizedBox(height: 9.5),
            Semantics(
              label: '${tr.riderRatingLabel} $rating',
              excludeSemantics: true,
              child: ExclusiveFact(
                key: ValueKey<String>('exclusive-offer-rating-$id'),
                icon: AppAssets.offerGoldStar,
                text: rating,
              ),
            ),
          ],
          if (cash) ...[
            const SizedBox(height: 10),
            ExclusiveFact(
              key: ValueKey<String>('exclusive-offer-cash-$id'),
              icon: AppAssets.offerCash,
              text: tr.cash,
            ),
          ],
          const SizedBox(height: 38 / 3),
        ],
      ),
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
              key: const ValueKey<String>('exclusive-fare'),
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
          textKey: const ValueKey<String>('exclusive-category'),
        ),
        // Q18: admin's priority or added money; the fare has it.
        if (offer.priority)
          ExclusiveTag.of(
            const OfferBadge.priority(),
            key: ValueKey<String>('exclusive-offer-priority-$id'),
          ),
        // Owner 2026-11-03: a booked ride always shows its badge.
        if (reservation)
          ExclusiveTag.of(
            OfferBadge.reservation(reservationTime),
            key: ValueKey<String>('exclusive-offer-reservation-$id'),
          ),
        // Admin raised the fare (Q13); the price has it.
        if (offer.fareBoost case final boost? when show.badges)
          ExclusiveTag.of(
            OfferBadge.boost(boost),
            key: ValueKey<String>('exclusive-offer-boost-$id'),
          ),
        if (onYourWay)
          ExclusiveTag.of(
            OfferBadge.note(driverText(DriverTexts.offerOnYourWay)),
            key: ValueKey<String>('exclusive-offer-on-your-way-$id'),
          ),
      ],
    );
  }

  /// "Exclusive for you" and the time left, over the Accept bar.
  Widget _foot() => Padding(
    padding: const EdgeInsets.fromLTRB(49 / 3, 4, 62 / 3, 22),
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ExclusiveLabel(
              key: const ValueKey<String>('exclusive-lead'),
              icon: SvgPicture.asset(
                AppAssets.offerExclusive,
                width: 46 / 3,
                height: 46 / 3,
                excludeFromSemantics: true,
              ),
              child: KeepWordsText(
                lead,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ExclusiveLook.label,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ExclusiveTimer(clock: clock),
      ],
    ),
  );
}

/// One stop: "Pickup", the place, and its minutes and km.
@immutable
class ExclusiveStop {
  const ExclusiveStop({
    required this.label,
    required this.place,
    this.trailing,
  });

  final String label;
  final String place;
  final String? trailing;
}

/// The two stop lines. The place is shortened before its minutes, never
/// the minutes. Where a line would leave the place too little room (small
/// phones, large text, long words) both places get a line of their own.
class ExclusiveStops extends StatelessWidget {
  const ExclusiveStops({
    super.key,
    required this.pickup,
    required this.dropoff,
    this.stops,
  });

  final ExclusiveStop pickup;
  final ExclusiveStop dropoff;

  /// "1 stop" between them.
  final String? stops;

  static const double _gap = 14 / 3;
  static const double _sides = 10;

  static const _label = TextStyle(
    color: ExclusiveLook.text,
    fontSize: 15,
    height: 20 / 15,
    letterSpacing: -.21,
  );
  static const _place = TextStyle(
    color: ExclusiveLook.ink,
    fontSize: 47 / 3,
    height: 60 / 47,
    fontWeight: FontWeight.w600,
    letterSpacing: -.22,
  );
  static const _value = TextStyle(
    color: ExclusiveLook.text,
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
        bool tight(ExclusiveStop s) {
          final room =
              box.maxWidth -
              wide(s.label, _label) -
              _gap -
              (s.trailing == null ? 0 : wide(s.trailing, _value) + _sides);
          return room < math.min(wide(s.place, _place) + 1, scaler.scale(96));
        }

        final two = tight(pickup) || tight(dropoff);
        bool shared(ExclusiveStop s) =>
            (wide(s.label, _label) + _sides + wide(s.trailing, _value)) *
                _least <=
            box.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _line(
              pickup,
              'exclusive-pickup',
              box.maxWidth,
              two: two,
              shared: shared(pickup),
            ),
            if (stops case final stops?)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  stops,
                  key: const ValueKey<String>('exclusive-stops'),
                  style: _value,
                ),
              ),
            SizedBox(height: two ? 6 : 1.5),
            _line(
              dropoff,
              'exclusive-dropoff',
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
    ExclusiveStop stop,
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
      style: _place,
    );
    final value = stop.trailing == null
        ? null
        : Text(
            stop.trailing!,
            key: ValueKey<String>('$key-trailing'),
            maxLines: 1,
            style: _value,
          );
    final label = Text(stop.label, style: _label);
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
