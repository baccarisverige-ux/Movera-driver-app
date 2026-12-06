import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/live/live_active_trip.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/guest_name.dart';
import 'package:movera/core/ride/next_trip.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D1 (guest booking, contract v0.18.205 `guestBooking`): the driver app
/// reads the optional `guestName` wherever it reads the rider's first name
/// after accept. Missing, blank or an older server = null; older saved JSON
/// still loads.
void main() {
  Map<String, Object?> projection({Object? guest}) => {
    'tripId': 'g-trip-1',
    'status': 'accepted',
    'version': 2,
    'categoryId': 'economy',
    'paymentMethod': 'cash',
    'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Sergels torg'},
    'dropoff': {'lat': 59.31, 'lng': 18.07, 'address': 'Medborgarplatsen'},
    'rider': {'firstName': 'Maria'},
    'guestName': ?guest,
  };

  Map<String, dynamic> reservation({Object? guest}) => {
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
  };

  WaybillRecord waybill({String? guest}) => WaybillRecord(
    tripId: 'g-trip-1',
    statusLabel: WaybillRecord.completed,
    issuedAt: DateTime(2026, 12, 6, 10),
    fare: '120,00 kr',
    service: 'Movera',
    riderName: 'Maria',
    guestName: guest,
    pickup: 'Sergels torg',
    dropoff: 'Medborgarplatsen',
    source: WaybillRecord.moveraRadarSource,
    driverName: 'Driver',
    vehicle: 'Volvo',
    licensePlate: 'ABC123',
    passengerCapacity: 4,
  );

  group('guestNameOf', () {
    test('a real name trimmed; missing, blank or not a string = null', () {
      expect(guestNameOf(' Ali Omar '), 'Ali Omar');
      expect(guestNameOf(null), isNull);
      expect(guestNameOf(''), isNull);
      expect(guestNameOf('   '), isNull);
      expect(guestNameOf(42), isNull);
    });
    test('passengerName = guestName ?? riderName', () {
      expect(passengerNameOf(guestName: 'Ali', riderName: 'Maria'), 'Ali');
      expect(passengerNameOf(guestName: null, riderName: 'Maria'), 'Maria');
    });
  });

  test('TripLiveDetails reads guestName; a later read without it keeps it', () {
    final live = TripLiveDetails.fromProjection(projection(guest: 'Ali Omar'));
    expect(live.guestName, 'Ali Omar');
    expect(live.rider?.firstName, 'Maria');
    final later = TripLiveDetails.fromProjection({'status': 'arrived'});
    expect(later.guestName, isNull);
    expect(later.merge(live).guestName, 'Ali Omar');
    expect(live.withEta(null).guestName, 'Ali Omar');
    expect(
      TripLiveDetails.fromProjection(projection(guest: '  ')).guestName,
      isNull,
    );
  });

  test('LiveActiveTrip snapshot carries guestName, holder stays riderName', () {
    final ride = LiveActiveTrip.snapshotOf(projection(guest: 'Ali Omar'))!;
    expect(ride.guestName, 'Ali Omar');
    expect(ride.riderName, 'Maria');
    expect(LiveActiveTrip.snapshotOf(projection())!.guestName, isNull);
  });

  test('PersistedActiveRide saves guestName; old JSON loads as null', () {
    const ride = PersistedActiveRide(
      tripId: 'g-trip-1',
      stage: ActiveRideStage.waitingForRider,
      riderName: 'Maria',
      guestName: 'Ali Omar',
    );
    final json = ride.toJson();
    expect(json['guestName'], 'Ali Omar');
    expect(PersistedActiveRide.fromJson(json)!.guestName, 'Ali Omar');
    expect(ride.stamped().guestName, 'Ali Omar');
    json.remove('guestName');
    final old = PersistedActiveRide.fromJson(json)!;
    expect(old.guestName, isNull);
    expect(old.riderName, 'Maria');
    const plain = PersistedActiveRide(
      tripId: 'p',
      stage: ActiveRideStage.onTrip,
    );
    expect(plain.toJson().containsKey('guestName'), isFalse);
  });

  test('NextTrip: queued projection and booked ride carry guestName', () {
    final queued = NextTrip.fromQueued(projection(guest: 'Ali Omar'))!;
    expect(queued.guestName, 'Ali Omar');
    expect(queued.riderName, 'Maria');
    expect(queued.passengerName, 'Ali Omar');
    expect(NextTrip.fromQueued(projection())!.passengerName, 'Maria');
    final started = nextTripOfProjection({
      ...projection(guest: 'Ali Omar'),
      'kind': 'scheduled',
      'scheduledAt': '2026-12-20T14:00:00Z',
    })!;
    expect(started.passengerName, 'Ali Omar');
    final booked = NextTrip.fromBooked(
      ServerReservation.fromJson(reservation(guest: 'Ali Omar')),
    );
    expect(booked.guestName, 'Ali Omar');
    expect(booked.passengerName, 'Ali Omar');
  });

  test(
    'ServerReservation (scope accepted) reads guestName; preview keeps it',
    () {
      final ride = ServerReservation.fromJson(reservation(guest: 'Ali Omar'));
      expect(ride.guestName, 'Ali Omar');
      expect(ride.riderFirstName, 'Maria');
      final preview = ride.toPreview(
        dayWord: (_) => 'Today',
        pickupLabel: (t) => t,
      );
      expect(preview.guestName, 'Ali Omar');
      expect(preview.riderName, 'Maria');
      expect(ServerReservation.fromJson(reservation()).guestName, isNull);
      expect(
        ServerReservation.fromJson(reservation(guest: '')).guestName,
        isNull,
      );
    },
  );

  test('live history row reads guestName', () {
    final row = LiveTripHistory.recordOf({
      ...projection(guest: 'Ali Omar'),
      'status': 'completed',
      'earned': const Money(minorUnits: 9000, currency: 'SEK').toJson(),
    });
    expect(row.guestName, 'Ali Omar');
    expect(row.riderName, 'Maria');
    expect(
      LiveTripHistory.recordOf({
        ...projection(),
        'status': 'completed',
      }).guestName,
      isNull,
    );
  });

  test('waybill keeps guestName through copyWith and bonus lines', () {
    final record = waybill(guest: 'Ali Omar');
    expect(record.copyWith(fare: '1 kr').guestName, 'Ali Omar');
    expect(
      record
          .withServerLines(
            driverBonus: const Money(minorUnits: 500, currency: 'SEK'),
          )
          .guestName,
      'Ali Omar',
    );
  });

  test('completion journal and stored history keep guestName', () async {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    await CompletionJournal(
      active: MemoryActiveRideRepository(),
    ).finish(waybill(guest: 'Ali Omar'));
    final rows = await PrefsTripHistoryRepository().list();
    expect(rows.single.guestName, 'Ali Omar');
    expect(rows.single.riderName, 'Maria');
  });

  test('older stored history rows (no guestName) still load', () async {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    await CompletionJournal(
      active: MemoryActiveRideRepository(),
    ).finish(waybill());
    final rows = await PrefsTripHistoryRepository().list();
    expect(rows.single.guestName, isNull);
    expect(rows.single.riderName, 'Maria');
  });
}
