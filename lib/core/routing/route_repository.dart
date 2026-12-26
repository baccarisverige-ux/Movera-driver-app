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
    this.maker,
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

  /// Who made the line, in every answer beside [source] ("stored" does not
  /// say it). Null: not said (today's server, another router).
  final String? maker;

  /// The answer's field for [maker], and its words for Movera's own road
  /// and for Google's.
  static const makerField = 'maker';
  static const ownMaker = 'movera';
  static const googleMaker = 'google';

  RoadRoute copyWith({
    List<GeoPoint>? points,
    List<RouteInstruction>? instructions,
  }) => RoadRoute(
    points: points ?? this.points,
    distanceMeters: distanceMeters,
    durationSeconds: durationSeconds,
    instructions: instructions ?? this.instructions,
    source: source,
    approximate: approximate,
    maker: maker,
  );

  List<GeoPoint> get geoPoints => points;
}

abstract interface class RouteRepository {
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  });
}
