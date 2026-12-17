import 'package:movera/core/airport/airport_pickup_label.dart';

import 'dart:math' as math;

import 'package:movera/core/payments/card_method.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/guest_name.dart';
import 'package:movera/core/ride/trip_live_details.dart';

/// D-3 (audit Phase 5): the server's own trip for this driver.
///
/// A driver who signs in on a new browser (or after clearing site data)
/// has no saved trip on the device, but the server may still hold one
/// (`Driver.activeTripId` on `GET /driver/profile`). Home asks here when
/// the device has nothing, so the trip opens instead of "searching".
class LiveActiveTrip {
  LiveActiveTrip({required ApiClient api}) : _api = api;

  final ApiClient _api;

  static const profilePath = '/api/v1/driver/profile';
  static const tripsPath = '/api/v1/trips';

  /// The trip the server holds for this driver, as a restorable snapshot;
  /// null when there is none, it is not a stage the trip screen runs, or
  /// the server could not be asked (the app then stays as before).
  ///
  /// G27: [activeTripId] reads `Driver.activeTripId` through the app's
  /// shared profile read (Home: `DriverAccountSession.refresh`, which
  /// shares a read already out), so a back press does not read the
  /// profile twice; without it the profile is read here.
  Future<({PersistedActiveRide ride, Map<String, dynamic> projection})?> fetch({
    Future<String?> Function()? activeTripId,
  }) async => (await fetchChecked(activeTripId: activeTripId)).found;

  /// [fetch] with this read's own result: [failed] true when the server
  /// could not be asked (review: a shared flag could be hidden by an
  /// overlapping read).
  Future<
    ({
      ({PersistedActiveRide ride, Map<String, dynamic> projection})? found,
      bool failed,
    })
  >
  fetchChecked({Future<String?> Function()? activeTripId}) async {
    lastReadFailed = false;
    try {
      final Object? id = activeTripId != null
          ? await activeTripId()
          : (await _api.get(profilePath))['activeTripId'];
      if (id is! String || id.trim().isEmpty) {
        PaidInApp.active(null);
        return (found: null, failed: false);
      }
      final trip = await _api.get('$tripsPath/${Uri.encodeComponent(id)}');
      final ride = snapshotOf(trip);
      // v0.18.229 (appPaymentMethods.viewers.driver): the words of the trip island.
      PaidInApp.note(id, trip);
      PaidInApp.active(ride == null ? null : id);
      return (
        found: ride == null ? null : (ride: ride, projection: trip),
        failed: false,
      );
    } catch (error) {
      DriverLog.warn('active trip not read: $error', name: 'live');
      lastReadFailed = true;
      return (found: null, failed: true);
    }
  }

  /// v0.18.154 P16c review S-D1: the last [fetch] could not ask the server
  /// (null then means "not known", not "no trip").
  bool lastReadFailed = false;

  /// The trip screen's stage for a server `TripStatus`; null when the
  /// screen has no such stage (searching, over…).
  static ActiveRideStage? stageOf(Object? status) => switch (status) {
    'accepted' || 'driver_to_pickup' => ActiveRideStage.headingToPickup,
    'arrived' => ActiveRideStage.waitingForRider,
    'rider_onboard' ||
    'in_trip' ||
    'approaching_dropoff' => ActiveRideStage.onTrip,
    _ => null,
  };

  /// A `TripProjection` as the snapshot the trip screen restores from.
  /// Null when a stage or a coordinate is missing.
  static PersistedActiveRide? snapshotOf(Map<String, dynamic> trip) {
    final id = trip['tripId'];
    final stage = stageOf(trip['status']);
    if (id is! String || id.isEmpty || stage == null) return null;
    final pickup = _place(trip['pickup']);
    final dropoff = _place(trip['dropoff']);
    if (pickup == null || dropoff == null) return null;
    final stops = [
      if (trip['stops'] is List)
        for (final stop in trip['stops'] as List) ?_place(stop),
    ];
    final riderFare = _money(trip['fare']);
    final bonus = _money(trip['driverBonus']);
    // BQ-F1b: the server's own pickup pay line, for the waybill.
    final pickupPay = _money(trip['pickupPay']);
    // Contract v0.18.89 §90 (supervisor M1, Rules
    // audits/impact/pd2-pf-supervisor.md): "You get" is the server's
    // `driverTotal` and the cash is its `cashToCollect` (a wallet part is
    // already off it); without them none ("—"), never summed on the phone.
    final pay = _money(trip['driverTotal']);
    final cashDue = _money(trip['cashToCollect']);
    final cash = trip['paymentMethod'] == 'cash';
    final category = trip['categoryId'];
    // Contract v0.18.7 (Q1): the rider's first name and rating as the
    // server sends them to the driver; "Rider" when it has no name.
    final rider = trip['rider'];
    final riderName = rider is Map ? rider['firstName'] : null;
    final riderRating = rider is Map ? rider['rating'] : null;
    final accepted = trip['acceptedAt'];
    // Contract `Waiting.arrivedAt`: the wait at the pickup counts from it.
    final waiting = trip['waiting'];
    final arrived = waiting is Map ? waiting['arrivedAt'] : null;
    final arrivedAt = arrived is String
        ? DateTime.tryParse(arrived)?.toLocal()
        : null;
    // S6 I-5: a booked ride (kind scheduled) keeps its pickup time and
    // its booking id (the trip's): the booked badge and the late-ETA watch.
    final scheduledAt =
        trip['kind'] == 'scheduled' && trip['scheduledAt'] is String
        ? DateTime.tryParse(trip['scheduledAt'] as String)
        : null;
    return PersistedActiveRide(
      tripId: id,
      stage: stage,
      acceptedAt: accepted is String
          ? DateTime.tryParse(accepted)?.toLocal()
          : null,
      arrivedAt: arrivedAt,
      // The trip screen's waiting clock restores from these seconds.
      // v0.18.93 (contract.json#autoArrive): the server's clock, without
      // the stopped time and standing still while the driver is away.
      waitSeconds: stage == ActiveRideStage.waitingForRider && arrivedAt != null
          ? TripWaitingNow.tryParse(
                  waiting,
                )?.waitingClockAt(DateTime.now().toUtc()) ??
                math.max(0, DateTime.now().difference(arrivedAt).inSeconds)
          : null,
      riderName: riderName is String && riderName.trim().isNotEmpty
          ? riderName.trim()
          : null,
      // v0.18.205: the guest the driver picks up (riderName stays the
      // account holder).
      guestName: guestNameOf(trip['guestName']),
      riderRating:
          riderRating is num &&
              riderRating.isFinite &&
              riderRating >= 0 &&
              riderRating <= 5
          ? riderRating.toDouble()
          : null,
      fare: pay?.formatted,
      paidByCash: cash,
      paymentMethod: wirePaymentMethod(trip['paymentMethod']),
      cashToCollect: cash ? cashDue?.formatted : null,
      riderFare: riderFare?.formatted,
      driverBonus: bonus,
      pickupPay: pickupPay != null && pickupPay.minorUnits > 0
          ? pickupPay
          : null,
      category: category is String ? CategoryCatalog.labelOf(category) : null,
      pickupAddress: pickup.address,
      dropoffAddress: dropoff.address,
      stopAddresses: [for (final stop in stops) stop.address ?? ''],
      stopPoints: [for (final stop in stops) stop.point],
      pickupLat: pickup.point.latitude,
      pickupLng: pickup.point.longitude,
      dropoffLat: dropoff.point.latitude,
      dropoffLng: dropoff.point.longitude,
      scheduledPickupAt: scheduledAt,
      scheduledRideId: scheduledAt == null ? null : id,
    );
  }

  static ({GeoPoint point, String? address})? _place(Object? value) {
    if (value is! Map) return null;
    final lat = value['lat'];
    final lng = value['lng'];
    if (!validCoordinate(lat, latitude: true) ||
        !validCoordinate(lng, latitude: false)) {
      return null;
    }
    final raw = value['address'];
    final address = raw is String && raw.trim().isNotEmpty
        ? withAirportLabel(raw.trim(), value)
        : raw;
    return (
      point: GeoPoint((lat as num).toDouble(), (lng as num).toDouble()),
      address: address is String && address.trim().isNotEmpty
          ? address.trim()
          : null,
    );
  }

  static Money? _money(Object? value) {
    if (value is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(value));
    } on FormatException {
      return null;
    }
  }
}
