part of 'accept_ride.dart';

/// T21 / Fable D-1 (owner 27 Dec, "permanent solution"): the ONE road to
/// the trip screen.
///
/// Every place that opens a trip (a live accept from Home or the Radar
/// list, the next trip, a trip opened again after a restart) first puts
/// the trip in one [PersistedActiveRide] and opens it here. So every road
/// draws the screen from the same data, the same way. Nothing else in
/// `lib/` builds [AcceptRide] itself: the guard test
/// `test/trip_screen_guard/one_road_test.dart` is red if one does.
///
/// [start] says only how the screen begins, never what it shows:
/// - [TripScreenStart.accepted]: a trip just taken. Nothing to restore,
///   its sheet opens by itself (as before).
/// - [TripScreenStart.saved]: the saved trip (a reopen, or the next trip
///   the server or the journal saved). The screen reads back what was
///   saved (clock, waiting, next trip), as before. [justAccepted] keeps
///   the old choice of those callers (the next trip opens its sheet).
enum TripScreenStart { accepted, saved }

/// The trip screen for [ride]. See [TripScreenStart].
AcceptRide tripScreenFor(
  PersistedActiveRide ride, {
  required TripScreenStart start,
  Key? key,
  String? offerId,
  bool justAccepted = false,
  bool bookedStart = false,
  DriverLocationRepository? locationRepository,
  RouteRepository? routeRepository,
  WaybillRepository? waybillRepository,
  DriverSessionController? sessionController,
  ActiveRideRepository? activeRideRepository,
  DispatchRepository? dispatchRepository,
  DriverRealtime? realtime,
}) {
  final saved = start == TripScreenStart.saved;
  // As before: only a saved trip is checked (a trip just taken carries
  // the offer's own positions).
  if (saved && !ride.hasVerifiedEndpoints) {
    throw StateError(
      'Saved trip requires verified pickup and drop-off coordinates',
    );
  }
  final pickup = ride.pickupAddress ?? tr.addressUnavailable;
  return AcceptRide(
    key: key,
    offerId: offerId,
    tripId: ride.tripId,
    riderName: ride.riderName ?? tr.riderDataUnavailable,
    riderRating: ride.riderRating,
    riderTrips: ride.riderTrips ?? 0,
    guestName: ride.guestName,
    fare: ride.fare ?? '—',
    paidByCash: ride.paidByCash,
    paymentMethod: ride.paymentMethod,
    cashToCollect: ride.cashToCollect,
    riderFare: ride.riderFare,
    driverBonus: ride.driverBonus,
    pickupPay: ride.pickupPay,
    category: ride.category ?? 'Movera',
    matchedVia: ride.matchedVia ?? WaybillRecord.demoRadarSource,
    pickupAddress: pickup,
    pickupArea: ride.pickupArea ?? pickup.split(',').last.trim(),
    dropoffAddress: ride.dropoffAddress ?? tr.addressUnavailable,
    stopAddresses: ride.stopAddresses,
    stopPositions: ride.stopPoints.map((point) => point.toLatLng()).toList(),
    pickupPosition: LatLng(ride.pickupLat!, ride.pickupLng!),
    dropoffPosition: LatLng(ride.dropoffLat!, ride.dropoffLng!),
    locationRepository: locationRepository,
    routeRepository: routeRepository,
    waybillRepository: waybillRepository,
    sessionController: sessionController,
    activeRideRepository: activeRideRepository,
    dispatchRepository: dispatchRepository,
    realtime: realtime,
    initialStage: ride.stage,
    initialWaitSeconds: ride.waitSeconds ?? 0,
    restoredSnapshot: saved ? ride : null,
    destinationModeActive: ride.destinationModeActive,
    destinationAddress: ride.destinationAddress,
    destinationPosition: ride.destinationPoint?.toLatLng(),
    scheduledPickupAt: ride.scheduledPickupAt,
    scheduledRideId: ride.scheduledRideId,
    // A saved trip reads its badge from itself (restoredSnapshot.badgeTime),
    // as before; a trip just taken carries it in the ride.
    bookedTime: saved ? null : ride.bookedTime,
    pickupKm: ride.pickupKm,
    bags: ride.bags,
    justAccepted: saved ? justAccepted : true,
    bookedStart: bookedStart,
  );
}
