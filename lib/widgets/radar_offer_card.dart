import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/dispatch/pickup_pay.dart';
import 'package:movera/widgets/offer_sheet.dart';

/// What a Radar offer card shows. The same card is used on Home (the deck
/// above the radar) and in the full-screen Live list.
class RadarOfferView {
  const RadarOfferView({
    required this.id,
    required this.category,
    required this.payment,
    required this.rating,
    required this.fare,
    required this.pickupMinutes,
    required this.pickupKm,
    required this.tripMinutes,
    required this.tripKm,
    required this.pickup,
    required this.dropoff,
    this.bags = 0,
    this.reservationTime,
    this.bookedAt,
    this.fareBoost,
    this.stops = 0,
    this.riderTrips = 0,
    this.pickupPay,
    this.priority = false,
    this.driverBonus,
    this.driverEarnings,
    this.onYourWay = false,
  });

  final String id;
  final String category;

  /// How the rider pays, e.g. "Card", "Apple Pay" or "Cash". The card only
  /// says it when it is cash (see [cash]).
  final String payment;

  /// The rider's rating as dispatch sent it (`Offer.riderRating`), e.g.
  /// "4.87"; '' (or anything not a 0–5 number) when the rider has none.
  /// The card shows [shownRating].
  final String rating;

  /// The rider's fare label as dispatch sent it, e.g. "104,80 kr". The
  /// card never shows it (owner decision 2026-10-26): see [shownFare].
  final String fare;
  final int pickupMinutes;
  final double pickupKm;
  final int tripMinutes;
  final double tripKm;
  final String pickup;
  final String dropoff;
  final int bags;

  /// A reservation close to pickup that joined the Radar trips: its pickup
  /// time, e.g. "07:40". The card then shows a "Reservation" badge, and
  /// never "Exclusive" (notes E5).
  final String? reservationTime;

  /// A booked ride's whole pickup time, for when it is ("In 28 min").
  final DateTime? bookedAt;

  /// Admin raised the fare because no driver was near the pickup, e.g.
  /// "+40 kr". [fare] is already the new fare (Q13).
  final String? fareBoost;

  /// Stops between pickup and drop-off.
  final int stops;

  /// The rider's trips; 0 when not known.
  final int riderTrips;

  /// Q18: admin's priority or Movera-paid bonus: the red "Priority"
  /// badge. [fare] is already the total with the bonus.
  final bool priority;

  /// Movera's bonus already in [fare], e.g. "40 kr" (Q16); no commission
  /// is taken on it when the card shows the driver's share.
  final String? driverBonus;

  /// The server's driver net (`Offer.driverEarnings`), e.g. "170,00 kr":
  /// the card shows it (driver-r5-1); null for demo offers, whose [fare]
  /// is reduced by the demo's commission instead.
  final String? driverEarnings;

  /// Pickup pay worked out when the offer shows; null for none.
  final PickupPayQuote? pickupPay;

  /// Q2 (owner 2026-11-07): destination mode is on and the drop-off is on
  /// the way; the card shows [DriverTexts.offerOnYourWay].
  final bool onYourWay;

  /// The amount the card shows: the driver's own money
  /// ([OfferCardDetails.fare]: [driverEarnings], else the share of [fare]
  /// after Movera's commission) with the pickup pay added, one total:
  /// `driverEarnings + pickupPay`. Never the rider's [fare].
  String shownFare(OfferCardDetails show) {
    final base = show.fare(fare, bonus: driverBonus, earnings: driverEarnings);
    return pickupPay?.totalOf(base) ?? base;
  }

  /// The rider pays cash in the car (not paid in the app).
  bool get cash => isCash(payment);

  /// The wire value for cash, which [isCash] recognises in any language.
  static const String cashPayment = 'Cash';

  static bool isCash(String payment) =>
      payment.trim().toLowerCase() == cashPayment.toLowerCase();

  /// "Hantverkargatan 4, Stockholm" → "Stockholm".
  /// "Klarabergsgatan 16, 111 21 Stockholm, Sverige" → "Stockholm": a
  /// trailing country and the postcode are not the area.
  static String area(String address) {
    final parts = address
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length > 1 && _countryNames.contains(parts.last.toLowerCase())) {
      parts.removeLast();
    }
    if (parts.isEmpty) return address.trim();
    final town = parts.last
        .replaceAll(RegExp(r'^\d[\d ]*\s+'), '')
        .replaceAll(RegExp(r'\s+\d[\d ]*$'), '')
        .trim();
    return town.isEmpty ? parts.last : town;
  }

  /// Movera's countries as Google and OpenStreetMap name them (sv, en, fr, ar).
  static const Set<String> _countryNames = {
    'sverige',
    'sweden',
    'suède',
    'schweden',
    'france',
    'frankrike',
    'frankreich',
    'tunisie',
    'tunisia',
    'tunisien',
    'تونس',
  };

  /// "Hantverkargatan 4, Stockholm" → "Hantverkargatan 4".
  static String street(String address) {
    final first = address.split(',').first.trim();
    return first.isEmpty ? address.trim() : first;
  }

  /// "1 stop", "2 stops"; '' with none.
  String get stopsLabel => stops <= 0 ? '' : tr.stopsCount(stops);

  /// G4 decision 3 (contract v0.18.6 `driverOffers.riderRating`): the
  /// rider's real rating with one decimal ("4.9"), or null when there is
  /// none: then the card shows no rating at all, never a made-up one.
  String? get shownRating => shownRatingOf(rating);

  /// [rating] ("4.87") with one decimal ("4.9"); null when not a 0–5
  /// number.
  static String? shownRatingOf(String rating) {
    final value = double.tryParse(rating.trim());
    if (value == null || !value.isFinite || value < 0 || value > 5) {
      return null;
    }
    return value.toStringAsFixed(1);
  }
}

/// [matched]: this driver's Match won, its trip is opening. [taken]: the
/// server said the trip is gone. [expired]: the time to pick it is over.
enum RadarOfferCardState { available, matching, matched, expired, taken }

/// A Radar trip (owner 24 Dec): the same white sheet as an Exclusive offer
/// ([OfferSheet]) with "Match" on its blue bar. On Home it stands on the
/// phone's bottom edge; [listed] it is a row of the Radar list.
class RadarOfferCard extends StatelessWidget {
  const RadarOfferCard({
    super.key,
    required this.offer,
    this.state = RadarOfferCardState.available,
    this.onMatch,
    this.onDismiss,
    this.listed = false,
    this.breathes = false,
    this.handle = true,
    this.closeKey,
    this.details,
  });

  final RadarOfferView offer;

  /// Which details show (Q14); the admin's choice by default.
  final OfferCardDetails? details;
  final RadarOfferCardState state;

  /// Null while another Match is asked: the bar turns pale.
  final VoidCallback? onMatch;

  /// The ×; null while it takes no touch.
  final VoidCallback? onDismiss;

  /// A row of the Radar list.
  final bool listed;

  /// The front trip on Home: Match breathes.
  final bool breathes;

  /// The small grey handle; not on the trips behind the front one.
  final bool handle;

  /// The ×'s key; 'radar-offer-dismiss-[id]' by default.
  final Key? closeKey;

  /// The sheet's height in the approved picture, until it is measured.
  static double usualHeight(BuildContext context) =>
      193 + OfferActionBar.heightOf(context);

  @override
  Widget build(BuildContext context) {
    final show = details ?? DriverOfferRules.current.card;
    final id = offer.id;
    String key(String part) => 'radar-offer-$part-$id';
    final open = state == RadarOfferCardState.available && onMatch != null;
    return OfferSheet(
      cardKey: ValueKey<String>(key('card')),
      listed: listed,
      handle: handle,
      details: OfferSheetDetails(
        offer: offer,
        show: show,
        dropoff: RadarOfferView.area(offer.dropoff),
        keyOf: key,
        badgeKeyOf: key,
        caption: show.netFare
            ? Text(
                driverText(DriverTexts.offerYourShare),
                key: const ValueKey<String>('radar-offer-net-fare'),
                style: TextStyle(
                  color: MoveraTokens.of(context).offerQuiet,
                  fontSize: 13,
                  height: 1.24,
                ),
              )
            : null,
        booked: offer.reservationTime != null,
        bookedTime: offer.reservationTime,
        onYourWay: offer.onYourWay,
        trips: show.riderRating ? offer.riderTrips : 0,
        bags: show.badges ? offer.bags : 0,
        bottom: listed ? 20 : 38 / 3,
      ),
      bar: OfferActionBar(
        touchKey: ValueKey<String>('radar-match-$id'),
        word: driverText(DriverTexts.offerMatch),
        askingWord: driverText(DriverTexts.offerMatching),
        answer: switch (state) {
          RadarOfferCardState.matching => OfferAnswer.asking,
          RadarOfferCardState.matched => OfferAnswer.won,
          RadarOfferCardState.taken => OfferAnswer.gone,
          _ => OfferAnswer.ready,
        },
        turns: true,
        breathes: breathes,
        waits: !open,
        listed: listed,
        onTap: open ? onMatch : null,
      ),
      close: OfferCloseButton(
        touchKey: closeKey ?? ValueKey<String>('radar-offer-dismiss-$id'),
        label: tr.closeOffer,
        // A row has no handle: 22 px from its top, as drawn.
        down: listed ? 54 / 3 : 24,
        onTap: onDismiss,
      ),
    );
  }
}
