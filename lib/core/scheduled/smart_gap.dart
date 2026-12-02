import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';

/// Fable round 4 (route-eta-2026-12-01): the late-ETA check may only take a
/// ride back on a real road time: never on an estimate (source `estimate`,
/// no road line) or an approximate line.
bool lateEtaTrustsRoute(RoadRoute route) =>
    route.source != 'estimate' && !route.approximate;

/// The smart gap (notes Q9/Q10): a scheduled ride must still fit after
/// what the driver does before it. The time needed is the drive to its
/// pickup plus the spare minutes admin sets for its kind of ride.
///
/// Fable round 4 (route-eta-2026-12-01; owner "Yes, OK" to removing the
/// old straight-line code): a drive is the SERVER's time (the held ride's
/// `leaveAt` / `driveSeconds`) or a known ROAD time ([recordRoadTime]),
/// never the straight distance x 1.35. With neither, the time is unknown:
/// no "leave now" yet, no clash, and an offer is not blocked on a guess.
class SmartGap {
  const SmartGap._();

  static final Map<String, int> _roadSeconds = <String, int>{};

  static String _key(GeoPoint from, GeoPoint to) =>
      '${from.latitude.toStringAsFixed(3)},${from.longitude.toStringAsFixed(3)}'
      '>${to.latitude.toStringAsFixed(3)},${to.longitude.toStringAsFixed(3)}';

  /// A road time (Google via the server, or the trip's own road route)
  /// from [from] to [to]; later checks between those places use it.
  static void recordRoadTime(GeoPoint from, GeoPoint to, num seconds) {
    if (!seconds.isFinite || seconds < 0) {
      return;
    }
    if (_roadSeconds.length > 256) {
      _roadSeconds.remove(_roadSeconds.keys.first);
    }
    _roadSeconds[_key(from, to)] = seconds.round();
  }

  @visibleForTesting
  static void resetRoadTimes() => _roadSeconds.clear();

  /// Whether this is a live build (Fable round 5: signs in to the Movera
  /// server, DriverRuntimeConfig.authRequired, or already talks to it). Only the
  /// demo build (no server, no road times at all) uses [demoDriveMinutes].
  static bool Function() liveBackend = () =>
      DriverRuntimeConfig.current.authRequired ||
      LiveDriverServices.instance != null;

  /// Minutes to drive from [from] to [to] by a known road time; at least 1.
  /// Null in a live build when no road time is known (never a straight-line
  /// guess). The demo build has no server, so its sample rides use
  /// [demoDriveMinutes].
  static int? driveMinutes(GeoPoint from, GeoPoint to) {
    final seconds = _roadSeconds[_key(from, to)];
    if (seconds != null) {
      return math.max(1, (seconds / 60).ceil());
    }
    return liveBackend() ? null : demoDriveMinutes(from, to);
  }

  /// DEMO BUILD ONLY (no server): the sample rides' drive times, from the
  /// distance (roads 1.35 x longer, 32 km/h). Never used by a live build.
  static const double roadFactor = 1.35;
  static const double cityKmh = 32;
  static int demoDriveMinutes(GeoPoint from, GeoPoint to) {
    final km = from.distanceMetersTo(to) / 1000 * roadFactor;
    return math.max(1, (km / cityKmh * 60).ceil());
  }

  /// Airport if either end is an airport; then events (set by admin), long
  /// trips, Comfort/Premium and the rest.
  static ScheduledRideKind kindOf(
    ReservationRequestPreview ride,
    ScheduledRideRules rules,
  ) {
    final set = ride.kind;
    if (set != null) {
      return set;
    }
    final airport = RegExp(r'airport|arlanda|terminal', caseSensitive: false);
    if (airport.hasMatch(ride.pickupAddress) ||
        airport.hasMatch(ride.dropoffAddress)) {
      return ScheduledRideKind.airport;
    }
    if (ride.tripKm > rules.longTripKm) {
      return ScheduledRideKind.longTrip;
    }
    final category = ride.category.trim().toLowerCase();
    if (category == 'comfort' || category == 'premium') {
      return ScheduledRideKind.comfortPremium;
    }
    return ScheduledRideKind.normal;
  }

  static ScheduledRideKindRule ruleOf(
    ReservationRequestPreview ride,
    ScheduledRideRules rules,
  ) => rules.ruleFor(kindOf(ride, rules));

  /// [first] and then [second] work out: the first ride, the drive from
  /// its drop-off to the second pickup and the second ride's spare minutes
  /// all fit before the second pickup. False when a time is unknown.
  static bool fitsBefore(
    ReservationRequestPreview first,
    ReservationRequestPreview second, {
    required DateTime now,
    required ScheduledRideRules rules,
  }) {
    final firstAt = first.pickupAt(now);
    final secondAt = second.pickupAt(now);
    if (firstAt == null || secondAt == null || !secondAt.isAfter(firstAt)) {
      return false;
    }
    final drive = driveMinutes(first.dropoff, second.pickup);
    if (drive == null) {
      return false;
    }
    final needed =
        first.tripMinutes + drive + ruleOf(second, rules).spareMinutes;
    return !firstAt.add(Duration(minutes: needed)).isAfter(secondAt);
  }

  /// Two scheduled rides one driver cannot both do: neither order leaves
  /// the gap. Rides whose time is unknown never clash.
  static bool clash(
    ReservationRequestPreview a,
    ReservationRequestPreview b, {
    required DateTime now,
    required ScheduledRideRules rules,
  }) {
    if (a.pickupAt(now) == null || b.pickupAt(now) == null) {
      return false;
    }
    // Fable round 4: no road time between them: unknown, never a clash.
    if (driveMinutes(a.dropoff, b.pickup) == null ||
        driveMinutes(b.dropoff, a.pickup) == null) {
      return false;
    }
    return !fitsBefore(a, b, now: now, rules: rules) &&
        !fitsBefore(b, a, now: now, rules: rules);
  }

  /// "Leave now": the latest moment to set off from [driver] for [ride],
  /// the drive plus the spare minutes before its pickup.
  static DateTime? leaveAt(
    ReservationRequestPreview ride, {
    required GeoPoint driver,
    required DateTime now,
    required ScheduledRideRules rules,
  }) {
    // Fable round 4: the server's own time to leave (its road ETA) first.
    final server = ride.leaveAt;
    if (server != null) {
      return server;
    }
    final at = ride.pickupAt(now);
    if (at == null) {
      return null;
    }
    final seconds = ride.driveSeconds;
    final drive = seconds != null
        ? math.max(1, (seconds / 60).ceil())
        : driveMinutes(driver, ride.pickup);
    if (drive == null) {
      return null;
    }
    final minutes = drive + ruleOf(ride, rules).spareMinutes;
    return at.subtract(Duration(minutes: minutes));
  }

  /// `reservations.lateEta`: an online driver on the way with [eta] left
  /// to the pickup would arrive too late, after [pickupAt] plus the
  /// admin's tolerance. Arriving exactly at the tolerance is on time.
  /// Always false while the rule is off.
  static bool wouldBeLate({
    required DateTime now,
    required DateTime pickupAt,
    required Duration eta,
    required ScheduledRideRules rules,
  }) {
    final rule = rules.lateEta;
    if (!rule.on) {
      return false;
    }
    return now.add(eta).isAfter(pickupAt.add(rule.tolerance));
  }

  /// A trip offered now still leaves time for [ride]: getting to the
  /// trip's pickup, the trip, the drive on to [ride]'s pickup and the spare
  /// minutes all fit before it.
  static bool offerFits({
    required int offerPickupMinutes,
    required int offerTripMinutes,
    required GeoPoint offerDropoff,
    required ReservationRequestPreview ride,
    required DateTime now,
    required ScheduledRideRules rules,
  }) {
    final at = ride.pickupAt(now);
    if (at == null) {
      return true;
    }
    final drive = driveMinutes(offerDropoff, ride.pickup);
    if (drive == null) {
      // Fable round 4: no road time known: an offer is not refused on a guess.
      return true;
    }
    final needed =
        offerPickupMinutes +
        offerTripMinutes +
        drive +
        ruleOf(ride, rules).spareMinutes;
    return !now.add(Duration(minutes: needed)).isAfter(at);
  }

  /// The trip ends in the direction of [target], seen from [from], like
  /// destination mode does with the driver's destination.
  static bool headsToward({
    required GeoPoint from,
    required GeoPoint dropoff,
    required GeoPoint target,
  }) {
    final scale = math.cos(from.latitude * math.pi / 180);
    final tx = (target.longitude - from.longitude) * scale;
    final ty = target.latitude - from.latitude;
    final ox = (dropoff.longitude - from.longitude) * scale;
    final oy = dropoff.latitude - from.latitude;
    final tl = math.sqrt(tx * tx + ty * ty);
    final ol = math.sqrt(ox * ox + oy * oy);
    if (tl == 0 || ol == 0) {
      return true;
    }
    return (tx * ox + ty * oy) / (tl * ol) >= 0.45;
  }
}
