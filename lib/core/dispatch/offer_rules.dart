import 'package:flutter/foundation.dart';
import 'package:movera/core/dispatch/radar_app_limits.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/waybill/waybill.dart';

export 'package:movera/core/dispatch/radar_app_limits.dart';

/// Offer rules the driver app follows, the same ones admin sets per zone in
/// Dispatch (Round 3, Q14–Q18). Today the app uses
/// [DriverOfferRules.current], whose defaults mirror the admin defaults; a
/// backend feeds it later.
class DriverOfferRules {
  const DriverOfferRules({
    this.card = const OfferCardDetails(),
    this.exclusiveReasons = defaultExclusiveReasons,
    this.autoOffline = true,
    this.autoOfflineAfter = defaultAutoOfflineAfter,
    this.hiddenComesBackAfter = const Duration(minutes: 2),
    this.exclusiveWhileDriving = true,
    this.exclusiveWhileDrivingCount = 1,
    this.commissionRate = WaybillPayment.serviceFeeRate,
    this.exclusiveAcceptTime = const Duration(seconds: 15),
    this.radarTime = const Duration(seconds: 15),
    this.radarApp = const RadarAppLimits(),
  });

  /// The rules in use. Mirrors the admin defaults until a backend sets it.
  static DriverOfferRules current = const DriverOfferRules();

  /// Q46 (contract v0.5.6, owner decision 35: 10, was 3): Exclusive offers
  /// the driver let run out in a row before he goes offline (contract
  /// v0.18.120, owner 2026-11-16: a declined one never counts). The fallback: the zone's `DriverAppConfig` sets its own
  /// number (`offers.autoOffline.missedExclusive`) through
  /// [withAutoOffline] when it is applied.
  static const int defaultAutoOfflineAfter = 10;

  /// Q14: what the offer cards show.
  final OfferCardDetails card;

  /// Q15: why an offer is Exclusive, short texts admin edits and switches.
  final List<ExclusiveReasonRule> exclusiveReasons;

  /// Q16: after this many Exclusive (one-driver) offers in a row not
  /// accepted, the driver goes offline. Radar trips never count.
  final bool autoOffline;
  final int autoOfflineAfter;

  /// Q17: a trip hidden with × in the Live list can come back after this
  /// long, if it is still open there. It never counts against the driver.
  final Duration hiddenComesBackAfter;

  /// Q18: while driving a rider only Exclusive offers come, at most this
  /// many at a time. No Radar trips during a trip.
  final bool exclusiveWhileDriving;
  final int exclusiveWhileDrivingCount;

  /// Movera's share of a fare: the driver's share is the rest, and on a
  /// cash trip this is what the driver owes Movera.
  final double commissionRate;

  /// Dispatch › Exclusive "time to accept": how long an Exclusive offer
  /// waits for Accept, on Home and while driving a rider.
  final Duration exclusiveAcceptTime;

  /// Dispatch › Radar "time on the radar": how long a Radar trip on Home
  /// can be taken before its Match fades.
  final Duration radarTime;

  /// Dispatch › Modes Radar limits (`offers.radarApp`, contract §3.3).
  final RadarAppLimits radarApp;

  /// These rules with the zone's auto-offline setting
  /// (`offers.autoOffline`, Q46); everything else unchanged.
  DriverOfferRules withAutoOffline({required bool on, required int after}) =>
      DriverOfferRules(
        card: card,
        exclusiveReasons: exclusiveReasons,
        autoOffline: on,
        autoOfflineAfter: after < 1 ? defaultAutoOfflineAfter : after,
        hiddenComesBackAfter: hiddenComesBackAfter,
        exclusiveWhileDriving: exclusiveWhileDriving,
        exclusiveWhileDrivingCount: exclusiveWhileDrivingCount,
        commissionRate: commissionRate,
        exclusiveAcceptTime: exclusiveAcceptTime,
        radarTime: radarTime,
        radarApp: radarApp,
      );

  /// These rules with the published `DriverAppConfig.offers` (owner
  /// 2026-10-27, settings flow): the timers, Exclusive while driving, the
  /// offer card (its rider rating switch too, G4 decision 3) and the
  /// hidden-trip time. A missing
  /// or bad value keeps what is in use.
  DriverOfferRules withOffers(Map<String, dynamic> offers) {
    int? seconds(Object? raw) =>
        raw is int && raw >= 1 && raw <= 600 ? raw : null;
    final whileDriving = offers['exclusiveWhileDriving'];
    final card = offers['offerCard'];
    final auto = offers['autoOffline'];
    final hidden = auto is Map ? auto['hiddenComesBackMin'] : null;
    bool? flag(Map<dynamic, dynamic>? map, String key) =>
        map != null && map[key] is bool ? map[key] as bool : null;
    final count = whileDriving is Map ? whileDriving['count'] : null;
    return DriverOfferRules(
      card: card is Map
          ? this.card.copyWith(
              netFare: flag(card, 'netFare'),
              pickupAddress: flag(card, 'pickupAddress'),
              dropoffAreaOnly: flag(card, 'dropoffAreaOnly'),
              stops: flag(card, 'stops'),
              riderRating: flag(card, 'riderRating'),
              tripMinutesKm: flag(card, 'tripMinutesKm'),
              pickupDistance: flag(card, 'pickupDistance'),
              badges: flag(card, 'badges'),
            )
          : this.card,
      // G4-E7 (contract v0.18.6): `offers.exclusiveReasons` is deprecated
      // and ignored; the offer card shows no "why you" line.
      exclusiveReasons: exclusiveReasons,
      autoOffline: autoOffline,
      autoOfflineAfter: autoOfflineAfter,
      hiddenComesBackAfter: hidden is num && hidden >= 0
          ? Duration(seconds: (hidden * 60).round())
          : hiddenComesBackAfter,
      exclusiveWhileDriving:
          flag(whileDriving is Map ? whileDriving : null, 'on') ??
          exclusiveWhileDriving,
      exclusiveWhileDrivingCount: count is int && count >= 1 && count <= 5
          ? count
          : exclusiveWhileDrivingCount,
      commissionRate: commissionRate,
      exclusiveAcceptTime: switch (seconds(offers['exclusiveSeconds'])) {
        final value? => Duration(seconds: value),
        null => exclusiveAcceptTime,
      },
      radarTime: switch (seconds(offers['radarSeconds'])) {
        final value? => Duration(seconds: value),
        null => radarTime,
      },
      radarApp: switch (offers['radarApp']) {
        final Map<dynamic, dynamic> app => RadarAppLimits.fromJson(
          app,
          base: radarApp,
        ),
        _ => radarApp,
      },
    );
  }

  /// The text of Exclusive reason [id], or '' when admin switched it off
  /// or it is unknown.
  String reasonText(String id) {
    for (final reason in exclusiveReasons) {
      if (reason.id == id) {
        return reason.on ? reason.shownText : '';
      }
    }
    return '';
  }
}

/// Q14: each detail on the Radar card, the Exclusive card and the
/// reservation popup, on or off per zone.
class OfferCardDetails {
  const OfferCardDetails({
    this.netFare = false,
    this.pickupAddress = true,
    this.dropoffAreaOnly = false,
    this.stops = true,
    this.riderRating = true,
    this.tripMinutesKm = true,
    this.pickupDistance = true,
    this.badges = true,
  });

  /// The "Your share" caption over the amount. The amount itself is the
  /// driver's share whatever this says (owner decision 2026-10-26: the
  /// driver never sees the rider's fare), so this only adds the caption.
  final bool netFare;

  /// Where the pickup is. Off: only "Pickup nearby".
  final bool pickupAddress;

  /// Only the area of the drop-off, not the street.
  final bool dropoffAreaOnly;

  /// The number of stops.
  final bool stops;

  /// The rider's rating and trips.
  final bool riderRating;

  /// The trip's minutes and km.
  final bool tripMinutesKm;

  /// How far the pickup is.
  final bool pickupDistance;

  /// Cash, Reservation, bags, fare boost and other extras.
  final bool badges;

  OfferCardDetails copyWith({
    bool? netFare,
    bool? pickupAddress,
    bool? dropoffAreaOnly,
    bool? stops,
    bool? riderRating,
    bool? tripMinutesKm,
    bool? pickupDistance,
    bool? badges,
  }) => OfferCardDetails(
    netFare: netFare ?? this.netFare,
    pickupAddress: pickupAddress ?? this.pickupAddress,
    dropoffAreaOnly: dropoffAreaOnly ?? this.dropoffAreaOnly,
    stops: stops ?? this.stops,
    riderRating: riderRating ?? this.riderRating,
    tripMinutesKm: tripMinutesKm ?? this.tripMinutesKm,
    pickupDistance: pickupDistance ?? this.pickupDistance,
    badges: badges ?? this.badges,
  );

  /// The amount an offer shows: the driver's own money, never the rider's
  /// fare [full] (owner decision 2026-10-26, "price must be after
  /// commission that show to driver"). The server's [earnings]
  /// (`Offer.driverEarnings`, Movera's bonus in it, driver-r5-1) when it
  /// sent them; else "—" (owner decision 2026-11-10: the phone never
  /// computes earnings). [commissionRate] and [bonus] are ignored. Pickup pay comes on top
  /// (`PickupPayQuote.totalOf`).
  String fare(
    String full, {
    double? commissionRate,
    String? bonus,
    String? earnings,
  }) {
    // Owner decision 2026-11-10: never show made-up earnings. Only the
    // server's own number is shown; without it the card shows "—".
    return earnings ?? '—';
  }
}

/// One Exclusive reason: a short text admin can edit and switch off.
class ExclusiveReasonRule {
  const ExclusiveReasonRule({
    required this.id,
    required this.text,
    this.on = true,
  });

  final String id;
  final String text;
  final bool on;

  /// [text] for the driver: an admin default still as shipped is shown in
  /// the app's language (Round 4); admin's own wording as written.
  String get shownText {
    for (final reason in defaultExclusiveReasons) {
      if (reason.id == id) {
        return reason.text == text ? _defaultText(id) ?? text : text;
      }
    }
    return text;
  }

  static String? _defaultText(String id) => switch (id) {
    'best-match' => tr.exclusiveReasonBestMatch,
    'favourite' => tr.exclusiveReasonFavourite,
    'finishing-nearby' => tr.exclusiveReasonFinishingNearby,
    'airport-queue' => tr.exclusiveReasonAirportQueue,
    'pickup-soon' => tr.exclusiveReasonPickupSoon,
    'nearby' => tr.exclusiveReasonNearby,
    _ => null,
  };
}

/// The admin defaults (Q15).
const List<ExclusiveReasonRule> defaultExclusiveReasons = [
  ExclusiveReasonRule(id: 'best-match', text: 'Best match'),
  ExclusiveReasonRule(id: 'favourite', text: "Rider's favourite"),
  ExclusiveReasonRule(id: 'finishing-nearby', text: 'Finishing nearby'),
  ExclusiveReasonRule(id: 'airport-queue', text: 'Airport queue'),
  ExclusiveReasonRule(id: 'pickup-soon', text: 'Pickup soon'),
  ExclusiveReasonRule(id: 'nearby', text: 'Only for you · nearby'),
];

/// The driver's own choices for offers, kept for this app session.
class DriverOfferPreferences {
  const DriverOfferPreferences._();

  /// Q23, since contract 0.18.185 (job 0.18.180): cash rides are always
  /// on. Kept (Rule 21, RULE D: hidden, not switched off in the system),
  /// always true; no offer filter reads it any more.
  static final ValueNotifier<bool> acceptsCash = ValueNotifier<bool>(true);

  static void reset() {
    acceptsCash.value = true;
    ExclusiveAnswers.instance.reset();
  }
}

/// Q16: Exclusive and other one-driver offers this driver let run out
/// (ignored), in a row. Contract v0.18.120 (owner 2026-11-16 "It count
/// when driver ignore", "only exclusive ... not radar"): a declined offer
/// never counts and does not set the row back; Radar trips never count.
class ExclusiveAnswers {
  ExclusiveAnswers._();

  static final ExclusiveAnswers instance = ExclusiveAnswers._();

  int _missedInRow = 0;

  int get missedInRow => _missedInRow;

  /// Contract §6.7 / `autoOffline.counts` (G4 E3; v0.18.120): the phone
  /// counts an offer that ran out only as the server does: an
  /// Exclusive or admin hand-sent (assigned) offer of a live trip; never a
  /// reservation or a scheduled ride Movera assigned. A [live] build
  /// counts nothing itself: the server counts, and its `driverOffline`
  /// takes the driver offline, so the two never disagree.
  static bool counts({
    required bool live,
    required bool reservation,
    required bool scheduledAssignment,
  }) => !live && !reservation && !scheduledAssignment;

  /// The driver accepted one: the row starts again.
  void accepted() => _missedInRow = 0;

  /// One ran out without an answer (never the driver's No). True when the row reaches
  /// the admin's limit: the driver goes offline.
  bool missed([DriverOfferRules? rules]) {
    final limit = rules ?? DriverOfferRules.current;
    _missedInRow++;
    if (!limit.autoOffline || _missedInRow < limit.autoOfflineAfter) {
      return false;
    }
    _missedInRow = 0;
    return true;
  }

  void reset() => _missedInRow = 0;
}
