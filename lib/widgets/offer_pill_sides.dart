import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/navigation/route_camera_fit.dart';
import 'package:movera/widgets/offer_route_marks.dart';
import 'package:movera/widgets/route_mark_pins.dart';

/// On which side of its mark each pill stands.
typedef OfferPillSides = ({PillSide pickup, PillSide dropoff});

/// Finds the free sides (leader, 24 Dec): a pill never lies on the route's
/// line, on the other mark or its pill, or on a stop, where the map has a
/// side without them. Pickup: right, else left, above, below; drop-off:
/// above (as approved), else right, left, below.
abstract final class OfferPillPlaces {
  static const OfferPillSides usual = (
    pickup: PillSide.right,
    dropoff: PillSide.above,
  );

  static const _pickup = [
    PillSide.right,
    PillSide.left,
    PillSide.above,
    PillSide.below,
  ];
  static const _dropoff = [
    PillSide.above,
    PillSide.right,
    PillSide.left,
    PillSide.below,
  ];

  /// Half the line with its white edge, and a little air.
  static const double _clear = 6;

  /// The sides for a trip, starting with [now] (what stands there stays
  /// while it is free). [fitOf] is the camera for each choice: it makes
  /// room for the pills, so they are always inside the free map.
  static OfferPillSides choose({
    required OfferPillSides now,
    required GeoPoint pickup,
    required GeoPoint dropoff,
    required String pickupValue,
    required String dropoffValue,
    required List<GeoPoint> road,
    required List<GeoPoint> stops,
    required RouteCameraFit? Function(OfferPillSides sides) fitOf,
  }) {
    final choices = <OfferPillSides>[
      for (final p in _pickup)
        for (final d in _dropoff) (pickup: p, dropoff: d),
    ];
    int rank(OfferPillSides s) =>
        _pickup.indexOf(s.pickup) + _dropoff.indexOf(s.dropoff);
    choices.sort((a, b) => rank(a).compareTo(rank(b)));
    var best = now;
    var least = double.infinity;
    for (final sides in [now, ...choices]) {
      final fit = fitOf(sides);
      if (fit == null) return now;
      Offset at(GeoPoint point) => routeFitProject(fit, Offset.zero, point);
      final from = at(pickup), to = at(dropoff);
      final pills = [
        OfferRouteMarks.pillAt(
          RouteMarkKind.pickup,
          pickupValue,
          sides.pickup,
        ).shift(from),
        OfferRouteMarks.pillAt(
          RouteMarkKind.dropoff,
          dropoffValue,
          sides.dropoff,
        ).shift(to),
      ];
      final line = road.map(at).toList();
      var covered = 0.0;
      for (final pill in pills) {
        final area = pill.inflate(_clear);
        for (var i = 1; i < line.length; i++) {
          covered += lengthInside(area, line[i - 1], line[i]);
        }
        for (final stop in stops) {
          if (area.contains(at(stop))) covered += 40;
        }
      }
      // The other mark, and the two pills on each other.
      if (pills[0].inflate(12).contains(to)) covered += 40;
      if (pills[1].inflate(12).contains(from)) covered += 40;
      if (pills[0].inflate(2).overlaps(pills[1])) covered += 40;
      if (covered < least - .5) {
        best = sides;
        least = covered;
      }
      if (covered < .5) break;
    }
    return best;
  }

  /// How much of the straight piece [a]–[b] runs inside [area].
  static double lengthInside(Rect area, Offset a, Offset b) {
    var from = 0.0, to = 1.0;
    final d = b - a;
    for (final (start, step, low, high) in [
      (a.dx, d.dx, area.left, area.right),
      (a.dy, d.dy, area.top, area.bottom),
    ]) {
      if (step.abs() < 1e-9) {
        if (start < low || start > high) return 0;
        continue;
      }
      final one = (low - start) / step, two = (high - start) / step;
      from = math.max(from, math.min(one, two));
      to = math.min(to, math.max(one, two));
    }
    return to <= from ? 0 : (to - from) * d.distance;
  }
}
