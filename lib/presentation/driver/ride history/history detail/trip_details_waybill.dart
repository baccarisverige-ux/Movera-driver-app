import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/route_change_sheet.dart';

/// v0.18.226 P1c (owner Q7: "Hämta fraktsedel" opens the SAME sheet as today,
/// filled from the server for that trip): the [WaybillRecord] of one past
/// RIDE. Every field means what today's home waybill shows for it (supervisor
/// R4); the "Movera commission" row shows the page's own Movera fee
/// (orchestrator 2026-12-16: never two fees for one trip). Null without a
/// pickup (no ride = no waybill).
WaybillRecord? tripDetailsWaybill(DriverTripDetails d) {
  final w = d.waybill;
  if (w == null || !d.pickedUp) return null;
  final s = d.summary;
  String? label(Money? m) =>
      m == null || m.minorUnits <= 0 ? null : m.formatted;
  return WaybillRecord(
    tripId: d.tripId,
    statusLabel: waybillStatusOf(d),
    issuedAt: w.issuedAt ?? d.acceptedAt ?? d.createdAt,
    // Today's home sheet: LiveTripMoney.driverPay = driverTotal (tip in it).
    fare:
        (s.driverTotal ?? s.earnings + (s.tip ?? _zero(s.earnings))).formatted,
    service: d.categoryText,
    riderName: d.riderFirstName ?? WaybillRecord.riderUnavailable,
    guestName: d.guestName,
    // The FULL address text (owner Q1), the stops before the drop-off as today.
    pickup: w.pickup,
    dropoff: waybillRouteLabel(w.dropoff, w.stops),
    source: waybillSourceOf(w.matchedVia),
    driverName: w.driverFirstName ?? WaybillRecord.unavailable,
    vehicle: w.vehicle ?? WaybillRecord.vehicleUnavailable,
    licensePlate: w.plate ?? WaybillRecord.plateUnavailable,
    // The sheet always shows this row (waybill_sheet.dart); today's sheet
    // has 4 there, so 4 when the server has no seats.
    passengerCapacity: w.seats ?? 4,
    paidByCash: d.paymentMethod == 'cash',
    paymentMethod: d.paymentMethod,
    riderFare: s.fare?.formatted,
    waitingFee: label(s.waiting),
    driverBonus: label(s.driverBonus),
    pickupPay: label(s.pickupPay),
    debtCollected: s.debtCollected,
    endedEarlyBy: d.endedEarly ? d.endedBy ?? 'driver' : null,
    moveraCommission: s.moveraCommission?.formatted,
  );
}

Money _zero(Money like) => Money(minorUnits: 0, currency: like.currency);

/// The stored status words of today's waybill (WaybillRecord.statusText).
String waybillStatusOf(DriverTripDetails d) => switch (d.status) {
  'completed' => WaybillRecord.completed,
  'cancelled_by_rider' => 'Cancelled by rider',
  'cancelled_by_driver' => 'Cancelled by driver',
  'cancelled_by_admin' || 'cancelled_by_system' => 'Cancelled by Movera',
  'no_show' => 'Rider no-show',
  _ => WaybillRecord.completed,
};

/// How the trip reached him, as today's sheet names it (R5): the claimed
/// offer's kind. A next trip shows "Exclusive offer", as today's next-trip
/// waybill (accept_ride_trip.dart _buildNextWaybill).
String waybillSourceOf(String? matchedVia) => switch (matchedVia) {
  'radar' => WaybillRecord.moveraRadarSource,
  'exclusive' || 'next_trip' => WaybillRecord.exclusiveOfferSource,
  'assigned' => WaybillRecord.assignedByMoveraSource,
  'reservation' => WaybillRecord.scheduledRideSource,
  _ => '',
};
