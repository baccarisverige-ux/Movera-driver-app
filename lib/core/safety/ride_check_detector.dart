import 'dart:math' as math;

import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/safety/ride_check.dart';

/// Decides when a Ride check opens. Pure logic: the trip screen feeds it
/// GPS fixes, the planned route and the end of the trip.
///
/// Each trigger opens at most once per trip. A possible crash has no sensor
/// source yet: [hardStop] is the hook a motion sensor adapter calls.
class RideCheckDetector {
  RideCheckDetector({this.rules = RideCheckRules.defaults});

  RideCheckRules rules;

  final Set<RideCheckTrigger> _fired = <RideCheckTrigger>{};
  DateTime? _tripStartedAt;
  double? _expectedSeconds;
  String? _legKey;
  List<GeoPoint> _planned = const <GeoPoint>[];

  /// The leg's plan of each maker of roads that said its name.
  final Map<String, List<GeoPoint>> _plans = <String, List<GeoPoint>>{};
  String? _planMaker;
  GeoPoint? _stillAt;
  DateTime? _stillSince;

  /// The newest position and its time. Standing time ends there: it never
  /// grows on the clock alone (a car whose GPS stopped at a red light may
  /// drive on; contract v0.18.233, the server asks when it knows).
  GeoPoint? _lastPoint;
  DateTime? _lastAt;
  bool _unwatched = false;
  DateTime? _offRouteSince;

  /// L-RIDECHECK-WEB-OFFLINE: the last clock tick, to tell a page that
  /// slept (its timers stopped) from a car that stands.
  DateTime? _lastTickAt;
  bool _askedByClock = false;

  /// The trip screen ticks every 20 s; a gap over 45 s means the page slept
  /// (a hidden tab, a locked phone), not that the car stood.
  static const Duration pageSleepGap = Duration(seconds: 45);

  /// The app asked about a stop by its own clock (web page, no connection).
  bool get askedByClock => _askedByClock;

  /// The server asked about [trigger] on this trip: the app never asks it
  /// again (never two questions).
  void serverAsked(RideCheckTrigger trigger) => _fired.add(trigger);

  /// The trip screen stopped feeding fixes and ticks (app paused, a card
  /// open). The car may drive meanwhile, so the next [observe] or [tick]
  /// starts the stop clock again instead of counting the gap as a stop
  /// (driver-u45).
  void unwatched() => _unwatched = true;

  void _rewatch(DateTime at) {
    if (!_unwatched) return;
    _unwatched = false;
    if (_stillSince != null) _stillSince = at;
  }

  bool fired(RideCheckTrigger trigger) => _fired.contains(trigger);

  /// The triggers that opened on this trip, for the saved trip.
  List<String> get firedNames => [for (final trigger in _fired) trigger.name];

  /// A restored trip: the triggers that already opened before (by name;
  /// unknown names are skipped) stay used (driver-u44).
  void restoreFired(Iterable<String> names) {
    for (final trigger in RideCheckTrigger.values) {
      if (names.contains(trigger.name)) _fired.add(trigger);
    }
  }

  /// The rider is in the car. Restored trips pass their saved start.
  void startTrip(DateTime at) {
    _tripStartedAt ??= at;
  }

  /// The first route of a leg is the plan; later reroutes are not. An
  /// accepted route change is a new [key], so the new route is the plan.
  /// [wholeTrip]: this leg ends at the drop-off with no stops before it, so
  /// its time is the trip's expected time.
  ///
  /// [maker]: who made the line. Another maker inside the leg: the plan is
  /// that maker's first line, once; the expected time stays. Null (not
  /// said): as if nothing changed.
  void planLeg(
    String key,
    List<GeoPoint> points,
    double durationSeconds, {
    required bool wholeTrip,
    String? maker,
  }) {
    if (points.length < 2) return;
    if (_legKey == key) {
      if (maker == null || maker == _planMaker) return;
      _planMaker = maker;
      _planned = _plans[maker] ??= List<GeoPoint>.unmodifiable(points);
      _offRouteSince = null;
      return;
    }
    _legKey = key;
    _planned = List<GeoPoint>.unmodifiable(points);
    _planMaker = maker;
    _plans.clear();
    if (maker != null) _plans[maker] = _planned;
    _offRouteSince = null;
    if (wholeTrip && _expectedSeconds == null && durationSeconds > 0) {
      _expectedSeconds = durationSeconds;
    }
  }

  /// A GPS fix mid-trip, measured [at]. The same fix again says nothing new.
  RideCheckEvent? observe(
    GeoPoint point,
    DateTime at, {
    bool atPlannedStop = false,
    String? place,
    String? destination,
  }) {
    final last = _lastAt;
    if (last != null && point == _lastPoint && !at.isAfter(last)) return null;
    _lastPoint = point;
    _lastAt = at;
    _rewatch(at);
    final still = _stillAt;
    if (atPlannedStop ||
        still == null ||
        still.distanceMetersTo(point) > RideCheckRules.stillRadiusMeters) {
      _stillAt = point;
      _stillSince = at;
    }
    if (atPlannedStop) return _longer(at);
    return _longStop(at, place) ??
        _offRoute(point, at, destination) ??
        _longer(at);
  }

  /// No new fix: the stop is checked again up to the newest position (the
  /// zone's numbers can come late). Without [gps] only the trip time is.
  ///
  /// [clockStop] (L-RIDECHECK-WEB-OFFLINE): the driver web page with no
  /// connection. The browser sends no position while the car stands and
  /// the server cannot ask, so standing time runs on the clock from the
  /// last position. A gap between ticks longer than [pageSleepGap] is a
  /// page that slept: the stop clock starts again at waking. Phones never
  /// pass it.
  RideCheckEvent? tick(
    DateTime at, {
    bool gps = true,
    bool atPlannedStop = false,
    String? place,
    bool clockStop = false,
  }) {
    final previousTick = _lastTickAt;
    _lastTickAt = at;
    final slept =
        previousTick != null && at.difference(previousTick) > pageSleepGap;
    _rewatch(at);
    if (atPlannedStop) {
      _stillSince = at;
      return _longer(at);
    }
    if (!gps) return _longer(at);
    if (clockStop) {
      if (slept && _stillSince != null) _stillSince = at;
      final asked = _longStop(at, place, upTo: at);
      if (asked != null) _askedByClock = true;
      return asked ?? _longer(at);
    }
    return _longStop(at, place) ?? _longer(at);
  }

  /// The most room an old position gives at the finish (job 31, M31).
  static const double maxAgeRoomMeters = 5000;

  /// The driver finishes the trip at [driver], a position [age] old: the car
  /// may have driven 1 km more in each minute since (v0.18.233), at most
  /// [maxAgeRoomMeters] in all.
  RideCheckEvent? finish({
    required GeoPoint driver,
    required GeoPoint dropoff,
    required String dropoffAddress,
    required DateTime at,
    Duration age = Duration.zero,
  }) {
    const trigger = RideCheckTrigger.droppedFar;
    final meters = driver.distanceMetersTo(dropoff);
    // Job 31 (M31, L-FAR-FINISH-OLD-POSITION): 1 km per minute of age,
    // never more than 5 km in all.
    final sinceThen = age.isNegative
        ? 0.0
        : math.min(age.inSeconds / 60 * 1000, maxAgeRoomMeters);
    if (meters <= rules.farDropMeters + sinceThen) return null;
    return _fire(trigger, at, droppedFarReason(meters, dropoffAddress));
  }

  /// Hook for a motion sensor: a very hard stop or impact.
  RideCheckEvent? hardStop(DateTime at, {String? place}) =>
      _fire(RideCheckTrigger.possibleCrash, at, crashReason(place));

  /// Demo tools: always opens, whatever the rules and earlier checks.
  RideCheckEvent demo(
    RideCheckTrigger trigger,
    DateTime at, {
    String? place,
    required String destination,
  }) => RideCheckEvent(
    trigger: trigger,
    at: at,
    demo: true,
    reason: switch (trigger) {
      RideCheckTrigger.longStop => longStopReason(rules.longStopMinutes, place),
      RideCheckTrigger.droppedFar => droppedFarReason(
        rules.farDropMeters + 1200,
        destination,
      ),
      RideCheckTrigger.offRoute => offRouteReason(
        rules.offRouteKm * 1000 + 400,
        destination,
      ),
      RideCheckTrigger.possibleCrash => crashReason(place),
    },
  );

  RideCheckEvent? _longStop(DateTime at, String? place, {DateTime? upTo}) {
    final since = _stillSince, seen = upTo ?? _lastAt;
    if (since == null || seen == null || _tripStartedAt == null) return null;
    final stopped = seen.difference(since);
    if (stopped <= Duration(minutes: rules.longStopMinutes)) return null;
    return _fire(
      RideCheckTrigger.longStop,
      at,
      longStopReason(stopped.inMinutes, place),
    );
  }

  RideCheckEvent? _offRoute(GeoPoint point, DateTime at, String? destination) {
    if (_planned.length < 2) return null;
    final meters = distanceToRouteMeters(point, _planned);
    if (meters <= rules.offRouteKm * 1000) {
      _offRouteSince = null;
      return null;
    }
    final since = _offRouteSince ??= at;
    if (at.difference(since) < RideCheckRules.offRouteConfirm) return null;
    return _fire(
      RideCheckTrigger.offRoute,
      at,
      offRouteReason(meters, destination),
    );
  }

  RideCheckEvent? _longer(DateTime at) {
    final started = _tripStartedAt;
    final expected = _expectedSeconds;
    if (!rules.longer || started == null || expected == null) return null;
    final elapsed = at.difference(started).inSeconds;
    final limit = expected * (1 + rules.longerThanPercent / 100);
    if (elapsed <= limit) return null;
    final percent = ((elapsed / expected - 1) * 100).round();
    return _fire(
      RideCheckTrigger.offRoute,
      at,
      RideCheckReason.longer(percent),
    );
  }

  RideCheckEvent? _fire(
    RideCheckTrigger trigger,
    DateTime at,
    RideCheckReason reason,
  ) {
    // "Longer than expected" has its own switch and is told as off route.
    final on =
        rules.enabled(trigger) || reason.kind == RideCheckReasonKind.longer;
    if (!on || !_fired.add(trigger)) return null;
    return RideCheckEvent(trigger: trigger, reason: reason, at: at);
  }

  static RideCheckReason longStopReason(int minutes, String? place) =>
      RideCheckReason.longStop(minutes, place);

  static RideCheckReason droppedFarReason(double meters, String address) =>
      RideCheckReason.droppedFar(meters, address);

  static RideCheckReason offRouteReason(double meters, String? destination) =>
      RideCheckReason.offRoute(meters, destination);

  static RideCheckReason crashReason(String? place) =>
      RideCheckReason.crash(place);

  /// Shortest distance from [point] to the polyline [route], in meters.
  static double distanceToRouteMeters(GeoPoint point, List<GeoPoint> route) {
    if (route.isEmpty) return double.infinity;
    if (route.length == 1) return point.distanceMetersTo(route.first);
    // Local flat projection around the point; fine at city scale.
    const earth = 6371000.0;
    final cosLat = math.cos(point.latitude * math.pi / 180);
    math.Point<double> flat(GeoPoint p) => math.Point(
      (p.longitude - point.longitude) * math.pi / 180 * earth * cosLat,
      (p.latitude - point.latitude) * math.pi / 180 * earth,
    );
    var best = double.infinity;
    var a = flat(route.first);
    for (final next in route.skip(1)) {
      final b = flat(next);
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final length = dx * dx + dy * dy;
      final t = length == 0
          ? 0.0
          : ((-a.x * dx - a.y * dy) / length).clamp(0.0, 1.0);
      final x = a.x + dx * t;
      final y = a.y + dy * t;
      best = math.min(best, math.sqrt(x * x + y * y));
      a = b;
    }
    return best;
  }
}
