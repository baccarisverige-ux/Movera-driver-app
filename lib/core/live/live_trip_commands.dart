import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:movera/core/calls/trip_calls_on.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/live/live_error_message.dart';
import 'package:movera/core/live/online_position.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:movera/core/scheduled/kept_for_later.dart';

/// What the server said to one trip step: done, or a plain [message] for
/// the driver.
class LiveTripOutcome {
  const LiveTripOutcome.ok() : message = null, error = null;
  const LiveTripOutcome.failed(String this.message, {this.error});

  final String? message;
  final Object? error;
  bool get ok => message == null;
}

/// The server's final price before Collect cash (contract v0.18.1 §26):
/// [total] the rider's fare, [cashDue] what the driver takes in cash
/// (the fare less the wallet's part), [earlyEnd] when the driver is farther
/// from the drop-off than the zone's counts-as-arrived limit (contract
/// v0.18.58 §80: [arrivedLimitMeters], larger at an airport; the server
/// decides, the app never uses a fixed distance).
class CompletePreview {
  const CompletePreview({
    this.previewId,
    required this.total,
    required this.cashDue,
    required this.earlyEnd,
    this.driverEarnings,
    this.driverTotal,
    this.earningsBreakdown = const [],
    this.repriced,
    this.arrivedLimitMeters,
    this.distanceToDropoffMeters,
    this.cashDueRide,
    this.cashDueOutstandingFee,
    this.moveraCredit,
    this.taximeter,
  });

  /// The answer's money, or null when it is not a `CompletePreview`.
  static CompletePreview? tryParse(Map<String, dynamic> json) {
    try {
      final total = json['total'];
      final cash = json['cashDue'];
      final early = json['earlyEnd'];
      final earnings = json['driverEarnings'];
      if (total is! Map || cash is! Map || early is! bool) return null;
      final id = json['previewId'];
      final driverTotal = json['driverTotal'];
      final repriced = json['repriced'];
      final limit = json['arrivedLimitMeters'];
      final distance = json['distanceToDropoffMeters'];
      final split = _cashSplit(
        json['cashDueRide'],
        json['cashDueOutstandingFee'],
        Money.fromJson(Map<String, dynamic>.from(cash)).currency,
      );
      final parsed = CompletePreview(
        previewId: id is String && id.isNotEmpty ? id : null,
        total: Money.fromJson(Map<String, dynamic>.from(total)),
        cashDue: Money.fromJson(Map<String, dynamic>.from(cash)),
        earlyEnd: early,
        driverEarnings: earnings is Map
            ? Money.fromJson(Map<String, dynamic>.from(earnings))
            : null,
        driverTotal: driverTotal is Map
            ? Money.fromJson(Map<String, dynamic>.from(driverTotal))
            : null,
        earningsBreakdown: EarningsLine.parseList(json['earningsBreakdown']),
        repriced: repriced is bool ? repriced : null,
        arrivedLimitMeters: limit is num ? limit.round() : null,
        distanceToDropoffMeters: distance is num ? distance.round() : null,
        cashDueRide: split?.$1,
        cashDueOutstandingFee: split?.$2,
        moveraCredit: positiveMoveraCredit(
          json['moveraCredit'],
          Money.fromJson(Map<String, dynamic>.from(cash)).currency,
        ),
        taximeter: TaximeterSplit.tryParse(json['taximeter']),
      );
      return parsed.cashDue.currency == parsed.total.currency ? parsed : null;
    } on FormatException {
      return null;
    }
  }

  /// v0.18.140 (`completePreview.cashDueSplit`): both parts or none, in
  /// [cashDue]'s currency; the app never works one out from the other.
  static (Money, Money)? _cashSplit(Object? ride, Object? fee, String cur) {
    if (ride is! Map || fee is! Map) return null;
    final r = Money.fromJson(Map<String, dynamic>.from(ride));
    final f = Money.fromJson(Map<String, dynamic>.from(fee));
    return r.currency == cur && f.currency == cur ? (r, f) : null;
  }

  /// The frozen price's id (2 minutes, contract v0.18.1 §26), sent back
  /// on complete; null from a server before the freeze.
  final String? previewId;
  final Money total;
  final Money cashDue;
  final bool earlyEnd;

  /// The driver's part of [total]; null from a server that leaves it out.
  final Money? driverEarnings;

  /// v0.18.10 (owner G8 Q3): "Din andel", the same number as the finished
  /// screen (pickup pay, bonus, tip and Movera's changes in it).
  final Money? driverTotal;
  final List<EarningsLine> earningsBreakdown;

  /// v0.18.10 (owner G8 Q2): on an early end, true when the price was
  /// worked out again for the distance driven, false when the booked price
  /// stands; null from an older server.
  final bool? repriced;

  /// v0.18.58 §80: the counts-as-arrived limit the server used (null from
  /// an older server).
  final int? arrivedLimitMeters;

  /// v0.18.58 §80: the driver's latest fix to the drop-off; null with no
  /// fix or from an older server.
  final int? distanceToDropoffMeters;

  /// v0.18.140 M3 (owner 2026-11-19): the server's split of [cashDue]
  /// when it holds the rider's earlier unpaid fee: the ride, and the fee
  /// owed to Movera. Both null with no fee or from an older server.
  final Money? cashDueRide;
  final Money? cashDueOutstandingFee;

  /// Contract v0.18.209 `moveraCredit.cashDue`: the discount Movera pays
  /// the driver on this pay-in-car trip (cashDue + moveraCredit + wallet
  /// part = total); null for none or from an older server.
  final Money? moveraCredit;

  /// Contract v0.18.209 `moveraCredit.taximeter.completePreview`: the full
  /// fare as the taximeter's fixed price and the split, final; null with
  /// the taximeter line off (today's sheet) or from an older server.
  final TaximeterSplit? taximeter;

  /// True when [other] asks the driver for the same cash and credit: a
  /// fresh preview of the same fare version.
  bool sameCollectAs(CompletePreview other) =>
      cashDue == other.cashDue && moveraCredit == other.moveraCredit;

  /// v0.18.58 §80: the meters for "You are {m} m from the destination",
  /// only when the server says the trip ends early.
  int? get farFromDropoffMeters => earlyEnd ? distanceToDropoffMeters : null;

  /// The driver's money for the sheet: [driverTotal], else the older
  /// [driverEarnings].
  Money? get yourShare => driverTotal ?? driverEarnings;
}

/// Contract v0.18.209 `moveraCredit.views`: a Movera credit as the server
/// sent it, only above 0 and in [currency]; else null (absent = none).
Money? positiveMoveraCredit(Object? raw, String currency) {
  if (raw is! Map) return null;
  try {
    final credit = Money.fromJson(Map<String, dynamic>.from(raw));
    return credit.currency == currency && credit.minorUnits > 0 ? credit : null;
  } on FormatException {
    return null;
  }
}

/// A device fix as the contract's `GeoFix` (`{lat, lng, accuracy,
/// heading?, speedMps?, measuredAt}`).
typedef LiveFix = Map<String, Object?>;

/// The driver's trip commands on the server (contract §3, live builds):
/// `POST /trips/{tripId}/head-to-pickup | arrive | board | start | complete
/// | no-show | cancel`, each with the trip's `expectedVersion` and its own
/// `Idempotency-Key` (the same key again after no answer).
///
/// It keeps each trip's newest projection (from the accept answer, every
/// command answer, a `409` and the trip's live events) so the next command
/// sends the version the server has. The trip screen keeps its own stages;
/// this only asks the server first.
class LiveTripCommands {
  LiveTripCommands({
    required ApiClient api,
    LiveFix? Function()? lastFix,
    LiveFix? Function()? newestFix,
    Future<LiveFix?> Function()? freshFix,
    this.onEnded,
    this.onObserved,
    @visibleForTesting DateTime Function()? now,
  }) : _api = api,
       _lastFix = lastFix ?? (() => null),
       _newestFix = newestFix ?? lastFix ?? (() => null),
       _freshFix = freshFix,
       _now = now ?? DateTime.now;

  final DateTime Function() _now;

  final ApiClient _api;

  /// The last place the server took: only the final price asks how old it is.
  final LiveFix? Function() _lastFix;

  /// LOC-4: the newest place the phone gave, which Arrived sends.
  final LiveFix? Function() _newestFix;

  /// A position read just now (contract v0.18.14 `positionMaxAge`): asked
  /// once when arrive is `409 position_stale`.
  final Future<LiveFix?> Function()? _freshFix;

  /// Told when a projection says the trip is over (contract.json
  /// `tripStatus.terminal`): the chat closes at drop-off (v0.13.0 §22).
  final void Function(String tripId)? onEnded;

  /// G17: told after each projection taken in (the trip's zone may now be
  /// another one: [activeZoneId]).
  final void Function()? onObserved;

  /// contract.json `tripStatus.terminal`.
  static const terminal = {
    'completed',
    'cancelled_by_rider',
    'cancelled_by_driver',
    'cancelled_by_admin',
    'cancelled_by_system',
    'no_show',
    'expired',
    'failed',
  };

  static const _base = '/api/v1/trips';

  /// The last final price shown per trip (contract v0.18.1 §26).
  final Map<String, CompletePreview> _previews = {};
  final Map<String, CompletePreview> _changed = {};
  final Set<String> _unsupported = {};
  final Set<String> _offline = {};

  /// Contract v0.18.209 `moveraCredit.fixedAtStart`: true when the last
  /// [previewComplete] of [tripId] never reached the server (no network),
  /// so the sheet may show the amount fixed at trip start; it never
  /// completes with it.
  bool previewOffline(String tripId) => _offline.contains(tripId);

  /// True when the server has no complete-preview (`404` without
  /// `trip_not_found`: a server before contract v0.18.1). The app then
  /// keeps the old finish so a cash trip is never stuck.
  bool previewUnsupported(String tripId) => _unsupported.contains(tripId);

  /// The last [previewComplete] answer for [tripId]: its `cashDue` is the
  /// cash the driver was told to take, sent as `cashCollected`.
  CompletePreview? previewOf(String tripId) => _previews[tripId];

  /// Newest known projection per trip (`tripId`, `status`, `version`).
  final Map<String, Map<String, dynamic>> _trips = {};

  /// Statuses this phone's own commands lead to, per trip: their echo on
  /// the trip's event stream is not news for the screen.
  final Map<String, Set<String>> _own = {};

  /// The version this phone's own last command left [tripId] at (its
  /// answer). Contract v0.18.14 `onTrip.routeChange.driverPush`: a
  /// projection newer than that is never an echo (a route change keeps
  /// the trip's status, so a status-only check dropped it).
  final Map<String, int> _ownVersion = {};

  /// Trips whose last own command answer carried no version: nothing on
  /// the stream is dropped as their echo.
  final Set<String> _versionless = {};

  /// Where the step now waiting for its answer leads, per trip: its echo is
  /// held back until the answer shows it. No answer: the mark is gone and
  /// the trip is read again ([lostAnswers]), so nothing is missed.
  final Map<String, Set<String>> _asked = {};

  /// Trips whose news was held back as the echo of the step in [_asked].
  /// That step refused: the news was not its echo, and the trip is read.
  final Set<String> _heldBack = {};

  /// Trips to read: a step got no answer, so what the server did with it is
  /// not known until the trip is read ([follow]) or a step is answered. The
  /// value is that step; null when only held back news has to be read.
  final Map<String, String?> _unanswered = {};

  /// The step sent last, per trip: what the driver pressed last.
  final Map<String, String> _sentLast = {};

  /// Counts the steps that got no answer; the trip screen then reads the
  /// trip until it is known again ([isUnanswered]).
  final ValueNotifier<int> lostAnswers = ValueNotifier<int>(0);

  bool isUnanswered(String tripId) => _unanswered.containsKey(tripId);

  /// The step of [tripId] that got no answer, or null.
  String? unansweredStep(String tripId) => _unanswered[tripId];

  static const _startHalves = {'board', 'start'};

  /// "Start trip" (`board`, then `start`) got no answer.
  bool startUnanswered(String tripId) =>
      _startHalves.contains(_unanswered[tripId]);

  /// No other step of [tripId] was sent after its Start.
  bool startSentLast(String tripId) => _startHalves.contains(_sentLast[tripId]);

  void _noAnswer(String tripId, String? step) {
    _unanswered[tripId] = step;
    lostAnswers.value++;
  }

  /// One Idempotency-Key per command (path and body) until it is answered.
  final Map<String, String> _keys = {};

  /// The trip's last known status (wire name), or null when not known.
  String? statusOf(String tripId) => _trips[tripId]?['status'] as String?;

  /// A rider is in the car, as the server last said.
  bool get riderOnBoard => _trips.values.any(
    (trip) => const {
      'rider_onboard',
      'in_trip',
      'approaching_dropoff',
    }.contains(trip['status']),
  );

  /// The trip's last known version, or null when not known.
  int? versionOf(String tripId) =>
      (_trips[tripId]?['version'] as num?)?.toInt();

  /// The trip's newest known projection (the whole answer), or null.
  Map<String, dynamic>? projectionOf(String tripId) {
    final known = _trips[tripId];
    return known == null ? null : Map<String, dynamic>.unmodifiable(known);
  }

  /// Fix job 5 (contract v0.18.33): the live trip this driver accepted while
  /// on [tripId], queued behind it (`nextAfterTripId`), or null.
  Map<String, dynamic>? queuedAfter(String tripId) {
    for (final trip in _trips.values) {
      if (trip['nextAfterTripId'] == tripId && trip['status'] == 'accepted') {
        return Map<String, dynamic>.unmodifiable(trip);
      }
    }
    return null;
  }

  /// Owner Q3 (2026-11-05): reads the queued trip again from the server, so
  /// a rider's cancel takes it (and the trip sheet's card) away.
  Future<Map<String, dynamic>?> refreshQueuedAfter(String tripId) async {
    final queued = queuedAfter(tripId);
    final id = queued?['tripId'];
    if (id is! String) return null;
    await _current(id, fresh: true);
    return queuedAfter(tripId);
  }

  /// Folds a projection in: kept when it is not older than the one known.
  /// [tripRead]: the answer of `GET /trips/{tripId}`, which says every field
  /// it has; a command's answer leaves some out ([TripCallsOn]).
  void observe(Map<String, dynamic> projection, {bool tripRead = false}) {
    final id = projection['tripId'];
    final version = projection['version'];
    if (id is! String || version is! num) return;
    final known = versionOf(id);
    if (known != null && version.toInt() < known) return;
    // v0.18.229 (appPaymentMethods.viewers.driver): the INCOMING projection (the
    // merge below keeps old keys, so nothing reads appPaymentMethod from it).
    PaidInApp.note(id, projection);
    TripCallsOn.note(id, projection, tripRead: tripRead);
    if (tripRead) _unanswered.remove(id);
    _trips[id] = {...?_trips[id], ...projection};
    // v0.18.229 (P2 K4 fix 1): the island's words follow the driver's active
    // trip as this store knows it (the same rule as [activeZoneId]), so an
    // accepted offer is the active trip without a home read.
    PaidInApp.active(activeTripId);
    if (terminal.contains(projection['status'])) {
      PaidInApp.ended(id);
      onEnded?.call(id);
    }
    onObserved?.call();
  }

  /// contract.json `tripStatus.driverAssigned`: the statuses of an active
  /// trip in contract v0.18.72 §89 `driverConfigZone.app`.
  static const driverAssigned = {
    'accepted',
    'driver_to_pickup',
    'arrived',
    'rider_onboard',
    'in_trip',
    'approaching_dropoff',
  };

  /// G17, contract v0.18.72 §89 `driverConfigZone.app`: the zone
  /// (`TripProjection.zoneId`) of the active trip, a trip in
  /// `tripStatus.driverAssigned` that is not a held booked ride (kind
  /// `scheduled`, still `accepted`) and not a queued next trip
  /// (`nextAfterTripId`). Null with none.
  String? get activeTripId {
    for (final entry in _trips.entries) {
      final trip = entry.value;
      final status = trip['status'];
      if (!driverAssigned.contains(status)) continue;
      if (trip['kind'] == 'scheduled' && status == 'accepted') continue;
      if (trip['nextAfterTripId'] != null) continue;
      return entry.key;
    }
    return null;
  }

  /// The ride the driver is on his way to or waits at (contract
  /// `liveLocation.window`: accept until pickup), not one of [except]. Not a
  /// booked ride that has not started, nor one queued behind his ride.
  String? tripBeforePickup(Set<String> except) {
    for (final entry in _trips.entries) {
      final trip = entry.value;
      final status = trip['status'];
      final waits =
          status == 'accepted' &&
          (trip['kind'] == 'scheduled' || trip['nextAfterTripId'] != null);
      if (waits || except.contains(entry.key)) continue;
      if (const {'accepted', 'driver_to_pickup', 'arrived'}.contains(status)) {
        return entry.key;
      }
    }
    return null;
  }

  /// The same rule, the zone of that trip.
  String? get activeZoneId {
    for (final trip in _trips.values) {
      final status = trip['status'];
      if (!driverAssigned.contains(status)) continue;
      if (trip['kind'] == 'scheduled' && status == 'accepted') continue;
      if (trip['nextAfterTripId'] != null) continue;
      final zone = trip['zoneId'];
      if (zone is String && zone.trim().isNotEmpty) return zone.trim();
    }
    return null;
  }

  /// True when [status] is where one of this phone's own commands took
  /// [tripId] (its echo on the event stream).
  /// A [version] above the one this phone's last command left the trip
  /// at is news, whatever its status. So is an end with money for the
  /// driver ([finish], the projection's own block): the page knows whether
  /// its own finish already said it.
  bool isOwnEcho(
    String tripId,
    String? status, {
    int? version,
    Object? finish,
  }) {
    if (finish is Map) return false;
    if (status == null) return false;
    final asked = _asked[tripId]?.contains(status) ?? false;
    if (!asked && !(_own[tripId]?.contains(status) ?? false)) return false;
    final mine = _ownVersion[tripId];
    // Own version unknown (the answer carried none): any projection may
    // be newer, so it is never dropped as an echo.
    if (_versionless.contains(tripId)) return false;
    if (version != null && mine != null && version > mine) return false;
    if (asked) _heldBack.add(tripId);
    return true;
  }

  /// Forgets a trip that is over for this phone.
  void forget(String tripId) {
    _trips.remove(tripId);
    _previews.remove(tripId);
    _changed.remove(tripId);
    _unsupported.remove(tripId);
    _own.remove(tripId);
    _unanswered.remove(tripId);
    _sentLast.remove(tripId);
    _heldBack.remove(tripId);
    _asked.remove(tripId);
    _ownVersion.remove(tripId);
    _versionless.remove(tripId);
  }

  /// The trip screen opened: an accepted trip is on its way to the pickup
  /// (`head-to-pickup`), so the rider sees the driver coming. A booked ride
  /// kept for later ([keptForLater]) is not started by a page that opens:
  /// nothing is sent.
  Future<LiveTripOutcome> begin(String tripId) async {
    final current = await _current(tripId);
    if (current == null) return _unknown;
    if (keptForLater(current)) return const LiveTripOutcome.ok();
    return _headToPickup(tripId, current);
  }

  Future<LiveTripOutcome> _headToPickup(
    String tripId,
    Map<String, dynamic> current,
  ) async {
    if (current['status'] != 'accepted') return const LiveTripOutcome.ok();
    return _step(
      tripId,
      'head-to-pickup',
      done: const {'driver_to_pickup', 'arrived', ..._onboard},
      leadsTo: const {'driver_to_pickup'},
    );
  }

  /// Arrived at the pickup (`arrive`, with the latest fix): the server
  /// checks the driver is near it. An accepted trip heads to it first; for
  /// a booked ride kept for later the server's start rule answers that.
  Future<LiveTripOutcome> arrive(String tripId) async {
    final current = await _current(tripId);
    if (current == null) return _unknown;
    final begun = await _headToPickup(tripId, current);
    if (!begun.ok) return begun;
    final fix = _newestFix();
    final first = await _step(
      tripId,
      'arrive',
      body: {if (fix != null) 'location': fix},
      done: const {'arrived', ..._onboard},
      leadsTo: const {'arrived'},
    );
    // Contract v0.18.14 `positionMaxAge`: the position sent (or the
    // server's latest) is too old. One fresh fix, asked now, and arrive
    // again; still none → "Your position is too old – turn on location".
    final refused = first.error;
    if (refused is! ApiError ||
        refused.detail != 'position_stale' ||
        _freshFix == null) {
      return first;
    }
    final fresh = await _freshFix();
    if (fresh == null) return first;
    return _step(
      tripId,
      'arrive',
      body: {'location': fresh},
      done: const {'arrived', ..._onboard},
      leadsTo: const {'arrived'},
    );
  }

  /// v0.18.93 round 2 (`contract.json#autoArrive.back`, supervisor M2):
  /// "I'm back at the pickup" while the server's waiting clock stands still
  /// (`waiting.away`): the same `arrive` command, with the latest fix. The
  /// server counts it only within the trip's `terms.leaveMeters` (else 409
  /// `not_at_pickup`). Already going on (a fix brought him back first) or
  /// a step further = done, nothing is sent.
  Future<LiveTripOutcome> resumeWaiting(String tripId) {
    final fix = _newestFix();
    return _step(
      tripId,
      'arrive',
      body: {if (fix != null) 'location': fix},
      done: const {..._onboard},
      leadsTo: const {'arrived'},
      isDone: (current) =>
          current['status'] != 'arrived' || !_waitingAway(current),
    );
  }

  /// A place's age grows from try to try; the retry is still the same tap.
  static String _repeatText(Object payload) =>
      jsonEncode(payload, toEncodable: SentPlace.plain);

  static bool _waitingAway(Map<String, dynamic> trip) {
    final waiting = trip['waiting'];
    return waiting is Map && waiting['away'] is Map;
  }

  /// "Start trip": the app's one slide is the contract's `board` then
  /// `start` (`rider_onboard` → `in_trip`). [pin]: the rider's 4-digit
  /// code when the trip has `pinRequired` (contract v0.18.8 round 1):
  /// `POST /pin/verify` first, then board / start from the version it
  /// returns; refusals `pin_wrong` / `pin_locked` / `pin_blocked` /
  /// `pin_not_now` / `pin_required` (see `PickupPinOutcome`).
  Future<LiveTripOutcome> start(String tripId, {String? pin}) async {
    var verifiedNow = false;
    if (pin != null && needsPin(tripId)) {
      final verified = await verifyPin(tripId, pin);
      if (!verified.ok) return verified;
      verifiedNow = true;
    }
    var boarded = await _step(
      tripId,
      'board',
      done: _onboard,
      leadsTo: const {'rider_onboard'},
    );
    // Contract v0.18.14 `deepFix1.pin`: board never skips the PIN. A
    // `409 pin_required` while this phone did not know the trip needs one
    // (no `pinRequired` read yet): the code the driver typed is sent now,
    // then board again.
    final refused = boarded.error;
    if (!boarded.ok &&
        pin != null &&
        !verifiedNow &&
        refused is ApiError &&
        refused.detail == 'pin_required') {
      final verified = await verifyPin(tripId, pin);
      if (!verified.ok) return verified;
      boarded = await _step(
        tripId,
        'board',
        done: _onboard,
        leadsTo: const {'rider_onboard'},
      );
    }
    if (!boarded.ok) return boarded;
    return _startTrip(tripId);
  }

  Future<LiveTripOutcome> _startTrip(String tripId) => _step(
    tripId,
    'start',
    done: const {'in_trip', 'approaching_dropoff'},
    leadsTo: const {'in_trip'},
  );

  /// The second half of "Start trip", when only its first half (`board`)
  /// reached the server: it completes a trip only from `in_trip`. Done, and
  /// nothing sent, in every other state.
  Future<LiveTripOutcome> _finishStart(String tripId) async =>
      statusOf(tripId) == 'rider_onboard'
      ? _startTrip(tripId)
      : const LiveTripOutcome.ok();

  /// Finish (`complete`). [preview] is the frozen price the driver was
  /// shown (contract v0.18.1 §26): its `previewId`. [cashCollected] is the
  /// cash the driver confirmed on a cash trip (on a [cash] trip without
  /// it: the preview's `cashDue`); it is
  /// never sent while the trip's newest projection says card / Apple Pay /
  /// Google Pay (contract v0.18.223 `cardPayments.methodLocked`: such a
  /// ride is never paid in the car). Without it the server counts the
  /// fare less what the rider's wallet paid. On `409 price_changed` the
  /// server's fresh price is kept ([takePriceChanged]) and the step fails:
  /// the app shows the sheet again and never resends the old amount.
  Future<LiveTripOutcome> complete(
    String tripId, {
    CompletePreview? preview,
    bool cash = false,
    Money? cashCollected,
  }) async {
    // A card ride asks no preview and comes straight here: the position
    // goes out now, unless the preview of this finish already sent it.
    if (!_positionSentForFinish(tripId)) await _sendPositionNow();
    _finishPositionAt.remove(tripId);
    final started = await _finishStart(tripId);
    if (!started.ok) return started;
    final paidByCard = isCardPaymentMethod(
      wirePaymentMethod(_trips[tripId]?['paymentMethod']),
    );
    cashCollected ??= cash ? preview?.cashDue : null;
    // v0.18.223 (`cardPayments.switchMethod`): what the driver saw when he
    // finished. A `409 version_mismatch` whose new projection pays
    // another way or asks for other cash is never sent again by itself:
    // the screen shows the new collect step ([takePaymentChanged]).
    _paymentChanged.remove(tripId);
    final seen = _paymentTerms(tripId);
    final outcome = await _step(
      tripId,
      'complete',
      body: {
        if (preview?.previewId != null) 'previewId': preview!.previewId,
        if (cashCollected != null && !paidByCard)
          'cashCollected': cashCollected.toJson(),
      },
      done: const {'completed'},
      leadsTo: const {'completed'},
      mayRetry: () {
        if (_paymentTerms(tripId) == seen) return true;
        _paymentChanged.add(tripId);
        return false;
      },
    );
    final error = outcome.error;
    if (error is ApiError && error.detail == 'price_changed') {
      final fresh = error.preview == null
          ? null
          : CompletePreview.tryParse(error.preview!);
      // The fresh frozen price replaces the shown one; it is what the next
      // complete sends.
      if (fresh == null) {
        _previews.remove(tripId);
      } else {
        _previews[tripId] = fresh;
        _changed[tripId] = fresh;
      }
    }
    return outcome;
  }

  /// True once after a [complete] refused with `409 version_mismatch`
  /// because the rider changed how the ride is paid (`paymentMethod`) or
  /// the cash to collect (`cashToCollect`): nothing was sent again.
  bool takePaymentChanged(String tripId) => _paymentChanged.remove(tripId);

  /// [takePaymentChanged] without taking it.
  bool paymentChangedOn(String tripId) => _paymentChanged.contains(tripId);

  final Set<String> _paymentChanged = {};

  /// How [tripId] is paid in its newest projection: the wire method and
  /// the cash to collect.
  String _paymentTerms(String tripId) {
    final known = _trips[tripId];
    final due = known?['cashToCollect'];
    final cash = due is Map ? '${due['amountMinor']} ${due['currency']}' : '';
    return '${wirePaymentMethod(known?['paymentMethod'])}|$cash';
  }

  /// L-EARLY-END-OLD-POSITION-REPAIR (ledger row 947, owner decision 101):
  /// the server prices an early end from the latest position and counts one
  /// older than 120 s as none (the booked fare stands). The complete
  /// command carries no position, so a position read just now goes out with
  /// the existing `POST /driver/location` before the final price is asked.
  /// No read within [positionReadLimit], or a refused send: the price is
  /// asked as before.
  Future<void> _sendPositionNow() async {
    final read = _freshFix;
    if (read == null || !_lastSentIsOld()) return;
    LiveFix? fix;
    try {
      fix = await read().timeout(positionReadLimit);
    } catch (_) {
      return;
    }
    if (fix == null) return;
    try {
      await _api.post(
        '/api/v1/driver/location',
        body: {
          'fixes': [SentPlace(fix)],
        },
        requireSession: true,
      );
    } catch (error) {
      DriverLog.warn(
        'position before the price not sent: ${error.runtimeType}',
        name: 'live',
      );
    }
  }

  /// How long the final price waits for a position read just now.
  static const positionReadLimit = Duration(seconds: 5);

  /// A last sent position younger than this is still good for the price.
  static const positionOldAfter = Duration(seconds: 60);

  /// The proven fault only: the app has sent a position, but it is old.
  /// With a recent one, or none at all, nothing is read and the price is
  /// asked at once, as before (no wait at the finish).
  bool _lastSentIsOld() {
    final last = _lastFix();
    final at = DateTime.tryParse('${last?['measuredAt']}');
    if (last == null || at == null) return false;
    return _now().difference(at) > positionOldAfter;
  }

  /// When the preview of [tripId]'s finish last tried to send a position.
  final Map<String, DateTime> _finishPositionAt = {};

  /// The preview of this finish already tried (within [positionOldAfter]):
  /// complete reads no second position.
  bool _positionSentForFinish(String tripId) {
    final at = _finishPositionAt[tripId];
    return at != null && _now().difference(at) <= positionOldAfter;
  }

  /// The fresh price of a `409 price_changed`, once: the sheet shows it.
  CompletePreview? takePriceChanged(String tripId) => _changed.remove(tripId);

  /// The final price `complete` would set now, frozen for 2 minutes
  /// (contract v0.18.1 §26, `GET /driver/trips/{tripId}/complete-preview`):
  /// shown on Collect cash so the driver takes what the rider is charged
  /// (owner 2026-10-29, live bug A). Null when the server did not answer
  /// with one; see [previewUnsupported].
  Future<CompletePreview?> previewComplete(String tripId) async {
    _unsupported.remove(tripId);
    _offline.remove(tripId);
    await _sendPositionNow();
    _finishPositionAt[tripId] = _now();
    await _finishStart(tripId);
    try {
      final answer = await _api.get(
        '/api/v1/driver/trips/${Uri.encodeComponent(tripId)}/complete-preview',
      );
      final preview = CompletePreview.tryParse(answer);
      if (preview == null) {
        _previews.remove(tripId);
      } else {
        _previews[tripId] = preview;
      }
      return preview;
    } on ApiError catch (error) {
      final projection = error.projection;
      if (projection != null) observe({'tripId': tripId, ...projection});
      _previews.remove(tripId);
      if (error.neverReachedServer) _offline.add(tripId);
      if (error.statusCode == 404 && error.reason != 'trip_not_found') {
        _unsupported.add(tripId);
      }
      DriverLog.warn('complete preview refused: ${error.detail}', name: 'live');
      return null;
    }
  }

  /// "Framme vid stoppet" (contract v0.7.1 §3.8): the paid wait at the
  /// middle stop [stopIndex] (0-based) starts now; there are no free
  /// minutes at a stop. v0.18.108 (`contract.json#autoArrive.stops.tap`,
  /// job C9b): the tap carries the latest fix (`StopCommand.location`);
  /// the server counts it only within 300 m of the stop (else 409
  /// `not_at_stop`). On `409 position_stale` one fresh fix is asked now and
  /// the tap is sent again, as at the pickup.
  Future<LiveTripOutcome> arriveAtStop(String tripId, int stopIndex) async {
    final fix = _newestFix();
    final first = await _stopStep(tripId, stopIndex, 'arrive', fix: fix);
    final refused = first.error;
    if (refused is! ApiError ||
        refused.detail != 'position_stale' ||
        _freshFix == null) {
      return first;
    }
    final fresh = await _freshFix();
    if (fresh == null) return first;
    return _stopStep(tripId, stopIndex, 'arrive', fix: fresh);
  }

  /// v0.18.108 (`contract.json#autoArrive.stops.back`, job C9b): "I'm back
  /// at the stop" while the server's stop wait stands still
  /// (`stops[i].away`): the same `arrive` command, with the latest fix. The
  /// server counts it only within the trip's `terms.leaveMeters` (else 409
  /// `not_at_stop`). Already going on (a fix brought him back first) or the
  /// stop left = done, nothing is sent.
  Future<LiveTripOutcome> resumeStopWaiting(String tripId, int stopIndex) =>
      _stopStep(
        tripId,
        stopIndex,
        'arrive',
        fix: _newestFix(),
        isDone: () {
          final visit = _stopVisit(tripId, stopIndex);
          return visit == null ||
              visit['leftAt'] != null ||
              visit['away'] is! Map;
        },
      );

  /// The trip leaves the middle stop [stopIndex]: its paid wait ends.
  Future<LiveTripOutcome> leaveStop(String tripId, int stopIndex) =>
      _stopStep(tripId, stopIndex, 'leave');

  /// The server's record of stop [stopIndex]: `stops[i]` (canonical) when it
  /// carries the arrival, else the `stopVisits` mirror.
  Map<Object?, Object?>? _stopVisit(String tripId, int stopIndex) {
    final trip = _trips[tripId];
    final stops = trip?['stops'];
    if (stops is List && stopIndex >= 0 && stopIndex < stops.length) {
      final stop = stops[stopIndex];
      if (stop is Map && stop['arrivedAt'] != null) return stop;
    }
    final visits = trip?['stopVisits'];
    if (visits is! List) return null;
    for (final visit in visits) {
      if (visit is Map && visit['stopIndex'] == stopIndex) return visit;
    }
    return null;
  }

  /// True when the projection already has the stop's tap (a retry after a
  /// lost answer).
  bool _stopDone(String tripId, int stopIndex, String verb) {
    final visit = _stopVisit(tripId, stopIndex);
    if (visit == null) return false;
    return verb == 'arrive'
        ? visit['arrivedAt'] != null
        : visit['leftAt'] != null;
  }

  /// [isDone]: replaces the "already tapped" check (the back tap goes to an
  /// arrived stop).
  Future<LiveTripOutcome> _stopStep(
    String tripId,
    int stopIndex,
    String verb, {
    LiveFix? fix,
    bool Function()? isDone,
  }) async {
    final path =
        '/api/v1/driver/trips/${Uri.encodeComponent(tripId)}/stops/$stopIndex/$verb';
    for (var attempt = 0; attempt < 2; attempt++) {
      final current = await _current(tripId);
      if (current == null) return _unknown;
      if (isDone?.call() ?? _stopDone(tripId, stopIndex, verb)) {
        return const LiveTripOutcome.ok();
      }
      final payload = {
        if (fix != null) 'location': SentPlace(fix),
        'expectedVersion': versionOf(tripId),
      };
      final signature = '$path ${_repeatText(payload)}';
      final key = _keys.putIfAbsent(signature, ApiClient.randomKey);
      try {
        observe(await _api.post(path, body: payload, idempotencyKey: key));
        _keys.remove(signature);
        return const LiveTripOutcome.ok();
      } on ApiError catch (error) {
        if (!error.isRetryable) _keys.remove(signature);
        final projection = error.projection;
        if (projection != null) observe({'tripId': tripId, ...projection});
        if (error.isUnanswered) _noAnswer(tripId, 'stop $verb');
        // Already recorded (another screen, or a lost answer; the back tap:
        // the server resumed the stop wait first): nothing to do.
        if (error.reason == 'stop_already_arrived' && verb == 'arrive' ||
            error.reason == 'stop_already_left' && verb == 'leave') {
          return const LiveTripOutcome.ok();
        }
        if (error.code == 'version_mismatch' &&
            projection != null &&
            attempt == 0) {
          continue;
        }
        DriverLog.warn('stop $verb refused: ${error.detail}', name: 'live');
        return LiveTripOutcome.failed(
          liveTripErrorMessage(error),
          error: error,
        );
      }
    }
    return _unknown;
  }

  /// `POST /trips/{tripId}/pin/verify { pin }` → `{ verifiedPinToken,
  /// expiresAt, version }`: a right PIN is its own change (version + 1),
  /// kept so board / start send it as `expectedVersion`.
  Future<LiveTripOutcome> verifyPin(String tripId, String pin) async {
    final path = '$_base/${Uri.encodeComponent(tripId)}/pin/verify';
    try {
      final answer = await _api.post(
        path,
        body: {'pin': pin},
        idempotencyKey: ApiClient.randomKey(),
      );
      final known = _trips[tripId];
      final version = answer['version'];
      if (known != null) {
        _trips[tripId] = {
          ...known,
          'pinVerified': true,
          if (version is num && version.toInt() > (versionOf(tripId) ?? 0))
            'version': version.toInt(),
        };
      }
      return const LiveTripOutcome.ok();
    } on ApiError catch (error) {
      final projection = error.projection;
      if (projection != null) observe({'tripId': tripId, ...projection});
      DriverLog.warn('pin refused: ${error.detail}', name: 'live');
      return LiveTripOutcome.failed(liveTripErrorMessage(error), error: error);
    }
  }

  /// Contract v0.18.8: true when the trip needs the rider's PIN before
  /// Start and the server has not seen the right one yet.
  bool needsPin(String tripId) {
    final known = _trips[tripId];
    return known != null &&
        known['pinRequired'] == true &&
        known['pinVerified'] != true;
  }

  /// Contract v0.18.9 (G7 decision 3): the driver's answer to the rider's
  /// route change, `POST /trips/{tripId}/route-change/accept|refuse
  /// { expectedVersion, changeId }`. An accept changes the drop-off, the
  /// stops and the earnings at once (the answer's projection).
  Future<LiveTripOutcome> answerRouteChange(
    String tripId, {
    required String changeId,
    required bool accept,
  }) async {
    final verb = accept ? 'accept' : 'refuse';
    final path = '$_base/${Uri.encodeComponent(tripId)}/route-change/$verb';
    for (var attempt = 0; attempt < 2; attempt++) {
      final current = await _current(tripId, fresh: attempt > 0);
      if (current == null) return _unknown;
      final payload = {
        'expectedVersion': versionOf(tripId),
        'changeId': changeId,
      };
      final signature = '$path ${jsonEncode(payload)}';
      final key = _keys.putIfAbsent(signature, ApiClient.randomKey);
      try {
        observe(await _api.post(path, body: payload, idempotencyKey: key));
        _keys.remove(signature);
        return const LiveTripOutcome.ok();
      } on ApiError catch (error) {
        if (!error.isRetryable) _keys.remove(signature);
        final projection = error.projection;
        if (projection != null) observe({'tripId': tripId, ...projection});
        if (error.isUnanswered) _noAnswer(tripId, 'route-change $verb');
        if (error.code == 'version_mismatch' && attempt == 0) continue;
        DriverLog.warn(
          'route change $verb refused: ${error.detail}',
          name: 'live',
        );
        return LiveTripOutcome.failed(
          liveTripErrorMessage(error),
          error: error,
        );
      }
    }
    return _unknown;
  }

  /// The rider did not come (`no-show`, after the zone's wait).
  Future<LiveTripOutcome> noShow(String tripId, {String? reasonCode}) => _step(
    tripId,
    'no-show',
    body: {if (reasonCode != null) 'reasonCode': reasonCode},
    done: const {'no_show'},
    leadsTo: const {'no_show'},
  );

  /// The driver's cancel (`cancel`, a reason of the driver's groups):
  /// before the rider is on board the trip goes back to dispatch, after
  /// it the trip ends as cancelled by the driver.
  Future<LiveTripOutcome> cancel(String tripId, {required String reasonCode}) =>
      _step(
        tripId,
        'cancel',
        body: {'reasonCode': reasonCode},
        done: const {'cancelled_by_driver'},
        leadsTo: const {'searching', 'requested', 'cancelled_by_driver'},
      );

  static const Set<String> _onboard = {
    'rider_onboard',
    'in_trip',
    'approaching_dropoff',
  };

  LiveTripOutcome get _unknown =>
      LiveTripOutcome.failed(liveTripErrorMessage(null));

  /// The projection known, else `GET /trips/{tripId}`.
  /// Reads the trip once when nothing is known yet (a screen restored
  /// after a restart), so a replay of its history is told from news.
  Future<void> ensureKnown(String tripId) async {
    if (versionOf(tripId) == null) await _current(tripId);
  }

  /// `GET /trips/{tripId}` now (contract v0.18.7 `pickupWaiting.follow`):
  /// the trip screen asks only while its event stream is down, every
  /// `pollSeconds` (10), never faster. The answer is folded in like any
  /// projection and returned; null when the server did not answer.
  Future<Map<String, dynamic>?> refresh(String tripId) async =>
      (await follow(tripId)).trip;

  /// [refresh], and S6 I-3: [gone] when the server answered 403 or 404
  /// (the trip is not this driver's any more), as the event stream reads
  /// those answers.
  Future<({Map<String, dynamic>? trip, bool gone})> follow(
    String tripId,
  ) async {
    try {
      final answer = await _api.get('$_base/${Uri.encodeComponent(tripId)}');
      observe(answer, tripRead: true);
      return (trip: answer, gone: false);
    } on ApiError catch (error) {
      DriverLog.warn('trip $tripId not refreshed: ${error.code}', name: 'live');
      final status = error.statusCode;
      final gone =
          (status == 403 && !error.isAccountSuspended) || status == 404;
      if (gone) _unanswered.remove(tripId);
      return (trip: null, gone: gone);
    }
  }

  Future<Map<String, dynamic>?> _current(
    String tripId, {
    bool fresh = false,
  }) async {
    final known = _trips[tripId];
    if (known != null && !fresh) return known;
    try {
      observe(
        await _api.get('$_base/${Uri.encodeComponent(tripId)}'),
        tripRead: true,
      );
    } on ApiError catch (error) {
      DriverLog.warn('trip $tripId not read: ${error.code}', name: 'live');
      return known;
    }
    return _trips[tripId];
  }

  Future<LiveTripOutcome> _step(
    String tripId,
    String command, {
    Map<String, Object?> body = const {},
    required Set<String> done,
    required Set<String> leadsTo,
    bool Function(Map<String, dynamic> current)? isDone,
    bool Function()? mayRetry,
  }) async {
    final path = '$_base/${Uri.encodeComponent(tripId)}/$command';
    _heldBack.remove(tripId);
    for (var attempt = 0; attempt < 2; attempt++) {
      final current = await _current(tripId);
      if (current == null) return _unknown;
      // Already there (a retry after a lost answer, or another screen).
      if (done.contains(current['status']) ||
          (isDone?.call(current) ?? false)) {
        return const LiveTripOutcome.ok();
      }
      final payload = withSentPlace({
        ...body,
        'expectedVersion': versionOf(tripId),
      });
      final signature = '$path ${_repeatText(payload)}';
      final key = _keys.putIfAbsent(signature, ApiClient.randomKey);
      _asked[tripId] = leadsTo;
      _sentLast[tripId] = command;
      try {
        final answer = await _api.post(
          path,
          body: payload,
          idempotencyKey: key,
        );
        _keys.remove(signature);
        observe(answer);
        // Only an answer says the step was done: its echo on the stream is
        // this phone's own from here. Without one everything is news.
        _own.putIfAbsent(tripId, () => <String>{}).addAll(leadsTo);
        _unanswered.remove(tripId);
        final answered = answer['version'];
        // An answer without a version leaves this phone's own version
        // unknown: then nothing is filtered as its echo (a newer
        // same-status projection must not be dropped).
        if (answered is num) {
          _ownVersion[tripId] = answered.toInt();
          _versionless.remove(tripId);
        } else {
          _ownVersion.remove(tripId);
          _versionless.add(tripId);
        }
        return const LiveTripOutcome.ok();
      } on ApiError catch (error) {
        if (!error.isRetryable) _keys.remove(signature);
        final projection = error.projection;
        if (projection != null) observe({'tripId': tripId, ...projection});
        if (error.isUnanswered) _noAnswer(tripId, command);
        // A 409 whose projection is already where this step leads (the
        // server arrived the trip by GPS, then this phone's arrive landed
        // with the current version: `invalid_transition`): the step is
        // done, whatever the refusal is called.
        if (error.statusCode == 409 &&
            projection != null &&
            done.contains(projection['status'])) {
          return const LiveTripOutcome.ok();
        }
        if (error.code == 'version_mismatch' &&
            projection != null &&
            attempt == 0 &&
            (mayRetry?.call() ?? true)) {
          continue;
        }
        DriverLog.warn('trip $command refused: ${error.detail}', name: 'live');
        if (!error.isUnanswered && _heldBack.remove(tripId)) {
          _noAnswer(tripId, _unanswered[tripId]);
        }
        return LiveTripOutcome.failed(
          liveTripErrorMessage(error),
          error: error,
        );
      } finally {
        _asked.remove(tripId);
      }
    }
    return _unknown;
  }
}
