import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/route_progress.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/scheduled/smart_gap.dart';

enum RouteLoadState { idle, loading, ready, failed }

/// Why the route on screen is missing or changing. The words come from
/// [text], in the driver's language; the logic only compares the value.
enum NavigationRouteStatus {
  updating,
  recalculating,
  unavailableRetry,
  unavailableCheckLocation;

  String get text => switch (this) {
    updating => tr.navRouteUpdating,
    recalculating => tr.navRouteRecalculating,
    unavailableRetry => tr.navRouteUnavailableRetry,
    unavailableCheckLocation => tr.navRouteUnavailableLocation,
  };

  /// G5 live test: the server's road-route ETA (`TripProjection.eta`) is
  /// the trip's ETA. When it is there, the phone's own failed route fetch
  /// must not cover it: "Route unavailable" only without a server ETA.
  /// G5 live re-test: "Location updating…" (no fresh phone fix yet) is
  /// hidden too while the server has a fresh ETA for the trip.
  static String? shown(String? status, {required bool hasServerEta}) {
    if (!hasServerEta) return status;
    return status == unavailableRetry.text ||
            status == unavailableCheckLocation.text ||
            status == updating.text ||
            status == tr.locationUpdatingEllipsis
        ? null
        : status;
  }

  /// The island's header (the banner) with the server's fresh ETA: its
  /// route faults are dropped ([shown]) and a banner without route
  /// progress (no phone route, "Route updating…") says "4 min · 1,2 km".
  /// [etaText] null (no fresh server ETA) leaves the banner as it is.
  static NavigationBanner? bannerWithServerEta(
    NavigationBanner? banner,
    String? etaText,
  ) {
    if (banner == null || etaText == null) return banner;
    final status = shown(banner.status, hasServerEta: true);
    final noProgress = banner.distanceMeters == null;
    return NavigationBanner(
      primary: banner.primary,
      distanceLabel: noProgress ? etaText : banner.distanceLabel,
      instruction: banner.instruction,
      distanceMeters: banner.distanceMeters,
      exitRef: banner.exitRef,
      roadName: banner.roadName,
      symbol: banner.symbol,
      status: status,
      exitNumber: banner.exitNumber,
      exitAngleDegrees: banner.exitAngleDegrees,
      shields: banner.shields,
      towards: banner.towards,
      lanes: banner.lanes,
      laneModifier: banner.laneModifier,
      toll: banner.toll,
      goalPicture: banner.goalPicture,
    );
  }
}

class NavigationSnapshot {
  const NavigationSnapshot({
    required this.vehicle,
    required this.headingDegrees,
    required this.followCamera,
    required this.waitingAtPickup,
    this.route,
    this.banner,
    this.status,
    this.offRoute = false,
  });

  final GeoPoint vehicle;
  final double headingDegrees;
  final bool followCamera;
  final bool waitingAtPickup;
  final RoadRoute? route;
  final NavigationBanner? banner;
  final String? status;
  final bool offRoute;

  static const stockholm = GeoPoint(59.3262, 18.0595);
}

/// Owns live route progress, next-maneuver banner and displayed vehicle pose.
///
/// High-frequency GPS must not rebuild the whole trip screen. The ride
/// lifecycle stays in [ActiveRideController]; this controller never pops
/// navigation or completes a trip.
class NavigationController extends ChangeNotifier {
  NavigationController({
    required this.routeRepository,
    this.offRouteThresholdMeters = 50,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       _progress = RouteProgressCalculator(
         offRouteThresholdMeters: offRouteThresholdMeters,
       );

  final RouteRepository routeRepository;
  final double offRouteThresholdMeters;
  final RouteProgressCalculator _progress;

  /// Clock for when routes are asked for.
  final DateTime Function() _now;

  NavigationSnapshot _snapshot = const NavigationSnapshot(
    vehicle: NavigationSnapshot.stockholm,
    headingDegrees: 0,
    followCamera: true,
    waitingAtPickup: false,
  );
  RoadRoute? _route;
  GeoPoint? _destination;
  ActiveRideStage _stage = ActiveRideStage.headingToPickup;
  int _routeRequestToken = 0;
  DateTime? _lastRouteAt;
  int _instructionHint = 0;
  double? _progressAlong;
  // driver-u26/u28: the last on-route progress. Off route the projection
  // starts again from scratch (_progressAlong is null), but the share
  // already driven, and with it the ETA and leg progress, stays known.
  double? _drivenAlong;
  DateTime? _lastMeasuredAt;
  double? _routeLength;
  bool _userPausedFollow = false;
  NavigationRouteStatus? _status;
  // driver-u74: a flag, not the words, so the warning is in the driver's
  // language whenever it is read.
  bool _locationLost = false;
  // driver-u23: lost because only approximate location is allowed; no
  // update will come, so the warning says so.
  bool _preciseLocationOff = false;
  String? get _displayStatus => _locationLost
      ? (_preciseLocationOff
            ? tr.preciseLocationOffShort
            : tr.locationUpdatingEllipsis)
      : _status?.text;

  /// GPS went quiet and the last known position is kept.
  bool get locationLost => _locationLost;

  /// A2-2 repair 2: no fresh position for longer than this (the age at
  /// which a fix is old, DriverLocation.isUsableAt) hides the turn.
  static const Duration staleTurnAfter = Duration(seconds: 30);
  Timer? _staleTurn;
  bool _positionStale = false;

  /// A poor position never keeps a turn on the bar as if it were true.
  bool get _turnHidden => _locationLost || _positionStale;

  /// Turns from our own route server (RouteMaker.own); an older server's
  /// road (no maker) is as before.
  bool get _routeHasTurns =>
      _route?.routedBy == RouteMaker.own &&
      (_route?.instructions.isNotEmpty ?? false);

  /// Started again by every fresh position, only on a road with our own
  /// turns.
  void _armStaleTurn() {
    _staleTurn?.cancel();
    _staleTurn = null;
    if (!_routeHasTurns) return;
    _staleTurn = Timer(staleTurnAfter, () {
      _staleTurn = null;
      if (_disposed || !_routeHasTurns) return;
      _positionStale = true;
      _rebuildBanner();
    });
  }

  Timer? _rerouteDebounce;
  bool _disposed = false;
  bool _routeInFlight = false;
  String? _targetLabel;
  ActiveRideStage? _lastRouteStage;
  RouteLoadState _routeState = RouteLoadState.idle;
  RouteLoadState get routeState => _routeState;
  int _reroutes = 0;

  /// Accepted GPS fixes that moved the car. A route asked for at this count
  /// already answered for where the car is now.
  int _fixSeq = 0;
  int _routeFixSeq = -1;

  /// Where the last reroute was asked from, and how many reroutes in a row
  /// started within [_stuckMeters] of it (parked off the road).
  GeoPoint? _rerouteOrigin;
  int _stuckReroutes = 0;
  static const double _stuckMeters = 20;
  static const Duration _rerouteDelay = Duration(seconds: 2);
  static const Duration _maxRerouteDelay = Duration(seconds: 60);

  /// v0.18.171: a moving car still off route once the pill is quiet gets
  /// one prompt re-route, then waits 10 s, 20, 40, up to [_maxRerouteDelay]
  /// between re-routes (counted in [_quietReroutes]). Back
  /// on the line resets it. The server's 60 s rule is the second guard.
  static const Duration _movingRerouteDelay = Duration(seconds: 10);
  int _quietReroutes = 0;

  /// TestFlight FR 2026-11-27: re-route answers that still leave the car
  /// off route kept "Recalculating route…" up for good. After this many in
  /// a row the pill goes; re-routing goes on quietly with the backoff.
  static const int maxLoudOffRouteAnswers = 2;
  int _offRouteAnswers = 0;
  bool _quietReroute = false;

  /// The longest "Recalculating route…" stays on screen at once.
  static const Duration maxRecalculatingShown = Duration(seconds: 15);
  DateTime? _recalculatingSince;

  /// A route request that does not answer within this ends as a failure,
  /// so a hung request cannot hold the route lane (and the pill) for good.
  static const Duration routeRequestTimeout = Duration(seconds: 10);

  /// Last accepted measured fix, and a far one held back until a second fix
  /// agrees with it.
  DriverLocation? _lastMeasured;
  DriverLocation? _heldJump;

  /// Faster than this between two fixes is a GPS jump, not driving.
  static const double maxPlausibleSpeedMetersPerSecond = 70;

  /// BrowserStack Tunis 2026-11-10: a far fix held back as a GPS jump
  /// that no later fix contradicts within this time is the car's real
  /// position (a location set once, GPS back far away): the caller gives
  /// it again ([heldJump]) so the map does not stay frozen.
  static const heldJumpConfirmAfter = Duration(seconds: 3);

  /// The far fix held back as a possible GPS jump, if any.
  DriverLocation? get heldJump => _heldJump;

  /// Routes replaced because the driver left the route. The island says
  /// "Route updated" only when this grows, never after a silent refresh.
  int get reroutes => _reroutes;

  /// Driving along the route never asks for a new one; only this slow,
  /// silent refresh keeps the time to arrival fresh. The route and its
  /// instructions stay on screen while it loads.
  static const silentRefreshInterval = Duration(seconds: 90);

  /// A2-2 repair 4: a line from our own route server (RouteMaker.own) is
  /// asked again this often (Google's terms for a route that is not
  /// Google's on its map); Google's line stays at [silentRefreshInterval].
  static const ownRefreshInterval = Duration(seconds: 15);

  static Duration _refreshFor(RoadRoute route) =>
      route.routedBy == RouteMaker.own
      ? ownRefreshInterval
      : silentRefreshInterval;

  /// Review round 3: a leg version that came while a request was on its way;
  /// the route is asked again as soon as that request ends.
  bool _legRefetchPending = false;

  /// Fable round 4: "Route updating…" never waits forever. After this long
  /// with no road line the route is asked again; if that answer still has
  /// no road line the banner turns into "Route unavailable — retry".
  static const Duration updatingEscalateAfter = Duration(seconds: 20);
  Timer? _updatingEscalation;
  bool _updatingEscalated = false;

  void _armUpdatingEscalation() {
    _updatingEscalation ??= Timer(updatingEscalateAfter, () {
      _updatingEscalation = null;
      if (_disposed || _route != null || _destination == null) return;
      _updatingEscalated = true;
      unawaited(retryRoute());
    });
  }

  void _clearUpdatingEscalation() {
    _updatingEscalation?.cancel();
    _updatingEscalation = null;
    _updatingEscalated = false;
  }

  Future<void> retryRoute() async {
    final destination = _destination;
    if (destination == null || _disposed) return;
    if (_routeInFlight) {
      _legRefetchPending = true;
      return;
    }
    await ensureRoute(
      origin: _snapshot.vehicle,
      destination: destination,
      force: true,
      targetLabel: _targetLabel,
    );
  }

  int? _legVersion;

  /// route-eta-2026-12-01 (single source): the server's leg version from
  /// the ETA on its location events. A new version (a re-route the server
  /// stored, for this driver or after his off-route ask) re-asks the route
  /// at once instead of waiting for the 90 s silent refresh. True when it
  /// asked.
  bool onLegVersion(int? version) {
    if (version == null || version <= 0 || version == _legVersion) {
      return false;
    }
    final first = _legVersion == null;
    _legVersion = version;
    if (first || _destination == null || _disposed) return false;
    unawaited(retryRoute());
    return true;
  }

  NavigationSnapshot get snapshot => _snapshot;
  RoadRoute? get route => _route;

  /// Share of the current route already driven, 0..1; null without one.
  double? get routeFraction {
    final route = _route;
    final length = _routeLength;
    if (route == null || length == null || length <= 0) {
      return null;
    }
    return ((_progressAlong ?? _drivenAlong ?? 0) / length).clamp(0.0, 1.0);
  }

  bool get followCamera => !_userPausedFollow;
  String? get status => _displayStatus;

  void setStage(ActiveRideStage stage) {
    if (_stage != stage) {
      _routeRequestToken++;
      _routeInFlight = false;
      _rerouteDebounce?.cancel();
      _rerouteDebounce = null;
      _route = null;
      _routeLength = null;
      _destination = null;
      _targetLabel = null;
      _lastRouteAt = null;
      _lastRouteStage = null;
      _status = null;
      _routeState = RouteLoadState.idle;
      _instructionHint = 0;
      _progressAlong = null;
      _drivenAlong = null;
      _rerouteOrigin = null;
      _stuckReroutes = 0;
      _offRouteAnswers = 0;
      _quietReroutes = 0;
      _quietReroute = false;
      _recalculatingSince = null;
      _staleTurn?.cancel();
      _staleTurn = null;
      _positionStale = false;
    }
    _stage = stage;
    if (stage == ActiveRideStage.waitingForRider) {
      _status = null;
      _rebuildBanner();
      return;
    }
    _rebuildBanner();
  }

  void pauseFollow() {
    if (_userPausedFollow) {
      return;
    }
    _userPausedFollow = true;
    _rebuildBanner();
  }

  void resumeFollow() {
    _userPausedFollow = false;
    _rebuildBanner();
  }

  /// Returns false only for a fix held back as a GPS jump: the caller
  /// should not draw it either. Every other fix returns true.
  bool setVehicle(DriverLocation location) {
    if (_disposed) return true;
    final point = location.point;
    if (!point.latitude.isFinite ||
        !point.longitude.isFinite ||
        point.latitude.abs() > 90 ||
        point.longitude.abs() > 180) {
      return true;
    }
    // Real GPS measurements carry freshness/accuracy evidence. Reject
    // unusable ones before altering the route, progress or recovery banner.
    // Keep metadata-free demo/test positions working as before.
    if ((location.measuredAt != null || location.accuracyMeters != null) &&
        !location.isUsableAt(DateTime.now())) {
      return true;
    }
    final at = location.measuredAt;
    if (at != null &&
        _lastMeasuredAt != null &&
        at.isBefore(_lastMeasuredAt!)) {
      return true;
    }
    // One far outlier must not move progress or start a reroute.
    if (_isGpsJump(location)) return false;
    if (at != null) {
      _lastMeasuredAt = at;
      _lastMeasured = location;
    }
    // A valid fix may arrive at exactly the same coordinates as the last
    // point, especially after a brief stream interruption. Clear only the
    // transient GPS warning; a failed road route still needs explicit retry.
    final restoredGps = _locationLost && location.isUsableAt(DateTime.now());
    if (restoredGps) {
      _locationLost = false;
    }
    final wasStale = _positionStale;
    _positionStale = false;
    _armStaleTurn();
    final moved = _snapshot.vehicle.distanceMetersTo(location.point);
    if (!restoredGps &&
        !wasStale &&
        moved < 0.4 &&
        (location.headingDegrees - _snapshot.headingDegrees).abs() < 1) {
      return true;
    }

    final heading = location.courseOr(_snapshot.headingDegrees);
    _fixSeq++;

    _snapshot = NavigationSnapshot(
      vehicle: location.point,
      headingDegrees: heading,
      followCamera: !_userPausedFollow,
      waitingAtPickup: _stage == ActiveRideStage.waitingForRider,
      route: _route,
      banner: _snapshot.banner,
      status: _displayStatus,
      offRoute: _snapshot.offRoute,
    );
    _rebuildBanner();
    return true;
  }

  /// True for a fix that implies more than [maxPlausibleSpeedMetersPerSecond]
  /// from the last accepted one. A second fix that agrees with it is let
  /// through: the car really is there (a long tunnel, a bad first fix).
  bool _isGpsJump(DriverLocation location) {
    final last = _lastMeasured;
    if (last == null || location.measuredAt == null) return false;
    if (_impliedSpeed(last, location) <= maxPlausibleSpeedMetersPerSecond) {
      _heldJump = null;
      return false;
    }
    final held = _heldJump;
    if (held != null &&
        _impliedSpeed(held, location) <= maxPlausibleSpeedMetersPerSecond) {
      _heldJump = null;
      return false;
    }
    _heldJump = location;
    return true;
  }

  /// Metres per second between two fixes, after both accuracies. Fixes less
  /// than a second apart count as a second apart.
  static double _impliedSpeed(DriverLocation from, DriverLocation to) {
    final seconds = math.max(
      1.0,
      to.measuredAt!.difference(from.measuredAt!).inMilliseconds.abs() / 1000,
    );
    final slack = (from.accuracyMeters ?? 0) + (to.accuracyMeters ?? 0);
    final meters = from.point.distanceMetersTo(to.point) - slack;
    return math.max(0.0, meters) / seconds;
  }

  void keepLastKnown({bool preciseLocationOff = false}) {
    _locationLost = true;
    _preciseLocationOff = preciseLocationOff;
    _rebuildBanner();
  }

  Future<void> ensureRoute({
    required GeoPoint origin,
    required GeoPoint destination,
    bool force = false,
    String? targetLabel,
  }) async {
    if (_disposed) {
      return;
    }
    _targetLabel = targetLabel;
    if (_stage == ActiveRideStage.waitingForRider) {
      return;
    }

    if (!origin.isValid || !destination.isValid) {
      _routeRequestToken++;
      _routeInFlight = false;
      _rerouteDebounce?.cancel();
      _rerouteDebounce = null;
      _destination = null;
      _route = null;
      _routeLength = null;
      _progressAlong = null;
      _drivenAlong = null;
      _routeState = RouteLoadState.failed;
      _status = NavigationRouteStatus.unavailableCheckLocation;
      _rebuildBanner();
      return;
    }

    final previousDestination = _destination;
    final sameDestination =
        previousDestination != null &&
        previousDestination.latitude == destination.latitude &&
        previousDestination.longitude == destination.longitude &&
        _lastRouteStage == _stage;
    _destination = destination;
    final now = _now();
    final lastAt = _lastRouteAt;
    // The route being followed to this same point. It stays on screen,
    // instructions included, while a new one loads.
    final kept = sameDestination ? _route : null;
    if (!force && sameDestination) {
      if (kept != null) {
        // On the route: keep it. Leaving it is the reroute's job.
        if (_routeInFlight ||
            _snapshot.offRoute ||
            lastAt == null ||
            now.difference(lastAt) < _refreshFor(kept)) {
          return;
        }
      } else if (lastAt != null &&
          now.difference(lastAt) < const Duration(seconds: 8)) {
        // No route yet: the request on its way (or one that just failed)
        // gets a few seconds before another one replaces it.
        return;
      }
    }
    final silent = kept != null && !force;
    final rerouting = kept != null && _snapshot.offRoute;

    _rerouteDebounce?.cancel();
    _rerouteDebounce = null;
    _lastRouteStage = _stage;
    _lastRouteAt = now;
    final token = ++_routeRequestToken;
    _routeInFlight = true;
    _routeFixSeq = _fixSeq;
    if (kept == null) {
      // Nothing to follow yet: only then does the island say so.
      _routeState = RouteLoadState.loading;
      _route = null;
      _instructionHint = 0;
      _progressAlong = null;
      _drivenAlong = null;
      _status = NavigationRouteStatus.updating;
      _rebuildBanner();
    }

    try {
      final route = await routeRepository
          .drivingRoute(origin: origin, destination: destination)
          .timeout(routeRequestTimeout);
      if (_disposed || token != _routeRequestToken) {
        return;
      }
      // route-eta-2026-12-01 (review round 2): no geometry from the server
      // (no road line right now) keeps the last road line, with no
      // "Route unavailable" banner and never a straight line.
      // A2-2 repair 3: another maker of the line (RouteMaker) means the
      // old steps go at once, with or without a new line.
      final otherMaker =
          kept != null && RouteMaker.changed(kept.routedBy, route.routedBy);
      if (route.points.isEmpty) {
        if (kept != null && otherMaker && kept.instructions.isNotEmpty) {
          // The line on screen stays (it still leads there); its steps go.
          _route = RoadRoute(
            points: kept.points,
            distanceMeters: kept.distanceMeters,
            durationSeconds: kept.durationSeconds,
            source: kept.source,
            approximate: kept.approximate,
            routedBy: kept.routedBy,
          );
          _instructionHint = 0;
          _rebuildBanner();
        }
        if (kept == null) {
          // Review round 3: a neutral waiting state (no "Route unavailable"):
          // the server has no road line yet; a new leg version brings it.
          _route = null;
          if (_updatingEscalated) {
            // Asked again after 20 s and still no road line: offer a retry.
            _updatingEscalated = false;
            _routeState = RouteLoadState.failed;
            _status = NavigationRouteStatus.unavailableRetry;
          } else {
            _routeState = RouteLoadState.loading;
            _status = NavigationRouteStatus.updating;
            _armUpdatingEscalation();
          }
          _rebuildBanner();
        }
        return;
      }
      if (route.points.length < 2 ||
          route.points.any((point) => !point.isValid) ||
          route.instructions.any(
            (instruction) =>
                !instruction.maneuverLocation.isValid ||
                !instruction.distanceMeters.isFinite ||
                instruction.distanceMeters < 0,
          ) ||
          !route.distanceMeters.isFinite ||
          !route.durationSeconds.isFinite ||
          route.distanceMeters < 0 ||
          route.durationSeconds < 0) {
        throw const FormatException('Invalid route');
      }
      // A2-2 repair 3: the same maker answering without steps while the
      // car is on the road keeps the road and its turns on screen.
      if (kept != null &&
          !otherMaker &&
          !rerouting &&
          route.routedBy != null &&
          route.routedBy == kept.routedBy &&
          route.instructions.isEmpty &&
          kept.instructions.isNotEmpty) {
        _routeState = RouteLoadState.ready;
        _clearUpdatingEscalation();
        return;
      }
      _routeState = RouteLoadState.ready;
      _clearUpdatingEscalation();
      // Fable round 4: a real road time is remembered for the scheduled
      // rides' gap checks (SmartGap), never an estimate.
      if (lateEtaTrustsRoute(route)) {
        SmartGap.recordRoadTime(origin, destination, route.durationSeconds);
      }
      // A2-2 repair 4: a refresh of our own road starts at the car; its
      // "head out" is never the next turn when a later step exists.
      final steps =
          kept != null &&
              route.routedBy == RouteMaker.own &&
              route.instructions.length > 1 &&
              route.instructions.first.type == RouteManeuverType.depart
          ? route.instructions.skip(1)
          : route.instructions;
      // The provider may reuse its lists. Own a snapshot so projection's
      // cached geometry and the displayed polyline cannot diverge later.
      _route = RoadRoute(
        points: List<GeoPoint>.unmodifiable(route.points),
        distanceMeters: route.distanceMeters,
        durationSeconds: route.durationSeconds,
        instructions: List<RouteInstruction>.unmodifiable(steps),
        source: route.source,
        approximate: route.approximate,
        routedBy: route.routedBy,
      );
      _routeLength = 0;
      for (var i = 1; i < route.points.length; i++) {
        _routeLength =
            _routeLength! +
            route.points[i - 1].distanceMetersTo(route.points[i]);
      }
      _instructionHint = 0;
      _progressAlong = null;
      _drivenAlong = null;
      if (_staleTurn == null && !_positionStale) _armStaleTurn();
      // The same road back is not "Route updated".
      // v0.18.171: an estimate is no "Route updated" either.
      if (rerouting &&
          !route.approximate &&
          !_samePoints(kept.points, route.points)) {
        _reroutes++;
      }
      if (_status == NavigationRouteStatus.recalculating) {
        _offRouteAnswers++;
        if (_offRouteAnswers >= maxLoudOffRouteAnswers) _quietReroute = true;
      }
      _status = null;
      _rebuildBanner();
    } catch (_) {
      if (_disposed || token != _routeRequestToken) {
        // Fable round 6: an OLD request failing never touches the current
        // one's escalation (the reset comes after this check).
        return;
      }
      // Fable round 5: a failed 20 s re-ask ends the escalation (the error
      // path below shows the retry); a later empty answer starts afresh.
      _updatingEscalated = false;
      if (kept != null && (silent || !_snapshot.offRoute)) {
        // The route on screen still leads there: keep following it.
        return;
      }
      _routeState = RouteLoadState.failed;
      _route = null;
      _status = NavigationRouteStatus.unavailableRetry;
      _rebuildBanner();
    } finally {
      if (token == _routeRequestToken) {
        _routeInFlight = false;
        if (_legRefetchPending && !_disposed) {
          _legRefetchPending = false;
          unawaited(retryRoute());
        }
        // A fix may have moved off the returned route during the fetch.
        // Banner rebuild could not queue a reroute while the lane was busy.
        if (!_disposed &&
            _routeState == RouteLoadState.ready &&
            _snapshot.offRoute) {
          _scheduleReroute();
        }
      }
    }
  }

  void _rebuildBanner() {
    if (_disposed) {
      return;
    }
    final waiting = _stage == ActiveRideStage.waitingForRider;
    if (waiting) {
      _snapshot = NavigationSnapshot(
        vehicle: _snapshot.vehicle,
        headingDegrees: _snapshot.headingDegrees,
        followCamera: false,
        waitingAtPickup: true,
        route: _route,
        banner: NavigationBanner(
          primary: tr.pickup,
          distanceLabel: tr.navWaitingForRider,
          symbol: NavigationBannerSymbol.arrive,
        ),
        status: _displayStatus,
      );
      notifyListeners();
      return;
    }

    final route = _route;
    RouteProgress? progress;
    if (route != null && route.geoPoints.length >= 2) {
      progress = _progress.measure(
        route: route,
        position: _snapshot.vehicle,
        instructionHint: _instructionHint,
        // driver-r4-34: off route, the last on-route progress still says
        // which pass of a reused road (U-turn, loop) the car is on.
        previousAlongMeters: _progressAlong ?? _drivenAlong,
      );
      _instructionHint = progress.instructionIndex;
      _progressAlong = progress.offRoute ? null : progress.alongMeters;
      if (!progress.offRoute) _drivenAlong = progress.alongMeters;
    }

    if (progress != null &&
        progress.offRoute &&
        _destination != null &&
        _stage != ActiveRideStage.waitingForRider) {
      final now = _now();
      final since = _recalculatingSince ??= now;
      if (_quietReroute || now.difference(since) >= maxRecalculatingShown) {
        // Still off route after the re-routes: keep the new line, no pill.
        _quietReroute = true;
        if (_status == NavigationRouteStatus.recalculating) _status = null;
      } else {
        _status = NavigationRouteStatus.recalculating;
      }
      _scheduleReroute();
    } else if (progress != null && !progress.offRoute) {
      _rerouteDebounce?.cancel();
      _rerouteDebounce = null;
      _rerouteOrigin = null;
      _stuckReroutes = 0;
      _offRouteAnswers = 0;
      _quietReroutes = 0;
      _quietReroute = false;
      _recalculatingSince = null;
      if (_status == NavigationRouteStatus.recalculating) _status = null;
    }

    _snapshot = NavigationSnapshot(
      vehicle: _snapshot.vehicle,
      headingDegrees: _snapshot.headingDegrees,
      followCamera: !_userPausedFollow,
      waitingAtPickup: false,
      route: route,
      banner: _bannerFor(progress),
      status: _displayStatus,
      offRoute: progress?.offRoute ?? false,
    );
    notifyListeners();
  }

  NavigationBanner _bannerFor(RouteProgress? progress) {
    final arrivingToPickup = _stage == ActiveRideStage.headingToPickup;
    // A2-2 repair 2: with a poor position the bar shows what it shows for
    // a road without turns.
    final next = _turnHidden ? null : progress?.nextInstruction;
    // A2-2 point 7: a kind the app does not know has no arrow and no turn
    // words; without a street name it is a road without a turn.
    final unknown = next?.type == RouteManeuverType.unknown;
    final road = (next?.roadName ?? '').trim();
    final instruction = unknown && road.isEmpty ? null : next;
    if (instruction == null) {
      return NavigationBanner(
        primary: arrivingToPickup
            ? tr.navToPickup
            : tr.navToPoint(_targetLabel ?? tr.navDropOffLower),
        // A route without turns: the distance left to the point.
        distanceLabel:
            _displayStatus ??
            (progress == null
                ? NavigationRouteStatus.updating.text
                : RouteInstructionCopy.toPoint(progress.remainingMeters)),
        distanceMeters: _displayStatus == null
            ? progress?.remainingMeters
            : null,
        symbol: arrivingToPickup
            ? NavigationBannerSymbol.straight
            : NavigationBannerSymbol.arrive,
        status: _displayStatus,
      );
    }

    final meters =
        progress?.distanceToManeuverMeters ?? instruction.distanceMeters;
    if (instruction.isArrival) {
      // The side of the street comes with the arrival step, when known.
      final side = instruction.type == RouteManeuverType.arrive
          ? instruction.symbol
          : NavigationBannerSymbol.arrive;
      if (arrivingToPickup) {
        return NavigationBanner(
          primary: meters < RouteInstructionCopy.nowMeters
              ? tr.navPickupAhead
              : tr.pickup,
          distanceLabel: RouteInstructionCopy.toPoint(meters),
          distanceMeters: meters,
          roadName: instruction.roadName,
          symbol: side,
          status: _displayStatus,
        );
      }
      return NavigationBanner(
        primary: _targetLabel != null
            ? (meters < RouteInstructionCopy.nowMeters
                  ? tr.navPointAhead(_targetLabel!)
                  : _targetLabel!)
            : (meters < RouteInstructionCopy.nowMeters
                  ? tr.navDropOffAhead
                  : tr.dropOff),
        distanceLabel: RouteInstructionCopy.toPoint(meters),
        distanceMeters: meters,
        roadName: instruction.roadName,
        symbol: side,
        status: _displayStatus,
      );
    }

    if (unknown) {
      return NavigationBanner(
        primary: road,
        instruction: road,
        distanceLabel: RouteInstructionCopy.formatDistance(meters),
        distanceMeters: meters,
        status: _displayStatus,
        goalPicture: true,
      );
    }

    final towards = instruction.towards;
    final shields = instruction.shields;
    final exitRef = instruction.exitRef;
    // "Exit 165 · Liljeholmen" names the first place; the rest go under it.
    final named =
        exitRef != null &&
        (instruction.type == RouteManeuverType.offRamp ||
            instruction.type == RouteManeuverType.ramp);
    final cue = RouteInstructionCopy.cue(
      type: instruction.type,
      modifier: instruction.modifier,
      exitNumber: instruction.exitNumber,
      exitRef: exitRef,
      towards: towards.isEmpty ? null : towards.first,
      highway: instruction.highway,
      hasRoad: shields.isNotEmpty || (instruction.roadName ?? '').isNotEmpty,
      toll: instruction.toll,
      tunnel: instruction.tunnel,
    );
    final rest = named ? towards.skip(1) : towards;
    return NavigationBanner(
      primary: RouteInstructionCopy.livePrimary(cue: cue, meters: meters),
      instruction: RouteInstructionCopy.liveInstruction(
        cue: cue,
        meters: meters,
      ),
      distanceLabel: RouteInstructionCopy.formatDistance(meters),
      distanceMeters: meters,
      exitRef: named ? exitRef : null,
      roadName: instruction.roadName,
      exitNumber: instruction.exitNumber,
      exitAngleDegrees: instruction.exitAngleDegrees,
      symbol: instruction.symbol,
      status: _displayStatus,
      shields: shields,
      towards: rest.isEmpty ? null : rest.join(', '),
      lanes: RouteLane.matter(instruction.lanes)
          ? instruction.lanes
          : const <RouteLane>[],
      laneModifier: instruction.modifier,
      toll: instruction.toll,
    );
  }

  static bool _samePoints(List<GeoPoint> a, List<GeoPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].latitude != b[i].latitude || a[i].longitude != b[i].longitude) {
        return false;
      }
    }
    return true;
  }

  void _scheduleReroute() {
    final destination = _destination;
    if (_disposed ||
        destination == null ||
        _rerouteDebounce != null ||
        _routeInFlight) {
      return;
    }
    // No fix since this route was asked for: asking again from the same
    // place would bring the same road back.
    if (_route != null && _fixSeq == _routeFixSeq) return;
    // Still near where the last reroute started (parked off the road):
    // wait twice as long each time, up to a minute.
    final last = _rerouteOrigin;
    final stuck =
        last != null && _snapshot.vehicle.distanceMetersTo(last) < _stuckMeters;
    var delay = stuck
        ? _rerouteDelay * math.pow(2, math.min(_stuckReroutes + 1, 5))
        : _rerouteDelay;
    // Moving but still off route with the pill quiet: after one prompt
    // re-route, back off 10, 20, 40, 60 s. Leaving a parked spot (the
    // last re-route was stuck) is prompt again.
    final quiet = _quietReroute && !stuck;
    if (quiet && _quietReroutes > 0) {
      final moving =
          _movingRerouteDelay * math.pow(2, math.min(_quietReroutes - 1, 3));
      if (moving > delay) delay = moving;
    }
    _rerouteDebounce = Timer(
      delay > _maxRerouteDelay ? _maxRerouteDelay : delay,
      () {
        _rerouteDebounce = null;
        if (_disposed) {
          return;
        }
        _stuckReroutes = stuck ? _stuckReroutes + 1 : 0;
        _quietReroutes = quiet ? _quietReroutes + 1 : 0;
        _rerouteOrigin = _snapshot.vehicle;
        unawaited(
          ensureRoute(
            origin: _snapshot.vehicle,
            destination: destination,
            force: true,
            targetLabel: _targetLabel,
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _clearUpdatingEscalation();
    _disposed = true;
    _routeRequestToken++;
    _rerouteDebounce?.cancel();
    _staleTurn?.cancel();
    super.dispose();
  }
}
