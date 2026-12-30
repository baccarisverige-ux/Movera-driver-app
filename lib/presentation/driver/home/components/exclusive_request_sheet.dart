import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/offer_sheet.dart';
import 'package:movera/widgets/radar_offer_card.dart';

export 'package:movera/widgets/offer_sheet_parts.dart';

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
  final OfferClock clock;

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
      243 + OfferActionBar.heightOf(context);

  @override
  Widget build(BuildContext context) {
    final show = details ?? DriverOfferRules.current.card;
    final id = offer.id;
    return OfferSheet(
      cardKey: ValueKey<String>('exclusive-offer-card-$id'),
      details: OfferSheetDetails(
        offer: offer,
        show: show,
        dropoff: show.dropoffAreaOnly
            ? RadarOfferView.area(offer.dropoff)
            : RadarOfferView.street(offer.dropoff),
        keyOf: (part) => 'exclusive-$part',
        badgeKeyOf: (part) => 'exclusive-offer-$part-$id',
        booked: reservation,
        bookedTime: reservationTime,
        onYourWay: onYourWay,
      ),
      foot: _foot(context),
      bar: OfferActionBar(
        key: const ValueKey<String>('home-radar-exclusive'),
        touchKey: const ValueKey<String>('exclusive-radar-touch-target'),
        word: driverText(DriverTexts.offerAccept),
        askingWord: tr.offerAccepting,
        answer: claiming ? OfferAnswer.asking : OfferAnswer.ready,
        breathes: true,
        onTap: onAccept,
      ),
      close: OfferCloseButton(
        touchKey: const ValueKey<String>('direct-offer-dismiss'),
        label: tr.skipExclusiveOffer,
        onTap: onSkip,
      ),
    );
  }

  /// "Exclusive for you" and the time left, over the Accept bar.
  Widget _foot(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(49 / 3, 4, 62 / 3, 22),
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: OfferLabel(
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
                style: OfferLook.labelOf(context),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        OfferTimer(clock: clock),
      ],
    ),
  );
}
