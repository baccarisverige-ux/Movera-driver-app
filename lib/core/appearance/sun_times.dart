import 'dart:math' as math;

import 'package:movera/core/geo/geo_point.dart';

/// Dark mode S1 (owner 2026-12-30): Auto = light by day, dark from sunset to
/// sunrise, worked out on the phone from the clock and a position. No
/// network. The sun's height above the horizon (low-precision solar
/// position, good to about a minute); "set" is the standard -0.833°
/// (the sun's disc plus the air's bending), as almanacs count sunset.
/// Polar night and midnight sun come out right by themselves.
abstract final class SunTimes {
  static const double sunsetElevation = -0.833;

  /// True between sunset and sunrise at [where] at the moment [now].
  static bool isDark(DateTime now, GeoPoint where) =>
      elevation(now, where) < sunsetElevation;

  /// The sun's height above the horizon in degrees.
  static double elevation(DateTime now, GeoPoint where) {
    const rad = math.pi / 180;
    final days = now.toUtc().millisecondsSinceEpoch / 86400000.0 - 10957.5;
    final meanLong = (280.460 + 0.9856474 * days) % 360;
    final anomaly = ((357.528 + 0.9856003 * days) % 360) * rad;
    final eclipticLong =
        (meanLong + 1.915 * math.sin(anomaly) + 0.020 * math.sin(2 * anomaly)) *
        rad;
    final obliquity = (23.439 - 0.0000004 * days) * rad;
    final rightAscension = math.atan2(
      math.cos(obliquity) * math.sin(eclipticLong),
      math.cos(eclipticLong),
    );
    final declination = math.asin(math.sin(obliquity) * math.sin(eclipticLong));
    final siderealDeg = ((18.697374558 + 24.06570982441908 * days) % 24) * 15;
    final hourAngle = (siderealDeg + where.longitude) * rad - rightAscension;
    final lat = where.latitude * rad;
    final sinElevation =
        math.sin(lat) * math.sin(declination) +
        math.cos(lat) * math.cos(declination) * math.cos(hourAngle);
    return math.asin(sinElevation.clamp(-1.0, 1.0)) / rad;
  }
}
