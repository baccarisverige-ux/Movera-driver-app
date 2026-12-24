import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_active_trip.dart';

/// SET-PICKUP-NEW-LOOK (ledger row 1058), driver part: "to prove with a
/// test, not to build". The rider's new pickup screen (contract 0.18.257
/// walkToPickup) adds only a rider call, GET /trips/{tripId}/pickup-walk,
/// and a rider setting; "the driver app is not changed" and the rider's
/// point "is never sent to the driver". The driver's trip is read from
/// TripProjection.pickup alone: these tests pin that the pickup point and
/// address reach the trip screen exactly as the server sends them, and that
/// rider-side walk data, should any ever ride along, changes nothing.
void main() {
  Map<String, dynamic> trip({Map<String, dynamic> extra = const {}}) => {
    'tripId': 't-1058',
    'version': 3,
    'status': 'driver_to_pickup',
    'pickup': {
      'lat': 59.3326,
      'lng': 18.0649,
      'address': 'Drottninggatan 53, Stockholm',
    },
    'dropoff': {
      'lat': 59.3500,
      'lng': 18.0700,
      'address': 'Odenplan, Stockholm',
    },
    'paymentMethod': 'card',
    ...extra,
  };

  test('the pickup point and address are the server\'s, unchanged', () {
    final ride = LiveActiveTrip.snapshotOf(trip())!;
    expect(ride.pickupLat, 59.3326);
    expect(ride.pickupLng, 18.0649);
    expect(ride.pickupAddress, 'Drottninggatan 53, Stockholm');
  });

  test('rider-side walk data changes nothing on the driver\'s trip', () {
    final plain = LiveActiveTrip.snapshotOf(trip())!;
    final withWalk = LiveActiveTrip.snapshotOf(
      trip(
        extra: {
          // What the rider's screen reads (PickupWalk, RiderAppConfig);
          // never part of the driver's projection, tested as if it were.
          'pickupWalk': {
            'polyline': '_p~iF~ps|U_ulLnnqC',
            'distanceMeters': 420,
            'durationSeconds': 330,
          },
          'walkToPickup': {'on': true, 'maxMeters': 2000},
          'riderPoint': {'lat': 59.3300, 'lng': 18.0600},
        },
      ),
    )!;
    expect(withWalk.pickupLat, plain.pickupLat);
    expect(withWalk.pickupLng, plain.pickupLng);
    expect(withWalk.pickupAddress, plain.pickupAddress);
    expect(withWalk.dropoffAddress, plain.dropoffAddress);
  });
}
