import 'package:flutter/foundation.dart';
import 'package:movera/core/geo/geo_point.dart';

/// Contract v0.18.144 (`contract.json#liveLocation`, owner 2026-11-20 "on
/// driver app on map he can see the rider prescise location when rider
/// share his location"): the rider's live point from the trip stream's
/// `event: live_location` frame (no id). In memory only, never stored.
class RiderLiveDot {
  const RiderLiveDot({
    required this.tripId,
    required this.point,
    required this.at,
    this.accuracyM,
  });

  final String tripId;
  final GeoPoint point;
  final double? accuracyM;
  final DateTime at;
}

abstract final class LiveLocationHub {
  /// The rider's latest live point; null when the rider is not sharing.
  static final ValueNotifier<RiderLiveDot?> riderDot =
      ValueNotifier<RiderLiveDot?>(null);

  /// The rider's first name for the map label (set by the trip card).
  static String riderLabel = '';

  /// A point older than this is gone (3 × the 8 s send).
  static const staleAfter = Duration(seconds: 24);

  /// True when [json] was a live frame (then it is not a trip event).
  static bool offer(Map<String, dynamic> json, {DateTime? now}) {
    if (json.containsKey('eventId') || json.containsKey('sequence')) {
      return false;
    }
    final tripId = json['tripId'];
    final side = json['side'];
    final sharing = json['sharing'];
    if (tripId is! String ||
        (side != 'rider' && side != 'driver') ||
        sharing is! bool) {
      return false;
    }
    // The driver's own point echo: ignored here.
    if (side != 'rider') return true;
    final lat = json['lat'];
    final lng = json['lng'];
    if (!sharing || lat is! num || lng is! num) {
      riderDot.value = null;
      return true;
    }
    final accuracy = json['accuracyM'];
    riderDot.value = RiderLiveDot(
      tripId: tripId,
      point: GeoPoint(lat.toDouble(), lng.toDouble()),
      accuracyM: accuracy is num ? accuracy.toDouble() : null,
      at: now ?? DateTime.now(),
    );
    return true;
  }

  /// The rider's last fresh place per trip, until pickup, the ride's end,
  /// a cancel or the screen's close; in memory only, never stored. It keeps
  /// the grey pin at the last known place when the trip screen is built
  /// again after the rider stopped sharing.
  static final Map<String, GeoPoint> _lastPlace = {};

  static GeoPoint? lastPlaceOf(String tripId) => _lastPlace[tripId];

  static void rememberPlace(String tripId, GeoPoint point) =>
      _lastPlace[tripId] = point;

  static void forgetPlace(String tripId) => _lastPlace.remove(tripId);

  /// The trip ended or the screen closed: forget the point.
  static void clear() {
    riderDot.value = null;
    _lastPlace.clear();
  }

  /// The fresh point of [tripId], or null.
  static RiderLiveDot? freshFor(String? tripId, {DateTime? now}) {
    final dot = riderDot.value;
    if (dot == null || dot.tripId != tripId) return null;
    return (now ?? DateTime.now()).difference(dot.at) > staleAfter ? null : dot;
  }
}

/// The phone's last sent GPS fix (`GeoFix` map) as a point, only when it is
/// at most [maxAge] old; else null (then nothing is sent).
GeoPoint? freshDriverPoint(
  Map<String, Object?>? fix, {
  DateTime? now,
  Duration maxAge = const Duration(seconds: 30),
}) {
  final lat = fix?['lat'];
  final lng = fix?['lng'];
  final at = DateTime.tryParse('${fix?['measuredAt']}');
  if (lat is! num || lng is! num || at == null) return null;
  if ((now ?? DateTime.now()).difference(at) > maxAge) return null;
  final point = GeoPoint(lat.toDouble(), lng.toDouble());
  return point.isValid ? point : null;
}

/// A place that may go to the rider, and how wide it is.
typedef LivePoint = ({GeoPoint point, double? accuracyM});

/// A place wider than this is not shared (the server's number for a rider's).
const double widestLivePointM = 100;

/// [fix] (`GeoFix`) as a point to share: recent ([freshDriverPoint]), of a
/// known width (0 is a phone that does not know it) and not wider than
/// [widestLivePointM]; else null.
LivePoint? freshLivePoint(Map<String, Object?>? fix, {DateTime? now}) {
  final point = freshDriverPoint(fix, now: now);
  if (point == null) return null;
  final wide = fix?['accuracy'];
  if (wide is! num || wide <= 0 || wide > widestLivePointM) return null;
  return (point: point, accuracyM: wide.toDouble());
}
