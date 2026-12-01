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
}
