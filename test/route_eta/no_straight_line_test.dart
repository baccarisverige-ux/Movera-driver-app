// route-eta-2026-12-01 (owner 2026-12-01): the route on every driver map is a
// real road line, never a straight two-point line (offer card, navigation to
// pickup, on trip, destination mode, reservations, history).
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_route_lines.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/widgets/offer_route_line.dart';
import 'package:movera/core/geo/geo_point.dart';

void main() {
  const a = LatLng(59.3293, 18.0686);
  const b = LatLng(59.3400, 18.0500);
  const road = [a, LatLng(59.3320, 18.0650), LatLng(59.3370, 18.0560), b];

  test('the shared style draws nothing for a straight two-point line', () {
    expect(DriverRouteStyle.polylines(id: 'r', points: const [a, b]), isEmpty);
    expect(OfferRouteLine.polylines(const [a, b]), isEmpty);
    expect(DriverRouteStyle.polylines(id: 'r', points: road), isNotEmpty);
  });

  test(
    'navigation: a straight 2-point line is never drawn, even approximate',
    () {
      final lines = TripRouteLines();
      lines.sync(
        [GeoPoint(a.latitude, a.longitude), GeoPoint(b.latitude, b.longitude)],
        0,
        14,
        approximate: true,
      );
      expect(lines.value, isEmpty);
      lines.sync(
        [GeoPoint(a.latitude, a.longitude), GeoPoint(b.latitude, b.longitude)],
        0,
        14,
      );
      expect(lines.value, isEmpty);
      lines.sync(
        [for (final p in road) GeoPoint(p.latitude, p.longitude)],
        0,
        14,
      );
      expect(lines.value, isNotEmpty);
      for (final line in lines.value) {
        expect(line.points.length, greaterThanOrEqualTo(2));
      }
    },
  );

  // Review round 3: along the WHOLE route the remaining road line is drawn,
  // the last stretch ([car, end]) included; 0 m only was not enough.
  test('navigation: the remaining road line draws all the way to the end', () {
    final geo = [for (final p in road) GeoPoint(p.latitude, p.longitude)];
    var total = 0.0;
    for (var i = 1; i < geo.length; i++) {
      total += geo[i - 1].distanceMetersTo(geo[i]);
    }
    for (var m = 0.0; m < total - 5; m += total / 20) {
      final lines = TripRouteLines()..sync(geo, m, 14);
      expect(
        lines.value.where((l) => l.polylineId.value != 'traveled-road-route'),
        isNotEmpty,
        reason: 'at $m m of $total m',
      );
    }
  });
}
