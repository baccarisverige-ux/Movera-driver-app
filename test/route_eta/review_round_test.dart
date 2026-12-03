// route-eta-2026-12-01 (Fable review): driver maps draw no line unless real
// road geometry; the server ETA is aged; a new leg version re-asks the route.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/presentation/driver/home/components/reservation_route_map.dart';

class _Straight implements RouteRepository {
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async => RoadRoute(
    points: [origin, destination],
    distanceMeters: 1000,
    durationSeconds: 120,
    approximate: true,
  );
}

void main() {
  const ride = ReservationRequestPreview(
    category: 'Comfort',
    fare: '126,75 kr',
    pickupLabel: 'Pickup today 01:50',
    pickupAddress: 'Gamla vägen',
    dropoffAddress: 'Solna centrum',
    pickupTime: '01:50',
    pickupDay: 'Today',
    tripMinutes: 20,
    tripKm: 9,
    pickup: GeoPoint(59.33, 18.06),
    dropoff: GeoPoint(59.36, 18.0),
  );

  test('reservation map: routing off or a straight leg = no line, never '
      'the waypoints joined', () async {
    expect(await loadReservationRoute(ride, null), isEmpty);
    expect(await loadReservationRoute(ride, _Straight()), isEmpty);
  });

  test('TripEta: legVersion, nextStop and the aged seconds', () {
    final eta = TripEta.tryParse({
      'etaSeconds': 300,
      'distanceMeters': 2000,
      'target': 'dropoff',
      'at': '2026-12-01T12:00:00Z',
      'source': 'google',
      'legVersion': 1764590400,
      'nextStop': {'index': 0, 'etaSeconds': 120, 'distanceMeters': 800},
    })!;
    expect(eta.legVersion, 1764590400);
    expect(eta.nextStop!.etaSeconds, 120);
    expect(eta.secondsAt(DateTime.utc(2026, 12, 1, 12, 0, 30)), 270);
  });

  test('round 2: to a middle stop the island uses the next-stop ETA', () {
    final eta = TripEta.tryParse({
      'etaSeconds': 900,
      'distanceMeters': 6000,
      'target': 'dropoff',
      'nextStop': {'index': 1, 'etaSeconds': 240, 'distanceMeters': 1500},
    })!;
    expect(eta.forNextStop(1)!.etaSeconds, 240);
    expect(eta.forNextStop(0), isNull);
  });
}
