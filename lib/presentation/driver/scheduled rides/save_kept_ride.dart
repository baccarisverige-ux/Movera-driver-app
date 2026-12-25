import 'dart:async';

import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

/// W1-14: the Accept of [offer] is won and the server keeps the ride for
/// later ([ClaimResult.kept]): it is in Scheduled rides › Accepted, as after
/// Match on the booked ride pop-up. The words for the driver.
IslandMessage saveKeptRide(RideOffer? offer) {
  final tripId = offer?.tripId;
  if (tripId != null) ScheduledRideStore.take(tripId, upcoming: true);
  if (LiveDriverServices.instance?.reservations case final live?) {
    unawaited(ScheduledRideStore.syncFromServer(live));
  }
  final at = offer?.bookedAt;
  return at == null
      ? HomeIslandNotices.reservationAccepted
      : HomeIslandNotices.reservationAcceptedAt(ServerReservation.clockOf(at));
}
