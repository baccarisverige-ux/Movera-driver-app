import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';

/// D4 (guest booking, v0.18.205): the leave-now popup of a held booked
/// ride names the guest, else the rider's first name. The server's push
/// keeps the holder's wording (not built here).
void main() {
  setUp(() => DriverAppTexts.language = 'en');

  ReservationRequestPreview ride({String? guest}) =>
      ServerReservation.fromJson({
        'tripId': 'g-res-1',
        'version': 3,
        'scheduledAt': '2026-12-20T14:00:00Z',
        'categoryId': 'economy',
        'rideType': 'normal',
        'pickup': {'address': 'Sergels torg', 'lat': 59.33, 'lng': 18.06},
        'dropoff': {'address': 'Medborgarplatsen', 'lat': 59.31, 'lng': 18.07},
        'distanceMeters': 8000,
        'durationSeconds': 1080,
        'earnings': const Money(minorUnits: 12000, currency: 'SEK').toJson(),
        'status': 'accepted',
        'mustBeOnlineAt': '2026-12-20T13:00:00Z',
        'riderFirstName': 'Maria',
        'guestName': ?guest,
      }).toPreview(dayWord: (_) => 'Today', pickupLabel: (t) => t);

  test('preview.passengerName: guest, else the rider first name', () {
    expect(ride(guest: 'Ali Omar').passengerName, 'Ali Omar');
    expect(ride().passengerName, 'Maria');
  });

  test('the leave-now island names the guest', () {
    final preview = ride(guest: 'Ali Omar');
    expect(
      HomeIslandNotices.leaveNow(
        '14:00',
        riderName: preview.passengerName,
      ).title,
      'Time to drive to pickup · Ali Omar',
    );
  });

  test('Home uses passengerName for the leave-now popup and alert', () {
    final src = File(
      'lib/presentation/driver/home/home_scheduled.dart',
    ).readAsStringSync();
    expect(src, contains('riderName: ride.passengerName'));
    expect(src, contains('tr.leaveNowTimeToDriveName(ride.passengerName)'));
    expect(src, isNot(contains('tr.leaveNowTimeToDriveName(ride.riderName)')));
  });
}
