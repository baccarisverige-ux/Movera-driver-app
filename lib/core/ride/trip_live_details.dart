import 'package:movera/core/airport/airport_pickup_label.dart';
import 'package:movera/core/ride/guest_name.dart';

import 'dart:math' as math;

import 'package:movera/core/contracts/zone_settings.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart'
    show validCoordinate;
import 'package:movera/core/ride/waiting_rules.dart';

/// Contract v0.18.7 (`contract.json#pickupWaiting`, driver group 5): what
/// the trip screen reads from a `TripProjection` on top of its status.
///
/// - `rider` (Q1): the rider's first name and, while the zone shows it,
///   their rating; never a surname or phone.
/// - `terms`: the rules this trip is charged by (waiting, no-show, cancel,
///   pickup move), from the booking snapshot: the only waiting numbers the
///   screen shows (owner rule 16, nothing hard-coded).
/// - `eta` (Q4): the server's road-route ETA, refreshed every 30 s.
/// - `waiting.noShowFee` / `noShowDriverShare` (Q6) at arrive, and
///   `chargedSecondsNow` / `chargedSoFar` (Q5) on every read while arrived.
/// - `cancellation.fee` / `feeKind` / `driverShare` after a rider cancel.
/// - `pickup`: where the rider waits now (status item 4, `pickup_moved`).
class TripLiveDetails {
  const TripLiveDetails({
    this.status,
    this.version,
    this.rider,
    this.guestName,
    this.terms,
    this.eta,
    this.waiting,
    this.cancellation,
    this.pickup,
    this.rideCheck,
    this.routeChange,
    this.stopVisits,
    this.fare,
    this.longRideAccepted,
  });

  /// Reads the fields it knows; anything missing or broken is simply
  /// absent (an older server, a partial projection).
  factory TripLiveDetails.fromProjection(Map<String, dynamic> json) {
    final version = json['version'];
    final status = json['status'];
    return TripLiveDetails(
      status: status is String ? status : null,
      version: version is num ? version.toInt() : null,
      rider: TripRiderSummary.tryParse(json['rider']),
      guestName: guestNameOf(json['guestName']),
      terms: TripTerms.tryParse(json['terms']),
      eta: TripEta.tryParse(json['eta']),
      waiting: TripWaitingNow.tryParse(
        json['waiting'],
        scheduledAt:
            json['kind'] == 'scheduled' && json['scheduledAt'] is String
            ? DateTime.tryParse(json['scheduledAt'] as String)?.toUtc()
            : null,
      ),
      cancellation: TripCancellationInfo.tryParse(json['cancellation']),
      pickup: TripPlace.tryParse(json['pickup']),
      rideCheck: TripRideCheck.tryParse(json['rideCheck']),
      routeChange: TripRouteChange.tryParse(json['routeChange']),
      stopVisits: TripStopVisit.tryParseList(
        json['stops'],
        visits: json['stopVisits'],
      ),
      fare: _fareOf(json['fare']),
      longRideAccepted: TripLongRideAccepted.tryParse(json['longRide']),
    );
  }

  final String? status;
  final int? version;
  final TripRiderSummary? rider;

  /// v0.18.205 (`guestBooking`): the guest the driver picks up; null for a
  /// ride for the account holder. [rider] stays the account holder.
  final String? guestName;
  final TripTerms? terms;
  final TripEta? eta;
  final TripWaitingNow? waiting;
  final TripCancellationInfo? cancellation;
  final TripPlace? pickup;

  /// Contract v0.18.9 `TripProjection.rideCheck` (G7 decision 1).
  final TripRideCheck? rideCheck;

  /// Contract v0.18.9 `TripProjection.routeChange` (G7 decision 3).
  final TripRouteChange? routeChange;

  /// Contract v0.7.1 `TripProjection.stops[i].arrivedAt / leftAt`: the
  /// server's record of each middle stop (G7 live fix: an arrival sent from
  /// another device or the API is picked up). Null when not carried.
  final List<TripStopVisit>? stopVisits;

  /// Owner 2026-11-20 "Change meter to app (Rec.)": the rider's price as
  /// the server has it now (`TripProjection.fare`); null when absent.
  final Money? fare;

  /// Contract `TripProjection.longRide` (plan job 21): only once the rider
  /// accepted; null for every other state.
  final TripLongRideAccepted? longRideAccepted;

  static Money? _fareOf(Object? value) {
    if (value is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(value));
    } on FormatException {
      return null;
    }
  }

  /// The server's arrival at middle stop [index] while the driver has not
  /// left it yet; null otherwise.
  DateTime? openStopArrival(int index) => openStopVisit(index)?.arrivedAt;

  /// Contract v0.18.108 (`contract.json#autoArrive.stops`, job C9b): the
  /// server's visit of middle stop [index] while the driver is at it
  /// (arrived, not left); null otherwise.
  TripStopVisit? openStopVisit(int index) {
    final visits = stopVisits;
    if (visits == null || index < 0 || index >= visits.length) return null;
    final visit = visits[index];
    return visit.leftAt == null && visit.arrivedAt != null ? visit : null;
  }

  bool get isEmpty =>
      rider == null &&
      terms == null &&
      eta == null &&
      waiting == null &&
      cancellation == null &&
      pickup == null;

  /// This on top of [older]: every field the new projection carries wins;
  /// a field it leaves out keeps the older value (an ETA stays until the
  /// next tick, the terms never leave).
  TripLiveDetails merge(TripLiveDetails? older) => older == null
      ? this
      : TripLiveDetails(
          status: status ?? older.status,
          version: version ?? older.version,
          rider: rider ?? older.rider,
          guestName: guestName ?? older.guestName,
          terms: terms ?? older.terms,
          // Job 32 (L-MOVED-ETA-JUMP): a moved pickup with no new time
          // keeps no time of the old place.
          eta: eta ?? (_movedFrom(older) ? null : older.eta),
          waiting: waiting ?? older.waiting,
          cancellation: cancellation ?? older.cancellation,
          pickup: pickup ?? older.pickup,
          rideCheck: rideCheck ?? older.rideCheck,
          routeChange: routeChange ?? older.routeChange,
          stopVisits: stopVisits ?? older.stopVisits,
          fare: fare ?? older.fare,
          longRideAccepted: longRideAccepted ?? older.longRideAccepted,
        );

  bool _movedFrom(TripLiveDetails older) {
    final now = pickup?.point, before = older.pickup?.point;
    return now != null && before != null && now != before;
  }

  TripLiveDetails withEta(TripEta? eta) => TripLiveDetails(
    status: status,
    version: version,
    rider: rider,
    guestName: guestName,
    terms: terms,
    eta: eta ?? this.eta,
    waiting: waiting,
    cancellation: cancellation,
    pickup: pickup,
    rideCheck: rideCheck,
    routeChange: routeChange,
    stopVisits: stopVisits,
    fare: fare,
    longRideAccepted: longRideAccepted,
  );
}

/// Contract `longRide` (plan job 21): the rider accepted a longer ride, up
/// to [maxPrice]. It is not the price of the ride: that is the server's at
/// the end.
class TripLongRideAccepted {
  const TripLongRideAccepted({required this.askId, required this.maxPrice});

  static TripLongRideAccepted? tryParse(Object? value) {
    if (value is! Map || value['state'] != 'accepted') return null;
    final askId = value['askId'];
    final max = TripLiveDetails._fareOf(value['maxPrice']);
    if (askId is! String || askId.isEmpty || max == null) return null;
    return TripLongRideAccepted(askId: askId, maxPrice: max);
  }

  final String askId;
  final Money maxPrice;
}

/// One `TripProjection.stops[i]`: when the driver arrived at and left it.
class TripStopVisit {
  const TripStopVisit({
    this.arrivedAt,
    this.leftAt,
    this.arrivedBy,
    this.awaySince,
    this.pausedSeconds = 0,
    this.pauseCount = 0,
  });

  /// Contract `TripProjection.stops[i].arrivedAt / leftAt` (canonical,
  /// `contract.json#stopWaits.projection`). G7 live fix 3: a server that
  /// sent the taps only as `stopVisits [{stopIndex, arrivedAt, leftAt?}]`
  /// (live 2026-11-02) is read from there for a stop without its own.
  static List<TripStopVisit>? tryParseList(Object? json, {Object? visits}) {
    if (json is! List) return null;
    final mirror = <int, Map<Object?, Object?>>{};
    if (visits is List) {
      for (final visit in visits) {
        if (visit is Map && visit['stopIndex'] is num) {
          mirror[(visit['stopIndex'] as num).toInt()] = visit;
        }
      }
    }
    return [
      for (final (i, stop) in json.indexed)
        if (stop is Map && stop['arrivedAt'] != null)
          _fromMap(stop)
        else
          _fromMap(mirror[i] ?? const {}),
    ];
  }

  static TripStopVisit _fromMap(Map<Object?, Object?> json) {
    final away = json['away'];
    final by = json['arrivedBy'];
    return TripStopVisit(
      arrivedAt: _time(json['arrivedAt']),
      leftAt: _time(json['leftAt']),
      arrivedBy: by is String ? by : null,
      awaySince: away is Map ? _time(away['since']) : null,
      pausedSeconds: _count(json['pausedSeconds']),
      pauseCount: _count(json['pauseCount']),
    );
  }

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;

  static int _count(Object? value) =>
      value is num && value >= 0 ? value.toInt() : 0;

  final DateTime? arrivedAt;
  final DateTime? leftAt;

  /// Contract v0.18.108 `stops[i].arrivedBy`: "auto" (the server) or "tap";
  /// null on a stop arrived before v0.18.108.
  final String? arrivedBy;

  /// Contract v0.18.108 `stops[i].away.since`: the stop wait stands still
  /// from here while the driver is more than `terms.leaveMeters` from the
  /// stop; null otherwise.
  final DateTime? awaySince;

  /// Contract v0.18.108 `stops[i].pausedSeconds`: seconds of finished away
  /// spells at this stop.
  final int pausedSeconds;

  /// Contract v0.18.108 `stops[i].pauseCount`: finished away spells.
  final int pauseCount;

  /// True while the server's stop wait stands still (the driver is away).
  bool get paused => awaySince != null;

  /// The stop clock in seconds at [now], as the server counts it
  /// (`contract.json#stopWaits.projection`): (min(now, away.since) −
  /// arrivedAt) − pausedSeconds, at least 0. Server stamps only: no
  /// distance and no money are worked out here.
  int? clockAt(DateTime now) {
    final arrived = arrivedAt;
    if (arrived == null) return null;
    final away = awaySince;
    final end = away != null && away.isBefore(now) ? away : now;
    return math.max(0, end.difference(arrived).inSeconds - pausedSeconds);
  }
}

/// `RiderSummary { firstName, rating? }` (Q1).
class TripRiderSummary {
  const TripRiderSummary({required this.firstName, this.rating});

  static TripRiderSummary? tryParse(Object? json) {
    if (json is! Map) return null;
    final name = json['firstName'];
    if (name is! String || name.trim().isEmpty) return null;
    final rating = json['rating'];
    return TripRiderSummary(
      firstName: name.trim(),
      rating: rating is num && rating.isFinite && rating >= 0 && rating <= 5
          ? rating.toDouble()
          : null,
    );
  }

  final String firstName;

  /// The rider's average; null when the zone hides it or they have none.
  final double? rating;

  /// "4.9": one decimal, as the G4 offer card shows it; null without one.
  String? get shownRating => rating?.toStringAsFixed(1);
}

/// `TripTerms` (contract v0.18.7): the rules the trip is charged by.
class TripTerms {
  const TripTerms({
    required this.waiting,
    required this.currency,
    this.cancelFreeMinutes,
    this.cancelDriverSharePercent = 100,
    this.cancelAfterArrivedIsNoShow = true,
    this.maxPickupMoveMeters = ZoneDefaults.maxPickupMoveMeters,
    this.stopFreeWaitMinutes = 0,
    this.stopWaitPerMin,
    this.autoArriveMeters,
    this.leaveMeters,
  });

  static TripTerms? tryParse(Object? json) {
    if (json is! Map) return null;
    final currency = json['currency'];
    if (currency is! String || currency.isEmpty) return null;
    final perMin = _money(json['waitPerMin'], currency);
    final noShowFee = _money(json['noShowFee'], currency);
    final free = _minutes(json['freeWaitMin']);
    final noShowAfter = _minutes(json['noShowAfterMin']);
    if (perMin == null || noShowFee == null || free == null) return null;
    final cancelRule = json['cancelRule'];
    final freeCancel = cancelRule is Map ? cancelRule['freeMin'] : null;
    final move = json['maxPickupMoveMeters'];
    return TripTerms(
      currency: currency,
      waiting: WaitingTerms(
        freeMinutes: free,
        perMinute: perMin,
        // Never a no-show before the free wait is over (owner Q41).
        noShowAfterMinutes: math.max(free, noShowAfter ?? free),
        noShowFee: noShowFee,
        driverShareWaitPercent: 100,
        driverShareNoShowPercent: _percent(json['noShowDriverSharePct']) ?? 100,
        // Contract v0.18.8: the server's rules from arrive (`[]` before).
        ruleLabels: _ruleIds(json['waitingRules']),
      ),
      cancelFreeMinutes: freeCancel is num && freeCancel >= 0
          ? freeCancel.toDouble()
          : null,
      cancelDriverSharePercent: _percent(json['cancelDriverSharePct']) ?? 100,
      cancelAfterArrivedIsNoShow: json['cancelAfterArrivedIsNoShow'] != false,
      maxPickupMoveMeters: move is num && move >= 0
          ? move.toInt()
          : ZoneDefaults.maxPickupMoveMeters,
      stopFreeWaitMinutes: _minutes(json['stopFreeWaitMin']) ?? 0,
      stopWaitPerMin: _money(json['stopWaitPerMin'], currency),
      autoArriveMeters: _meters(json['autoArriveMeters']),
      leaveMeters: _meters(json['leaveMeters']),
    );
  }

  static int? _meters(Object? value) =>
      value is num && value.isFinite && value > 0 ? value.toInt() : null;

  /// Free wait, price per minute, no-show time and fee and the driver's
  /// share, for the waiting sheet and the island.
  final WaitingTerms waiting;
  final String currency;

  /// `cancelRule.freeMin`: minutes after accept in which the rider always
  /// cancels free; null when the trip has no cancel rule.
  final double? cancelFreeMinutes;
  final int cancelDriverSharePercent;

  /// Q2: a rider cancel after the driver arrived is charged as a no-show.
  final bool cancelAfterArrivedIsNoShow;

  /// Status item 4: how far the rider may move the pickup (default 300 m since
  /// v0.18.160, was 200 m).
  final int maxPickupMoveMeters;

  /// Contract v0.18.8 `terms.stopFreeWaitMin`: free minutes at each middle
  /// stop before its paid wait starts (0 = paid from the first second).
  final int stopFreeWaitMinutes;

  /// Contract v0.18.9 `terms.stopWaitPerMin` (G7 decision 4): the price of
  /// each waiting minute at a middle stop; null from an older server.
  final Money? stopWaitPerMin;

  /// Contract v0.18.93 `terms.autoArriveMeters` / `terms.leaveMeters`
  /// (`contract.json#autoArrive`, job C9): where the server marks the
  /// driver arrived, and beyond which his waiting stops counting. Shown
  /// in the paused note only; the phone never measures them itself.
  final int? autoArriveMeters;
  final int? leaveMeters;
}

/// `TripEta` (Q4): the server's road-route ETA to the pickup or drop-off.
class TripEta {
  const TripEta({
    required this.etaSeconds,
    required this.distanceMeters,
    required this.target,
    this.at,
    this.source = 'estimate',
    this.legVersion,
    this.nextStop,
  });

  static TripEta? tryParse(Object? json) {
    if (json is! Map) return null;
    final seconds = json['etaSeconds'];
    final meters = json['distanceMeters'];
    final target = json['target'];
    if (seconds is! num || meters is! num || target is! String) return null;
    if (!seconds.isFinite || !meters.isFinite || seconds < 0 || meters < 0) {
      return null;
    }
    if (target != 'pickup' && target != 'dropoff') return null;
    final at = json['at'];
    final source = json['source'];
    return TripEta(
      etaSeconds: seconds.toInt(),
      distanceMeters: meters.toInt(),
      target: target,
      at: at is String ? DateTime.tryParse(at)?.toUtc() : null,
      source: source is String ? source : 'estimate',
      legVersion: switch (json['legVersion']) {
        final num v when v.isFinite && v >= 0 => v.toInt(),
        _ => null,
      },
      nextStop: NextStopEta.tryParse(json['nextStop']),
    );
  }

  /// route-eta-2026-12-01 (single source): the version of the server's leg
  /// (TripProjection.leg) this ETA follows; a change re-asks the route.
  final int? legVersion;

  /// route-eta-2026-12-01: the next stop's time along the route.
  final NextStopEta? nextStop;

  /// route-eta-2026-12-01 (review round 2): this ETA as the time to stop
  /// [index] (its [nextStop] when it is that stop), else null.
  TripEta? forNextStop(int index) {
    final stop = nextStop;
    if (stop == null || stop.index != index) return null;
    return TripEta(
      etaSeconds: stop.etaSeconds,
      distanceMeters: stop.distanceMeters,
      target: target,
      at: at,
      source: source,
      legVersion: legVersion,
    );
  }

  /// route-eta-2026-12-01: the server seconds aged by the time since its
  /// tick ([at]): the same number the rider and admin show.
  int secondsAt(DateTime now) {
    final tick = at;
    if (tick == null) return etaSeconds;
    // Aged only within the 2 min the ETA stays fresh; an older tick (or a
    // phone clock far off) shows the server number as sent (it is marked
    // stale by the server then).
    final age = now.toUtc().difference(tick).inSeconds;
    if (age <= 0 || age > 120) return etaSeconds;
    return math.max(0, etaSeconds - age);
  }

  final int etaSeconds;
  final int distanceMeters;

  /// `pickup` until boarding, `dropoff` on board.
  final String target;
  final DateTime? at;

  /// `osrm` (a road route), `estimate` (straight line) or `stale`.
  final String source;

  bool get toPickup => target == 'pickup';

  /// `source: stale` (contract 0.18.7 final): the server kept its last ETA
  /// because the driver sent no position for 2 min.
  bool get isStale => source == 'stale';

  /// Whole minutes rounded up, at least 1 (route-eta-2026-12-01: aged).
  int get minutes => math.max(1, (secondsAt(DateTime.now()) / 60).ceil());

  /// "4 min": what the island's strip reads.
  String get minutesLabel => '$minutes min';

  /// `pickupWaiting.eta.distanceDisplay`: ≥ 1 km → one decimal km;
  /// 100 m steps under 1 km; 10 m steps under 100 m; rounded down, never
  /// under 10 m. Returns the unit and the value (`3.4` km / `800` m).
  static ({String unit, num value}) distanceDisplay(int meters) {
    final m = math.max(0, meters);
    if (m >= 1000) {
      return (unit: 'km', value: (m ~/ 100) / 10);
    }
    if (m >= 100) {
      return (unit: 'm', value: (m ~/ 100) * 100);
    }
    return (unit: 'm', value: math.max(10, (m ~/ 10) * 10));
  }

  /// The distance as the driver reads it ("3,4 km" in Swedish, "800 m").
  String get distanceLabel => formatDistance(distanceMeters);

  static String formatDistance(int meters) {
    final shown = distanceDisplay(meters);
    if (shown.unit == 'km') {
      final text = (shown.value as double).toStringAsFixed(1);
      return tr.distanceKm(text.replaceAll('.', tr.navDecimalMark));
    }
    return tr.distanceM(shown.value.toInt());
  }

  /// `pickupWaiting.eta.texts.arrivesIn` / `toDropoff`.
  String get line => toPickup
      ? tr.etaArrivesIn(minutes, distanceLabel)
      : tr.etaToDropoff(minutes, distanceLabel);
}

/// `Waiting` fields of v0.18.7: the no-show fee and the driver's share of
/// it (Q6, set at arrive), the paid waiting so far (Q5, read time).
class TripWaitingNow {
  const TripWaitingNow({
    this.arrivedAt,
    this.waitFrom,
    this.freeUntil,
    this.noShowAt,
    this.noShowFee,
    this.noShowDriverShare,
    this.chargedSecondsNow,
    this.chargedSoFar,
    this.rules,
    this.alerts = const <String>{},
    this.arrivedBy,
    this.awaySince,
    this.pausedSeconds = 0,
  });

  /// [scheduledAt]: a booked ride's pickup time (`kind` scheduled), for the
  /// `waitFrom` an older server leaves out (contract v0.18.51 §73).
  static TripWaitingNow? tryParse(Object? json, {DateTime? scheduledAt}) {
    if (json is! Map) return null;
    final arrived = json['arrivedAt'];
    final seconds = json['chargedSecondsNow'];
    DateTime? at(String key) => json[key] is String
        ? DateTime.tryParse(json[key] as String)?.toUtc()
        : null;
    final arrivedAt = arrived is String
        ? DateTime.tryParse(arrived)?.toUtc()
        : null;
    // v0.18.51 §73 `waiting.waitFrom`; an older server without it: the
    // arrival for a live ride, the later of arrival and pickup time for a
    // booked ride.
    final waitFrom =
        at('waitFrom') ??
        (arrivedAt != null &&
                scheduledAt != null &&
                scheduledAt.isAfter(arrivedAt)
            ? scheduledAt
            : arrivedAt);
    return TripWaitingNow(
      arrivedAt: arrivedAt,
      waitFrom: waitFrom,
      freeUntil: at('freeUntil'),
      noShowAt: at('noShowAt'),
      noShowFee: _money(json['noShowFee']),
      noShowDriverShare: _money(json['noShowDriverShare']),
      chargedSecondsNow: seconds is num && seconds >= 0
          ? seconds.toInt()
          : null,
      chargedSoFar: _money(json['chargedSoFar']),
      rules: json['rules'] is List ? _ruleIds(json['rules']) : null,
      // Contract v0.18.93 (`contract.json#autoArrive`, job C9): how the
      // driver arrived, the stopped clock while he is away, the stops so far.
      arrivedBy: json['arrivedBy'] == 'auto' || json['arrivedBy'] == 'tap'
          ? json['arrivedBy'] as String
          : null,
      awaySince: json['away'] is Map && (json['away'] as Map)['since'] is String
          ? DateTime.tryParse((json['away'] as Map)['since'] as String)?.toUtc()
          : null,
      pausedSeconds:
          json['pausedSeconds'] is num && (json['pausedSeconds'] as num) >= 0
          ? (json['pausedSeconds'] as num).toInt()
          : 0,
      alerts: {
        if (json['alerts'] case final List list)
          for (final alert in list)
            if (alert is Map &&
                (alert['kind'] == paidWaitingStarted ||
                    alert['kind'] == noShowPossible))
              alert['kind'] as String,
      },
    );
  }

  /// `waiting.alerts[].kind` (contract v0.18.8, decision 6).
  static const paidWaitingStarted = 'paid_waiting_started';
  static const noShowPossible = 'no_show_possible';

  /// The server's rule ids picked at arrive; null from an older server.
  final List<String>? rules;

  /// The island alerts the server has raised for this wait so far.
  final Set<String> alerts;

  final DateTime? arrivedAt;

  /// Contract v0.18.51 §73: when the free waiting starts (live: [arrivedAt];
  /// booked: the later of [arrivedAt] and the pickup time). Before it the
  /// waiting clock counts down to the pickup time.
  final DateTime? waitFrom;

  /// The server's moments: paid waiting starts at [freeUntil]; the driver
  /// may mark a no-show from [noShowAt] (a reservation: its booked time).
  final DateTime? freeUntil;
  final DateTime? noShowAt;

  /// Seconds after arrival, for the waiting clocks; null without both.
  int? secondsAfterArrival(DateTime? moment) {
    final arrived = arrivedAt;
    if (arrived == null || moment == null) return null;
    return math.max(0, moment.difference(arrived).inSeconds);
  }

  /// Contract v0.18.93 `waiting.arrivedBy`: `auto` (the server marked him
  /// arrived from his position) or `tap`; null from an older server.
  final String? arrivedBy;

  /// Contract v0.18.93 `waiting.away.since`: the waiting clock stands still
  /// from here while the driver is away from the pickup; null otherwise.
  final DateTime? awaySince;

  /// Contract v0.18.93 `waiting.pausedSeconds`: how far the server moved
  /// [freeUntil] / [noShowAt] for the stops so far.
  final int pausedSeconds;

  /// True while the server's waiting clock stands still (the driver drove
  /// more than `terms.leaveMeters` away before the rider got in).
  bool get paused => awaySince != null;

  /// The waiting clock in seconds at [now], as the server counts it: from
  /// arrival, without the stopped time, standing still at [awaySince].
  int? waitingClockAt(DateTime now) {
    final arrived = arrivedAt;
    if (arrived == null) return null;
    final away = awaySince;
    final end = away != null && away.isBefore(now) ? away : now;
    return math.max(0, end.difference(arrived).inSeconds - pausedSeconds);
  }

  /// A server moment ([freeUntil], [noShowAt]) on the same clock as
  /// [waitingClockAt]: seconds after arrival less the stopped time.
  int? clockSecondsOf(DateTime? moment) {
    final seconds = secondsAfterArrival(moment);
    return seconds == null ? null : math.max(0, seconds - pausedSeconds);
  }

  final Money? noShowFee;

  /// What the driver gets for a no-show ("Mark as no-show? You get 52 kr").
  final Money? noShowDriverShare;
  final int? chargedSecondsNow;

  /// The rider's waiting cost so far while the driver waits.
  final Money? chargedSoFar;
}

/// `Cancellation` of v0.18.7: the fee, which rule set it and the driver's
/// part (credited at once).
class TripCancellationInfo {
  const TripCancellationInfo({
    this.actor,
    this.fee,
    this.feeKind,
    this.driverShare,
  });

  static TripCancellationInfo? tryParse(Object? json) {
    if (json is! Map) return null;
    final actor = json['actor'];
    final kind = json['feeKind'];
    return TripCancellationInfo(
      actor: actor is String ? actor : null,
      fee: _money(json['fee']),
      feeKind: kind == 'cancel' || kind == 'no_show' ? kind as String : null,
      driverShare: _money(json['driverShare']),
    );
  }

  final String? actor;

  /// Null: no fee, or not decided yet.
  final Money? fee;

  /// `cancel` or `no_show` (absent when [fee] is null).
  final String? feeKind;
  final Money? driverShare;

  bool get isNoShowFee => feeKind == 'no_show';

  /// What the island says the driver earns: the driver's share when the
  /// server sent it; a zero in the fee's currency when the fee is decided
  /// and nothing is owed; null while undecided.
  Money? get driverEarns {
    if (driverShare != null) return driverShare;
    final fee = this.fee;
    if (fee == null) return null;
    return fee.isZero ? fee : null;
  }
}

/// A `Place` with coordinates (`{lat, lng, address?}`).
class TripPlace {
  const TripPlace({required this.point, this.address});

  static TripPlace? tryParse(Object? json) {
    if (json is! Map) return null;
    final lat = json['lat'];
    final lng = json['lng'];
    if (!validCoordinate(lat, latitude: true) ||
        !validCoordinate(lng, latitude: false)) {
      return null;
    }
    final raw = json['address'];
    final address = raw is String && raw.trim().isNotEmpty
        ? withAirportLabel(raw.trim(), json)
        : raw;
    return TripPlace(
      point: GeoPoint((lat as num).toDouble(), (lng as num).toDouble()),
      address: address is String && address.trim().isNotEmpty
          ? address.trim()
          : null,
    );
  }

  final GeoPoint point;
  final String? address;
}

/// `RideCheck` of v0.18.9: the server's "Is everything OK?" asked to the
/// rider and the driver; each side answers for itself.
class TripRideCheck {
  const TripRideCheck({
    required this.checkId,
    required this.trigger,
    this.askedAt,
    this.answerBy,
    this.riderAnswer,
    this.driverAnswer,
    this.alertedAt,
  });

  static const triggers = {'long_stop', 'off_route', 'dropped_far'};

  static TripRideCheck? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['checkId'];
    final trigger = json['trigger'];
    if (id is! String || id.isEmpty || trigger is! String) return null;
    if (!triggers.contains(trigger)) return null;
    final answers = json['answers'];
    String? answer(String who) {
      if (answers is! Map) return null;
      final value = answers[who];
      if (value is String) return value;
      if (value is Map && value['answer'] is String) {
        return value['answer'] as String;
      }
      return null;
    }

    return TripRideCheck(
      checkId: id,
      trigger: trigger,
      askedAt: _time(json['askedAt']),
      answerBy: _time(json['answerBy']),
      riderAnswer: answer('rider'),
      driverAnswer: answer('driver'),
      alertedAt: _time(json['alertedAt']),
    );
  }

  final String checkId;

  /// `long_stop`, `off_route` or `dropped_far`.
  final String trigger;
  final DateTime? askedAt;
  final DateTime? answerBy;
  final String? riderAnswer;
  final String? driverAnswer;
  final DateTime? alertedAt;

  /// True while the driver still has to answer it (before `answerBy`, [now]
  /// on the server's clock, and before the server alerted on "no answer").
  bool openForDriver(DateTime now) =>
      driverAnswer == null &&
      alertedAt == null &&
      (answerBy == null || now.isBefore(answerBy!));
}

/// `RouteChange` of v0.18.9: the rider's new drop-off / stops waiting for
/// the driver's Accept or Refuse; earnings only in the driver's view.
class TripRouteChange {
  const TripRouteChange({
    required this.changeId,
    required this.status,
    this.dropoff,
    this.stops = const <TripPlace>[],
    this.askedAt,
    this.answerBy,
    this.answeredBy,
    this.driverEarnings,
    this.earningsDifference,
    this.total,
    this.driverTotal,
  });

  static const statuses = {
    'pending',
    'accepted',
    'refused',
    'expired',
    'withdrawn',
  };

  static TripRouteChange? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['changeId'];
    final status = json['status'];
    if (id is! String || id.isEmpty || !statuses.contains(status)) {
      return null;
    }
    final stops = json['stops'];
    final by = json['answeredBy'];
    return TripRouteChange(
      changeId: id,
      status: status as String,
      dropoff: TripPlace.tryParse(json['dropoff']),
      stops: [
        if (stops is List)
          for (final stop in stops)
            if (TripPlace.tryParse(stop) case final place?) place,
      ],
      askedAt: _time(json['askedAt']),
      answerBy: _time(json['answerBy']),
      answeredBy: by is String ? by : null,
      driverEarnings: _signedMoney(json['driverEarnings']),
      earningsDifference: _signedMoney(json['earningsDifference']),
      total: _signedMoney(json['total']),
      driverTotal: _signedMoney(json['driverTotal']),
    );
  }

  final String changeId;
  final String status;
  final TripPlace? dropoff;
  final List<TripPlace> stops;
  final DateTime? askedAt;
  final DateTime? answerBy;

  /// `driver`, `rider` or `system` (switched off "driver can refuse").
  final String? answeredBy;
  final Money? driverEarnings;
  final Money? earningsDifference;

  /// What the rider pays for the new route (the waybill's rider fare).
  final Money? total;

  bool get pending => status == 'pending';
  bool get accepted => status == 'accepted';

  /// Contract v0.18.89 `TripRouteChange.driverTotal` (§90): what the
  /// driver gets for the whole trip with the new route (pickup pay, bonus
  /// and tip in it), from the server; null from an older server. The app
  /// shows only this (price audit 2026-11-14 gap 16: never
  /// `driverEarnings` plus the trip's extras worked out on the phone).
  final Money? driverTotal;

  /// Seconds left to answer; 0 once the time is up.
  int secondsLeft(DateTime now) {
    final by = answerBy;
    if (by == null) return 0;
    return math.max(0, by.difference(now).inSeconds);
  }
}

/// "+12,00 kr" / "−8,00 kr": a price difference with its sign.
String signedMoneyLabel(Money money) =>
    money.minorUnits < 0 ? money.formatted : '+${money.formatted}';

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

Money? _signedMoney(Object? json) {
  if (json is! Map) return null;
  try {
    return Money.fromJson(Map<String, dynamic>.from(json));
  } on Object {
    return null;
  }
}

/// The known rule ids of `waiting.rules` / `terms.waitingRules`.
List<String> _ruleIds(Object? json) => [
  if (json is List)
    for (final id in json)
      if (id is String &&
          const {'far_pickup', 'airport', 'scheduled', 'event'}.contains(id))
        id,
];

Money? _money(Object? json, [String? currency]) {
  if (json is! Map) return null;
  try {
    final money = Money.fromJson(Map<String, dynamic>.from(json));
    if (currency != null && money.currency != currency) return null;
    return money.minorUnits >= 0 ? money : null;
  } on Object {
    return null;
  }
}

int? _minutes(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value.round() : null;

int? _percent(Object? value) =>
    value is num && value.isFinite && value >= 0 && value <= 100
    ? value.round()
    : null;

/// route-eta-2026-12-01: `TripEta.nextStop` {index, etaSeconds, distanceMeters}.
class NextStopEta {
  const NextStopEta({
    required this.index,
    required this.etaSeconds,
    required this.distanceMeters,
  });

  static NextStopEta? tryParse(Object? json) {
    if (json is! Map) return null;
    final index = json['index'];
    final seconds = json['etaSeconds'];
    final meters = json['distanceMeters'];
    if (index is! num || seconds is! num || meters is! num) return null;
    return NextStopEta(
      index: index.toInt(),
      etaSeconds: seconds.toInt(),
      distanceMeters: meters.toInt(),
    );
  }

  final int index;
  final int etaSeconds;
  final int distanceMeters;
}
