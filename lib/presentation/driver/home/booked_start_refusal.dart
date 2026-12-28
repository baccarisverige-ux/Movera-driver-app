import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_error_message.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

export 'package:movera/presentation/driver/scheduled%20rides/save_kept_ride.dart';

/// W3: why « Starta nu mot upphämtningen » did not start the booked ride
/// (`POST /driver/reservations/{id}/start` refused), in the server's reason.
/// [startFrom] is the start time the server gave; said only while it is
/// still ahead of [now]. Kept out of home.dart (its size limit,
/// test/audit/home_map_sheet_split_test.dart).
String bookedStartRefusalMessage(
  ReservationRefusal refused, {
  DateTime? startFrom,
  DateTime? now,
}) => switch (refused) {
  ReservationRefusal.network => tr.islandNoConnection,
  ReservationRefusal.tooEarly => [
    tr.schedStartTooEarly,
    if (startFrom != null && startFrom.isAfter(now ?? DateTime.now()))
      tr.schedStartFrom(ServerReservation.clockOf(startFrom)),
  ].join(' '),
  ReservationRefusal.onTrip => tr.schedStartOnTrip,
  ReservationRefusal.notOnline => tr.schedStartOffline,
  _ => liveTripErrorMessage(null),
};

/// [bookedStartRefusalMessage] for ride [tripId]. Too early means the ride
/// changed since this phone read it, so it is read once more for the time.
Future<String> bookedStartRefusalText(
  LiveReservations live,
  String tripId,
  ReservationRefusal refused,
) async {
  if (refused != ReservationRefusal.tooEarly) {
    return bookedStartRefusalMessage(refused);
  }
  await ScheduledRideStore.syncFromServer(live);
  return bookedStartRefusalMessage(
    refused,
    startFrom: ScheduledRideStore.serverRow(tripId)?.mustBeOnlineAt,
  );
}
