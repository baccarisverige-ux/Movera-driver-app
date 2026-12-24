import 'package:movera/core/live/live_trip_commands.dart' show LiveFix;
import 'package:movera/core/location/driver_location_repository.dart';

/// A place of the phone as the contract's `GeoFix`, with its own width;
/// null when the point itself is not valid.
LiveFix? wireFix(DriverLocation location, DateTime measuredAt) {
  final point = location.point;
  if (!point.isValid) return null;
  final heading = location.headingDegrees;
  final speed = location.speedMetersPerSecond;
  final accuracy = location.accuracyMeters;
  return {
    'lat': point.latitude,
    'lng': point.longitude,
    'accuracy': accuracy != null && accuracy.isFinite && accuracy >= 0
        ? accuracy
        : 100.0,
    if (heading.isFinite && heading >= 0 && heading < 360) 'heading': heading,
    if (speed != null && speed.isFinite && speed >= 0) 'speedMps': speed,
    if (speed != null && speed.isFinite) 'moving': speed >= 1,
    'measuredAt': measuredAt.toUtc().toIso8601String(),
  };
}
