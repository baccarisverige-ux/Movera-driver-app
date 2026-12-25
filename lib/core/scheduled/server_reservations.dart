import 'package:movera/core/airport/airport_pickup_label.dart';
import 'package:movera/core/zones/zone_clock.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/guest_name.dart';

/// Contract v0.18.17 Book later (`contract.json#bookLater.driver`): one
/// booked ride of `GET /driver/reservations` (`DriverReservation`).
class ServerReservation {
  const ServerReservation({
    required this.tripId,
    required this.version,
    required this.scheduledAt,
    required this.categoryId,
    required this.rideType,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.pickup,
    required this.dropoff,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.earnings,
    required this.status,
    required this.mustBeOnlineAt,
    this.driverTotal,
    this.paysInCar = false,
    this.payInCarAmount,
    this.popup = false,
    this.changeAskUntil,
    this.previousAt,
    this.leaveAt,
    this.driveSeconds,
    this.riderFirstName = '',
    this.guestName,
    this.inPreferredArea = false,
    this.routePolyline,
    this.stops = 0,
  });

  /// `DriverReservation.stops`: how many stops there are, never where.
  final int stops;

  /// v0.18.179 (contract.json#reservationRouteLine): the trip's stored
  /// Google route; null when the server has none (or is older).
  final String? routePolyline;

  /// v0.18.172 (`contract.json#preferredAreas.order`): the pickup lies in
  /// one of the driver's preferred areas ("I ditt område"). The order of
  /// the list is the server's; the app never sorts by it.
  final bool inPreferredArea;

  /// v0.18.32 (contract.json#bookedRideSeen.leaveNowName): the rider's
  /// first name on his own accepted rides, for the leave-now popup.
  final String riderFirstName;

  /// v0.18.205 (`guestBooking.reservationGate`): the guest of a ride this
  /// driver holds (scope accepted only); null otherwise. [riderFirstName]
  /// stays the account holder.
  final String? guestName;

  /// Owner 2026-11-03 leave on time (v0.18.19): when to start towards the
  /// pickup, from the server's live road-route ETA; null until known.
  final DateTime? leaveAt;
  final int? driveSeconds;

  /// Owner BL-Q6: the rider changed this ride; answer "Keep it at the new
  /// time?" before [changeAskUntil]. [previousAt] is the old pickup time.
  final DateTime? changeAskUntil;
  final DateTime? previousAt;
  bool get asksToKeep => changeAskUntil != null;

  final String tripId;
  final int version;
  final DateTime scheduledAt;
  final String categoryId;
  final String rideType;
  final String pickupAddress;
  final String dropoffAddress;
  final GeoPoint pickup;
  final GeoPoint dropoff;
  final int distanceMeters;
  final int durationSeconds;

  /// The trip's earnings line (`DriverReservation.earnings`): without
  /// Movera's bonus and pickup pay. Kept, never shown (v0.18.96).
  final Money earnings;

  /// Contract v0.18.96 `DriverReservation.driverTotal` (BQ-M23, owner
  /// s06:1164 "only how much he get"): what the driver gets for this
  /// booked ride, from the server (earnings + pickup pay + Movera's
  /// bonus). Null from a server before v0.18.96 or when it does not parse.
  final Money? driverTotal;

  /// The one number the Booked rides list, its sheet, the ride-changed
  /// notice and "Keep it at the new time?" show: [driverTotal], else "—".
  /// Never [earnings], never worked out on the phone.
  String get driverPayLabel => driverTotal?.formatted ?? '—';

  /// Contract v0.18.254 (`cardPayments.renewalRefused.driverBookedRide`):
  /// the rider pays this ride in the car (`paymentMethod` cash), and the
  /// server's amount to take, never worked out on the phone; null when it
  /// was not sent. False from an older server.
  final bool paysInCar;
  final Money? payInCarAmount;

  final String status;
  final DateTime mustBeOnlineAt;
  final bool popup;

  bool get accepted => status == 'accepted';

  /// Throws [FormatException] when a required field is missing or wrong.
  factory ServerReservation.fromJson(Map<String, dynamic> json) {
    String text(String key) {
      final value = json[key];
      if (value is! String || value.isEmpty) {
        throw FormatException('DriverReservation.$key missing', value);
      }
      return value;
    }

    DateTime time(String key) =>
        DateTime.tryParse(text(key)) ??
        (throw FormatException('DriverReservation.$key not a time'));
    Map<String, dynamic> place(String key) {
      final value = json[key];
      if (value is! Map) throw FormatException('DriverReservation.$key');
      return Map<String, dynamic>.from(value);
    }

    GeoPoint point(Map<String, dynamic> p) => GeoPoint(
      (p['lat'] as num?)?.toDouble() ?? 0,
      (p['lng'] as num?)?.toDouble() ?? 0,
    );
    final earnings = json['earnings'];
    if (earnings is! Map) {
      throw const FormatException('DriverReservation.earnings missing');
    }
    Money? money(String key) {
      final value = json[key];
      if (value is! Map) return null;
      try {
        return Money.fromJson(Map<String, dynamic>.from(value));
      } on FormatException {
        return null;
      }
    }

    final paysInCar = json['paymentMethod'] == 'cash';
    final reservation = json['reservation'];
    final ask =
        json['changeAsk'] ??
        (reservation is Map ? reservation['changeAsk'] : null);
    final pickup = place('pickup');
    final dropoff = place('dropoff');
    return ServerReservation(
      tripId: text('tripId'),
      version: (json['version'] as num?)?.toInt() ?? 1,
      scheduledAt: time('scheduledAt'),
      categoryId: text('categoryId'),
      rideType: json['rideType'] is String
          ? json['rideType'] as String
          : 'normal',
      pickupAddress: withAirportLabel(
        pickup['address'] as String? ?? '',
        pickup,
      ),
      dropoffAddress: dropoff['address'] as String? ?? '',
      pickup: point(pickup),
      dropoff: point(dropoff),
      distanceMeters: (json['distanceMeters'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      earnings: Money.fromJson(Map<String, dynamic>.from(earnings)),
      driverTotal: money('driverTotal'),
      paysInCar: paysInCar,
      payInCarAmount: paysInCar ? money('payInCarAmount') : null,
      status: text('status'),
      mustBeOnlineAt: time('mustBeOnlineAt'),
      leaveAt: reservation is Map && reservation['leaveAt'] is String
          ? DateTime.tryParse(reservation['leaveAt'] as String)
          : null,
      driveSeconds: reservation is Map && reservation['driveSeconds'] is num
          ? (reservation['driveSeconds'] as num).toInt()
          : null,
      popup: json['popup'] == true,
      changeAskUntil: ask is Map ? DateTime.tryParse('${ask['until']}') : null,
      previousAt: ask is Map ? DateTime.tryParse('${ask['previousAt']}') : null,
      riderFirstName: json['riderFirstName'] is String
          ? (json['riderFirstName'] as String).trim()
          : '',
      guestName: guestNameOf(json['guestName']),
      inPreferredArea: json['inPreferredArea'] == true,
      routePolyline:
          json['routePolyline'] is String &&
              (json['routePolyline'] as String).isNotEmpty
          ? json['routePolyline'] as String
          : null,
      stops: json['stops'] is num ? (json['stops'] as num).toInt() : 0,
    );
  }

  /// "07:40" on the zone's clock, never the phone's (Job 3 / L18).
  static String clockOf(DateTime at) => zoneClock(at);

  /// The Scheduled rides list's card for this ride. [dayWord] names the
  /// pickup day ("Today", "Tomorrow", or the date) in the app language.
  /// [onHome]: for the pop-up on Home, which also says cash and the number
  /// of stops.
  ReservationRequestPreview toPreview({
    bool onHome = false,
    required String Function(DateTime at) dayWord,
    required String Function(String time) pickupLabel,
  }) {
    final time = clockOf(scheduledAt);
    return ReservationRequestPreview(
      category: CategoryCatalog.labelOf(categoryId),
      fare: earnings.formatted,
      earnings: earnings.formatted,
      driverTotal: driverPayLabel,
      pickupLabel: pickupLabel(time),
      pickupAddress: pickupAddress,
      dropoffAddress: dropoffAddress,
      pickupTime: time,
      pickupDay: dayWord(scheduledAt),
      tripMinutes: (durationSeconds / 60).round(),
      tripKm: (distanceMeters / 100).round() / 10,
      pickup: pickup,
      dropoff: dropoff,
      id: tripId,
      currency: earnings.currency,
      scheduledAt: scheduledAt.toLocal(),
      riderName: riderFirstName,
      guestName: guestName,
      routePolyline: routePolyline,
      // Fable round 4: the server's road time to leave (SmartGap.leaveAt).
      leaveAt: leaveAt?.toLocal(),
      driveSeconds: driveSeconds,
      paidByCash: onHome && paysInCar,
      cashToCollect: onHome ? payInCarAmount?.formatted : null,
      stopCount: onHome ? stops : 0,
    );
  }
}

/// `GET /driver/reservations?scope=open` and `?scope=accepted`, parsed.
/// A row that does not parse is left out (never a crash).
class ServerReservations {
  const ServerReservations({
    required this.open,
    required this.accepted,
    this.lateCancels,
    this.pausedUntil,
  });

  final List<ServerReservation> open;
  final List<ServerReservation> accepted;

  /// v0.18.292 (`contract.json#bookLater.driver.latePause`): his late cancels
  /// in the period; null while the setting is off (or an older server).
  final int? lateCancels;

  /// v0.18.292: too many late cancels: when he can take booked rides again.
  /// Null when no pause runs.
  final DateTime? pausedUntil;

  static int? lateCancelsOf(Map<String, dynamic> page) =>
      page['lateCancels'] is num ? (page['lateCancels'] as num).toInt() : null;

  static DateTime? pausedUntilOf(Map<String, dynamic> page) =>
      page['pausedUntil'] is String
      ? DateTime.tryParse(page['pausedUntil'] as String)
      : null;

  static List<ServerReservation> parsePage(Object? page) {
    final items = page is Map ? page['items'] : null;
    final out = <ServerReservation>[];
    if (items is List) {
      for (final item in items) {
        if (item is! Map) continue;
        try {
          out.add(ServerReservation.fromJson(Map<String, dynamic>.from(item)));
        } on FormatException {
          continue;
        }
      }
    }
    return out;
  }
}

/// Contract v0.18.17 `bookLater.errors`: why an Accept or Start was refused.
enum ReservationRefusal {
  changed,
  taken,
  inDispatch,
  clash,
  notOpen,
  off,
  paused,
  tooEarly,
  notOnline,
  onTrip,
  network,
  other,
}

ReservationRefusal reservationRefusalOf(int status, Object? body) {
  final reason = body is Map ? body['reason'] : null;
  switch (reason) {
    case 'reservation_taken':
      return ReservationRefusal.taken;
    case 'reservation_in_dispatch':
      return ReservationRefusal.inDispatch;
    case 'reservation_clash':
      return ReservationRefusal.clash;
    case 'reservation_not_open':
      return ReservationRefusal.notOpen;
    case 'reservations_off':
      return ReservationRefusal.off;
    case 'reservations_paused':
      return ReservationRefusal.paused;
    case 'reservation_too_early':
      return ReservationRefusal.tooEarly;
    case 'driver_not_available':
      return ReservationRefusal.notOnline;
    case 'driver_on_trip':
      return ReservationRefusal.onTrip;
  }
  return status == 404 ? ReservationRefusal.notOpen : ReservationRefusal.other;
}

/// The code sent when the driver gives a booked ride back: the reason he
/// picked when it is a contract scheduled code, else `scheduled_other`.
String giveBackReasonCode(String? picked) {
  const scheduled = {
    'scheduled_cannot_make_time',
    'scheduled_vehicle_issue',
    'scheduled_personal_emergency',
    'scheduled_pickup_too_far',
    'scheduled_trip_details',
    'scheduled_other',
  };
  return picked != null && scheduled.contains(picked)
      ? picked
      : 'scheduled_other';
}
