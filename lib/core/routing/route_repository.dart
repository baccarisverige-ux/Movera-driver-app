import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/routing/route_instruction.dart';

class RoadRoute {
  const RoadRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.instructions = const <RouteInstruction>[],
    this.source,
    this.approximate = false,
    this.routedBy,
  });

  /// Domain polyline. Presentation converts via `RoadRouteMaps.latLngPoints`.
  final List<GeoPoint> points;
  final double distanceMeters;
  final double durationSeconds;
  final List<RouteInstruction> instructions;

  /// v0.18.171 (contract.json#googleRoadLines): where GET /routes/driving
  /// took the line from: "google", "stored" or "estimate". Null from an
  /// older server or another router.
  final String? source;

  /// The line is the server's straight estimate (source "estimate"), not a
  /// road line. Drawn dashed in Movera grey; never a failed re-route.
  final bool approximate;

  /// Who made this line and its steps ([RouteMaker]): "google", "own" or
  /// "none". Null from an older server, another router or a word the app
  /// does not know: then everything is as before the word existed.
  final String? routedBy;

  List<GeoPoint> get geoPoints => points;
}

/// The turns job (A2-2): GET /routes/driving says beside `routes` and
/// `source` who made the line ([field]). The one place the app reads it.
abstract final class RouteMaker {
  static const field = 'routedBy';

  /// Google's line, also every fall back; no steps.
  static const google = 'google';

  /// Our own route server made the line AND its steps.
  static const own = 'own';

  /// No line at all.
  static const none = 'none';

  static const _known = {google, own, none};

  /// The maker in [raw], or null for anything else (an older server).
  static String? read(Object? raw) =>
      raw is String && _known.contains(raw) ? raw : null;

  /// Both makers known and different.
  static bool changed(String? before, String? now) =>
      before != null && now != null && before != now;
}

abstract interface class RouteRepository {
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  });
}
