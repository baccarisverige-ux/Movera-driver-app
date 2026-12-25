import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/dispatch/owes_movera_refusal.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/live/live_driver_services.dart';

enum ClaimOutcome {
  success,
  alreadyClaimed,
  expired,
  unavailable,
  networkError,
}

/// Who sent an offer (contract `Offer.source`).
enum OfferSource {
  /// Normal dispatch.
  system,

  /// An admin: a direct assign (Exclusive) or a radar group (§3.1).
  admin;

  static OfferSource fromWire(Object? value) =>
      value == 'admin' ? OfferSource.admin : OfferSource.system;
}

/// What kind of offer it is (contract `OfferKind`).
enum OfferKind {
  radar,
  exclusive,
  assigned,
  reservation,
  nextTrip;

  /// Null for a value this build does not know.
  static OfferKind? fromWire(Object? value) => switch (value) {
    'radar' => OfferKind.radar,
    'exclusive' => OfferKind.exclusive,
    'assigned' => OfferKind.assigned,
    'reservation' => OfferKind.reservation,
    'next_trip' => OfferKind.nextTrip,
    _ => null,
  };
}

class RideOffer {
  const RideOffer({
    required this.id,
    this.tripId,
    required this.category,
    required this.fare,
    required this.rating,
    required this.pickupMinutes,
    required this.pickupKm,
    required this.tripMinutes,
    required this.tripKm,
    required this.pickup,
    required this.dropoff,
    required this.pickupPosition,
    required this.dropoffPosition,
    required this.isNearby,
    required this.followsDestination,
    this.bags = 0,
    this.payment = 'Card',
    this.paymentMethod,
    this.reservationTime,
    this.bookedTime,
    this.bookedAt,
    this.riderName = '',
    this.riderTrips = 0,
    this.stops = const <ReservationStop>[],
    this.fareBoost,
    this.cashToCollect,
    this.driverBonus,
    this.driverEarnings,
    this.pickupPay,
    this.driverTotal,
    this.priority = false,
    this.source = OfferSource.system,
    this.groupId,
    this.version = 1,
    this.kind,
    this.expiresAt,
    this.tripFare,
    this.fareIsEarnings = false,
  });

  /// A reservation as a Radar trip. The driver's distance to the pickup is
  /// not known here, so the demo uses a fixed one.
  ///
  /// [started]: the server's own trip once it started the booked ride
  /// (`POST /driver/reservations/{tripId}/start`). Its payment method,
  /// cash and driver earnings win: a Scheduled rides row
  /// (`DriverReservation`) has no payment method and carries the earnings
  /// as its fare (live 5+5 run 2, 4-booked-p4 283/305: a cash ride opened
  /// as paid in the app, with no cash step, and its card took Movera's
  /// commission from the earnings again: 94,23 kr for 125,64 kr).
  ///
  /// [driverTotal] (BQ-F1, owner R2): the server's driverTotal for the
  /// booked ride before it started (`ScheduledRideStore.acceptedDriverTotal`:
  /// the row's after a resync, else the claim's `Offer.driverTotal`). The
  /// started trip's own `driverTotal` wins. Either one is the offer's
  /// [RideOffer.driverTotal]: pickup pay and Movera's bonus are in it, so
  /// "Leave now" shows it as it is and never falls back to `earnings`
  /// (without the bonus) when the server sent it.
  factory RideOffer.reservation(
    ReservationRequestPreview reservation, {
    PersistedActiveRide? started,
    Money? driverTotal,
  }) {
    final cash = started?.paidByCash ?? reservation.paidByCash;
    final startedCash = started?.cashToCollect;
    final startedPay = started?.fare;
    final total =
        (startedPay == null ? null : Money.parseLabel(startedPay)) ??
        driverTotal;
    return RideOffer(
      id: reservation.id,
      category: reservation.category,
      fare: _amount(reservation.fare, 'fare', reservation.currency)!,
      rating: reservation.rating,
      pickupMinutes: 16,
      pickupKm: 2.1,
      tripMinutes: reservation.tripMinutes,
      tripKm: reservation.tripKm,
      pickup: reservation.pickupAddress,
      dropoff: reservation.dropoffAddress,
      pickupPosition: reservation.pickup,
      dropoffPosition: reservation.dropoff,
      isNearby: true,
      followsDestination: false,
      payment: cash ? 'Cash' : 'Card',
      reservationTime: reservation.pickupTime,
      bookedAt: reservation.scheduledAt,
      riderName: reservation.riderName,
      riderTrips: reservation.riderTrips,
      stops: reservation.stops,
      fareBoost: _amount(
        reservation.fareBoost,
        'fareBoost',
        reservation.currency,
      ),
      cashToCollect: !cash
          ? null
          : startedCash != null
          ? Money.parseLabel(startedCash)
          : _amount(
              reservation.cashToCollect,
              'cashToCollect',
              reservation.currency,
            ),
      // The server's earnings + pickup pay + bonus (the started trip's
      // driverTotal, as the restore path `LiveActiveTrip.snapshotOf`, else
      // the booked ride's [driverTotal]): no commission taken on the
      // phone. Else the reservation's own earnings (a demo written out; a
      // live "Leave now" shows "—" then, PickupPayQuote.leaveNowTermsOf);
      // never a share worked out here (owner decision 2026-11-10).
      driverEarnings:
          total ??
          (reservation.earnings == null
              ? null
              : Money.parseLabel(
                  reservation.earnings!,
                  currency: reservation.currency,
                )),
      driverBonus: started?.driverBonus,
      // BQ-F1b: the started trip's own pickup pay line (server).
      pickupPay: started?.pickupPay,
      driverTotal: total,
      tripFare: switch (started?.riderFare) {
        final fare? => Money.parseLabel(fare, currency: reservation.currency),
        null => null,
      },
      fareIsEarnings: reservation.fare == reservation.earnings,
    );
  }

  /// Reservation previews carry display labels in the ride's own currency
  /// (a server row's `earnings.formatted`: "224,50 kr", "12,50 €",
  /// "12.350 DT"); the currency comes from the symbol, else the zone. F2
  /// (M23 supervisor): reading them as SEK only threw on a TN or FR booked
  /// ride at "Leave now", so the ride could not open. BQ-F2b: [currency]
  /// is the ride's own (`ReservationRequestPreview.currency`), so a label
  /// with no symbol is read in it, never in the zone's (SEK before a zone
  /// config); null (a demo ride): the symbol, else the zone.
  static Money? _amount(String? label, String field, String? currency) {
    if (label == null) return null;
    return Money.parseLabel(label, currency: currency) ??
        (throw ArgumentError.value(label, field, 'Not an amount'));
  }

  /// The offer (contract `offerId`): what the driver claims.
  final String id;

  /// X9: the trip this offer is for (contract `Offer.tripId`). Realtime,
  /// persistence and receipts key on it, never on [id]. Null until a
  /// backend sends it; the demo then makes one per accepted occurrence.
  final String? tripId;

  /// Display name, e.g. "Movera XL". See [categoryId] for the wire id.
  final String category;

  /// Contract category id (`economy`, `xl`, …) for [category], or null when
  /// the name is not a category.
  String? get categoryId => CategoryCatalog.idForLabel(category);

  /// What the rider pays (contract `Offer.fare`, minor units). Formatted
  /// locally: see [fareLabel]. The driver is never shown it (owner
  /// decision 2026-10-26): the cards, the accepted trip and its history
  /// carry [driverPay]; a cash trip shows it only as the cash to collect
  /// ([riderCash]).
  final Money fare;

  /// Display form of [fare], e.g. `111,02 kr`.
  String get fareLabel => fare.formatted;

  /// A booked ride the server started: that trip's own `fare`.
  final Money? tripFare;

  /// A booked ride's row of the server holds only the driver's earnings:
  /// [fare] is that number, not the rider's.
  final bool fareIsEarnings;

  /// What the rider pays, for the waybill: the trip's own fare, else [fare]
  /// without Movera's [driverBonus], which is inside it and never the
  /// rider's (contract `adminDispatch.driverBonus`). Null when only the
  /// driver's earnings are known: they are never shown as the fare.
  String? get riderFareLabel =>
      tripFare?.formatted ??
      (fareIsEarnings ? null : riderCashOf(fare, driverBonus).formatted);

  /// The driver's own money for this trip, after Movera's commission
  /// (owner decision 2026-10-26, "price must be after commission that
  /// show to driver"): the server's [driverEarnings] (Movera's bonus in
  /// it; demo offers write theirs out). Null without them: the phone
  /// never works out a share (owner decision 2026-11-10), and
  /// [driverPayLabel] and the offer card show "—". Pickup pay is added on top of it
  /// (`PickupPayQuote.totalOf`): the driver's total is
  /// `driverEarnings + pickupPay`.
  Money? get driverPay => driverEarnings;

  /// Display form of [driverPay], e.g. `83,26 kr`.
  /// "—" when the server sent no [driverEarnings] (owner decision
  /// 2026-11-10: never show made-up earnings).
  String get driverPayLabel => driverEarnings?.formatted ?? '—';

  /// On a cash trip, the cash the rider hands over: [cashToCollect] when
  /// dispatch sent one (R8-4; contract v0.18.89 `Offer.cashToCollect`).
  /// Against a live server nothing else: null, and the trip reads the
  /// server's own `cashToCollect` (price audit 2026-11-14 gap 11: never
  /// worked out on the phone). A demo offer: [fare] without Movera's
  /// [driverBonus], which the rider never pays (driver-u61). The rider's
  /// money, not the driver's ([driverPay]): the trip shows it only as the
  /// cash to collect.
  Money? get riderCash =>
      cashToCollect ??
      (LiveDriverServices.active ? null : riderCashOf(fare, driverBonus));

  /// Display form of [riderCash], e.g. `112,40 kr`; null when unknown.
  String? get riderCashLabel => riderCash?.formatted;

  /// [fare] without Movera's [bonus]: [fare] itself when there is no
  /// bonus, it is another currency or larger than the fare.
  static Money riderCashOf(Money fare, Money? bonus) {
    if (bonus == null ||
        bonus.minorUnits <= 0 ||
        bonus.currency != fare.currency ||
        bonus.minorUnits > fare.minorUnits) {
      return fare;
    }
    return fare - bonus;
  }

  final String rating;
  final int pickupMinutes;
  final double pickupKm;
  final int tripMinutes;
  final double tripKm;
  final String pickup;
  final String dropoff;
  final GeoPoint pickupPosition;
  final GeoPoint dropoffPosition;
  final bool isNearby;
  final bool followsDestination;

  /// Bags the rider said they bring; 0 when none.
  final int bags;

  /// How the rider pays, e.g. "Card", "Apple Pay", "Swish".
  final String payment;

  /// v0.18.223 (Fable review): the server's own wire `paymentMethod`
  /// (cash, card, apple_pay); null when it sent none. Only this decides
  /// "paid by card – collect nothing" ([payment] defaults to 'Card').
  final String? paymentMethod;

  /// Set when the trip is a reservation close to pickup that still needs
  /// a driver: its pickup time, e.g. "07:40". Radar shows it as a
  /// "Reservation" trip, never as Exclusive.
  final String? reservationTime;

  /// The rider's first name and trips, for the trip screen; empty / 0
  /// when not known.
  final String riderName;
  final int riderTrips;

  /// Stops between pickup and drop-off, in driving order.
  final List<ReservationStop> stops;

  /// Admin raised the fare by this much; [fare] already includes it.
  final Money? fareBoost;

  /// Display form of [fareBoost], e.g. `+40 kr`.
  String? get fareBoostLabel {
    final boost = fareBoost;
    return boost == null ? null : '+${boost.formattedShort}';
  }

  /// R8-4: on a cash trip, the cash to take from the rider when it is not
  /// the fare (rider promotions). Null: the fare.
  final Money? cashToCollect;

  /// Display form of [cashToCollect], e.g. `250,00 kr`.
  String? get cashToCollectLabel => cashToCollect?.formatted;

  bool get isReservation => reservationTime != null;

  /// Owner 2026-11-03 (contract v0.18.19 `bookLater.liveFixes.badge`): a
  /// booked ride sent as a normal, Exclusive or Radar offer
  /// (`Offer.reservation`): its pickup time, for the "Booked ride" badge.
  /// It changes no flow; [isReservation] still decides that.
  final String? bookedTime;

  /// The whole pickup time of a booked ride (`Offer.scheduledAt`), for when
  /// that is ("In 28 min"); null when it is not known.
  final DateTime? bookedAt;

  /// The time on the "Booked ride" badge, whatever way the ride came.
  String? get badgeTime => reservationTime ?? bookedTime;

  /// Movera-paid extra for this driver (contract `Offer.driverBonus`, owner
  /// Q16). [fare] already includes it: the driver sees one total.
  final Money? driverBonus;

  /// Contract `Offer.driverEarnings`: the driver's net from the server's
  /// quote engine, [driverBonus] included (driver-r5-1). A net-fare card
  /// shows it instead of a share worked out on the phone; null for demo
  /// offers.
  final Money? driverEarnings;

  /// Contract `Offer.pickupPay`: the server's pickup pay for this offer
  /// (driver-r5-1). When set, cards and accepted terms use it instead of
  /// the local pickup pay rates; null for demo offers.
  final Money? pickupPay;

  /// Contract v0.18.89 `Offer.driverTotal` (§90): what the driver gets for
  /// this trip, pickup pay included, from the server. When sent it is the
  /// only number the offer shows (owner Q-M6, s06:1164); null from an
  /// older server.
  final Money? driverTotal;

  /// Contract `Offer.priority`: the card shows the red "Priority" badge.
  final bool priority;

  /// Contract `Offer.source`.
  final OfferSource source;

  /// Contract `Offer.groupId`: the admin's radar group (up to 10 drivers,
  /// first to accept wins). Null for a direct assign.
  final String? groupId;

  /// Q18: the "Priority" badge shows when the offer is marked priority. Admin
  /// marks added money as priority by default and can untick it, so the
  /// money alone never shows the badge (live test 2026-11-02).
  bool get isPriority => priority;

  /// Contract §3.1: an admin direct assign (`source: admin`, no radar
  /// group). It is an Exclusive offer for this driver, never a Radar trip.
  bool get isAdminDirectAssign =>
      source == OfferSource.admin && groupId == null;

  /// Contract §3.1: one of an admin's radar group (`source: admin` with a
  /// `groupId`). A Radar trip: the first driver of the group to accept
  /// wins, and it never counts against the driver (Q45/Q46).
  bool get isRadarGroup => source == OfferSource.admin && groupId != null;

  /// Contract `Offer.kind`; null when dispatch did not send one (the demo).
  final OfferKind? kind;

  /// Contract `Offer.expiresAt`: when the server lets the offer go. Null
  /// when not known; the app's own offer time applies then.
  final DateTime? expiresAt;

  /// An Exclusive offer for this driver alone, answered with Accept or No
  /// through dispatch: an admin direct assign (§3.1), or dispatch's own
  /// `kind: exclusive` / `assigned` offer (§3). Never a Radar trip.
  bool get isExclusive =>
      isAdminDirectAssign ||
      (groupId == null &&
          (kind == OfferKind.exclusive || kind == OfferKind.assigned));

  /// Contract `Offer.version` (≥ 1): sent as `expectedVersion` when the
  /// driver accepts or declines it.
  final int version;
}

/// Why an offer left this driver (contract `OfferEvent` `offer_withdrawn`,
/// `offer.status`).
enum OfferGoneReason {
  /// Another driver accepted first (a radar group, or the admin locked
  /// the trip to someone else: `assignment_locked`).
  claimedElsewhere,

  /// Won by THIS driver (`offer_updated`, status `claimed`): the card goes
  /// without a word, his trip opens.
  his,

  /// Its time ran out on the server.
  expired,

  /// Dispatch or the admin took it back (rider cancelled, reassigned…).
  withdrawn;

  static OfferGoneReason fromWire(Object? status) => switch (status) {
    'claimed_elsewhere' => OfferGoneReason.claimedElsewhere,
    'claimed' => OfferGoneReason.his,
    'expired' => OfferGoneReason.expired,
    _ => OfferGoneReason.withdrawn,
  };
}

/// An offer that left this driver's feed, and why. Repositories send it
/// before the offer list without it, so screens can say why it went.
class OfferWithdrawal {
  const OfferWithdrawal({
    required this.offerId,
    required this.reason,
    this.tripId,
  });

  final String offerId;
  final String? tripId;
  final OfferGoneReason reason;
}

class ClaimResult {
  const ClaimResult._(
    this.outcome, {
    this.offer,
    this.afterCheck = false,
    this.clash = false,
    this.kept = false,
  }) : owesMovera = null;

  /// [kept]: see [ClaimResult.kept].
  const ClaimResult.success(
    RideOffer offer, {
    bool afterCheck = false,
    bool kept = false,
  }) : this._(
         ClaimOutcome.success,
         offer: offer,
         afterCheck: afterCheck,
         kept: kept,
       );

  const ClaimResult.alreadyClaimed({bool afterCheck = false})
    : this._(ClaimOutcome.alreadyClaimed, afterCheck: afterCheck);
  const ClaimResult.expired({bool afterCheck = false})
    : this._(ClaimOutcome.expired, afterCheck: afterCheck);
  const ClaimResult.unavailable({bool afterCheck = false})
    : this._(ClaimOutcome.unavailable, afterCheck: afterCheck);

  /// J11 (v0.18.84): `409 driver_owes_movera`, a cash offer he may not
  /// take while he owes Movera at or over the limit. Gone for him
  /// ([ClaimOutcome.unavailable]), never "taken by another driver".
  const ClaimResult.owesMovera(
    OwesMoveraRefusal this.owesMovera, {
    this.afterCheck = false,
  }) : outcome = ClaimOutcome.unavailable,
       offer = null,
       clash = false,
       kept = false;
  const ClaimResult.networkError() : this._(ClaimOutcome.networkError);

  /// L-CLASH-WORDS: `409 reservation_clash`, a booked ride of his too close
  /// to this one. Gone for him ([ClaimOutcome.unavailable]), never "taken by
  /// another driver".
  const ClaimResult.clash({bool afterCheck = false})
    : this._(ClaimOutcome.unavailable, afterCheck: afterCheck, clash: true);

  final ClaimOutcome outcome;
  final RideOffer? offer;

  /// Contract v0.18.286: won, and the server keeps this booked ride for
  /// later (`keptForLater`). It is in Scheduled rides; no trip opens now.
  final bool kept;

  /// Set when the server refused the Accept because he owes Movera; its
  /// [OwesMoveraRefusal.text] is what the driver reads.
  final OwesMoveraRefusal? owesMovera;

  /// Set when the server refused the Accept with `reservation_clash`.
  final bool clash;

  /// The server's own reason in the driver's words, where the app has
  /// words for it (owes Movera, a booked-ride clash); else null.
  String? get refusalText =>
      owesMovera?.text ?? (clash ? tr.schedServerClash : null);

  /// G4 decision 4 (contract v0.18.6 `driverOffers.acceptCheck`): the
  /// Accept's own answer was lost and this result is what
  /// `GET /driver/offers/{offerId}` said afterwards. Not won that way, the
  /// driver sees "Offer no longer available" (not a miss).
  final bool afterCheck;

  bool get isSuccess => outcome == ClaimOutcome.success;
}

/// D4 (fix plan 2026-11-13): a dispatch with a live offer feed says
/// whether it is open, so Home can say "No connection" when it stays
/// down. The demo has no feed and does not implement it.
abstract interface class OfferFeedHealth {
  /// True while the offer feed is open.
  bool get feedLive;

  /// [feedLive] as it changes.
  Stream<bool> watchFeedLive();
}

/// Dispatch/Radar boundary. UI must not decide an atomic winner.
abstract interface class DispatchRepository {
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  });

  Stream<List<RideOffer>> watchNextTripOffers();

  /// Radar trips and open reservations alike: the server gives each one
  /// to the first driver who claims it (`POST /offers/{id}/accept`). Admin
  /// direct assigns and radar-group offers go through it too.
  Future<ClaimResult> claimOffer(String offerId);

  /// The driver said no to [offerId] (`POST /offers/{id}/decline`): an
  /// admin direct assign (Exclusive) or a radar-group trip. True when
  /// dispatch recorded it; false when the offer was already gone or the
  /// network failed (the server then lets it run out).
  Future<bool> declineOffer(String offerId, {String? reasonCode});

  /// Offers withdrawn from this driver (`offer_withdrawn`, and
  /// `assignment_locked` for a trip another driver took), with the
  /// reason. Each comes before the offer list without it.
  Stream<OfferWithdrawal> watchWithdrawals();

  void refreshOffers();

  /// The driver who took reservation [reservationId] cancelled it: it goes
  /// back out to drivers, to the step the admin rule "After a driver
  /// cancels" says (Radar trips too when it is close to pickup).
  void releaseReservation(String reservationId);

  /// Scheduled rides Movera assigns to this driver (Q29). Each needs the
  /// driver's Accept, claimed through [claimOffer], in time.
  Stream<ReservationRequestPreview> watchAssignments();
}
