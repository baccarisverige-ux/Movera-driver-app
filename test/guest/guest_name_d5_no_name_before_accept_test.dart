import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/scheduled/server_reservations.dart';

/// D5 (guest booking, v0.18.205 `guestBooking.offer` / `reservationGate`):
/// no name before accept. Even if an offer or an open booked ride carried a
/// guestName by mistake, the offer card, radar and open lists show none.
void main() {
  Map<String, Object?> m(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };

  test('an offer never carries a name (guestName ignored)', () {
    final offer = OfferWire.parse({
      'offerId': 'o1',
      'tripId': 'trp_1',
      'kind': 'radar',
      'status': 'open',
      'version': 1,
      'fare': m(12000),
      'driverEarnings': m(9000),
      'source': 'system',
      'pickup': {'address': 'A', 'lat': 59.33, 'lng': 18.06},
      'dropoff': {'address': 'B', 'lat': 59.34, 'lng': 18.07},
      'categoryId': 'economy',
      'paymentMethod': 'cash',
      'pickupEtaSeconds': 180,
      'pickupMeters': 900,
      'tripSeconds': 720,
      'tripMeters': 5200,
      'guestName': 'Ali Omar',
    });
    expect(offer.riderName, isEmpty);
    expect(offer.toString(), isNot(contains('Ali')));
  });

  test('an open booked ride shows no guest (scope open has none)', () {
    final open = ServerReservation.fromJson({
      'tripId': 'g-res-open',
      'version': 1,
      'scheduledAt': '2026-12-20T14:00:00Z',
      'categoryId': 'economy',
      'rideType': 'normal',
      'pickup': {'address': 'A', 'lat': 59.33, 'lng': 18.06},
      'dropoff': {'address': 'B', 'lat': 59.34, 'lng': 18.07},
      'distanceMeters': 8000,
      'durationSeconds': 1080,
      'earnings': const Money(minorUnits: 12000, currency: 'SEK').toJson(),
      'status': 'open',
      'mustBeOnlineAt': '2026-12-20T13:00:00Z',
    });
    expect(open.guestName, isNull);
    expect(open.riderFirstName, isEmpty);
  });
}
