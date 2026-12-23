import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/money/money.dart';

/// Contract v0.18.226 `DriverTripDetails` (contract.json#driverTripDetails,
/// owner 2026-12-16): one past trip's Trip details page and its waybill, from
/// `GET /driver/trips/{tripId}/details`. The places are already masked by the
/// server (street without number + town, point to 3 decimals); only the
/// [waybill] part carries the full address text.
class DriverTripDetails {
  const DriverTripDetails({
    required this.tripId,
    required this.status,
    required this.kind,
    required this.booked,
    required this.categoryId,
    required this.createdAt,
    required this.pickedUp,
    required this.pickup,
    required this.dropoff,
    required this.stops,
    required this.paymentMethod,
    required this.cardNoCollect,
    required this.summary,
    this.acceptedAt,
    this.pickedUpAt,
    this.endedAt,
    this.durationSeconds,
    this.distanceMeters,
    this.endedEarly = false,
    this.endedBy,
    this.callOpenUntil,
    this.rideCheck,
    this.riderFirstName,
    this.guestName,
    this.waybill,
  });

  final String tripId;
  final String status;
  final String kind;
  final bool booked;
  final String categoryId;
  final DateTime createdAt;
  final DateTime? acceptedAt;

  /// The pickup happened (a ride): waybill, ride check, normal layout.
  final bool pickedUp;
  final DateTime? pickedUpAt;
  final DateTime? endedAt;
  final int? durationSeconds;
  final int? distanceMeters;
  final bool endedEarly;
  final String? endedBy;
  final DateTime? callOpenUntil;
  final TripRideCheckInfo? rideCheck;
  final TripDetailsPlace pickup;
  final TripDetailsPlace dropoff;
  final List<TripDetailsPlace> stops;
  final String? riderFirstName;
  final String? guestName;
  final String paymentMethod;
  final bool cardNoCollect;
  final TripDetailsSummary summary;
  final TripDetailsWaybill? waybill;

  /// The category's name in the driver's language ("Comfort").
  String get categoryText =>
      categoryNameText(CategoryCatalog.labelOf(categoryId));

  /// The time the header and the pickup row show: the pickup, else the
  /// accept, else the booking.
  DateTime get startTime => pickedUpAt ?? acceptedAt ?? createdAt;

  /// A trip that ended with a cancel or a no-show (any actor).
  bool get cancelledOrNoShow => status != 'completed';

  static DateTime? _time(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;

  static DriverTripDetails? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final created = _time(json['createdAt']);
    final summary = TripDetailsSummary.tryParse(json['summary']);
    final pickup = TripDetailsPlace.tryParse(json['pickup']);
    final dropoff = TripDetailsPlace.tryParse(json['dropoff']);
    if (json['tripId'] is! String ||
        json['status'] is! String ||
        created == null ||
        summary == null ||
        pickup == null ||
        dropoff == null) {
      return null;
    }
    final end = json['end'];
    final stops = json['stops'];
    return DriverTripDetails(
      tripId: json['tripId'] as String,
      status: json['status'] as String,
      kind: '${json['kind'] ?? 'live'}',
      booked: json['booked'] == true,
      categoryId: '${json['categoryId'] ?? ''}',
      createdAt: created,
      acceptedAt: _time(json['acceptedAt']),
      pickedUp: json['pickedUp'] == true,
      pickedUpAt: _time(json['pickedUpAt']),
      endedAt: _time(json['endedAt']),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      distanceMeters: (json['distanceMeters'] as num?)?.toInt(),
      endedEarly: end is Map && end['endedEarly'] == true,
      endedBy: end is Map ? end['endedBy'] as String? : null,
      callOpenUntil: _time(json['callOpenUntil']),
      rideCheck: TripRideCheckInfo.tryParse(json['rideCheck']),
      pickup: pickup,
      dropoff: dropoff,
      stops: [
        if (stops is List)
          for (final s in stops)
            if (TripDetailsPlace.tryParse(s) case final p?) p,
      ],
      riderFirstName: json['riderFirstName'] as String?,
      guestName: json['guestName'] as String?,
      paymentMethod: '${json['paymentMethod'] ?? ''}',
      cardNoCollect: json['cardNoCollect'] == true,
      summary: summary,
      waybill: TripDetailsWaybill.tryParse(json['waybill']),
    );
  }
}

/// A masked place of the history page (address text + rounded point).
class TripDetailsPlace {
  const TripDetailsPlace({required this.address, this.point});

  final String address;
  final GeoPoint? point;

  static TripDetailsPlace? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final lat = raw['lat'], lng = raw['lng'];
    return TripDetailsPlace(
      address: '${raw['address'] ?? ''}'.trim(),
      point: lat is num && lng is num
          ? GeoPoint(lat.toDouble(), lng.toDouble())
          : null,
    );
  }
}

/// The server's ride check of the trip (TripProjection.rideCheck).
class TripRideCheckInfo {
  const TripRideCheckInfo({
    required this.trigger,
    required this.askedAt,
    this.driverAnswer,
  });

  final String trigger;
  final DateTime askedAt;
  final String? driverAnswer;

  static TripRideCheckInfo? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final at = DriverTripDetails._time(raw['askedAt']);
    final trigger = raw['trigger'];
    if (at == null || trigger is! String) return null;
    final answers = raw['answers'];
    return TripRideCheckInfo(
      trigger: trigger,
      askedAt: at,
      driverAnswer: answers is Map ? answers['driver'] as String? : null,
    );
  }
}

/// `DriverTripDetailsSummary`: the server's own money numbers.
class TripDetailsSummary {
  const TripDetailsSummary({
    required this.earnings,
    this.driverTotal,
    this.passengerPaid,
    this.moveraCommission,
    this.cancelFee,
    this.fare,
    this.base,
    this.longerRide,
    this.extras,
    this.tip,
    this.pickupPay,
    this.driverBonus,
    this.waiting,
    this.debtCollected,
    this.refunded,
    this.cashCollected,
    this.owedToMovera,
  });

  /// "Dina intäkter": his earnings, the tip excluded.
  final Money earnings;
  final Money? driverTotal;
  final Money? passengerPaid;
  final Money? moveraCommission;
  final Money? cancelFee;
  final Money? fare;
  final Money? base;

  /// Contract longRide.driverLine: the line `delay`, a part of [base].
  final Money? longerRide;
  final Money? extras;
  final Money? tip;
  final Money? pickupPay;
  final Money? driverBonus;
  final Money? waiting;
  final Money? debtCollected;

  /// Given back to the rider: [passengerPaid] is already less this.
  final Money? refunded;
  final Money? cashCollected;
  final Money? owedToMovera;

  /// The rider paid all of it in the car: [cashCollected] holds what was
  /// paid for the ride, before a refund, with an old fee and the tip. False
  /// when a part came from the rider's credit.
  bool get allInCash {
    final (paid, cash) = (passengerPaid, cashCollected);
    if (paid == null || cash == null) return false;
    final due = [paid, refunded, debtCollected, tip].nonNulls;
    return cash.minorUnits >= due.fold(0, (sum, m) => sum + m.minorUnits);
  }

  static Money? _money(Object? v) {
    if (v is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(v));
    } on FormatException {
      return null;
    }
  }

  static TripDetailsSummary? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final earnings = _money(raw['earnings']);
    if (earnings == null) return null;
    return TripDetailsSummary(
      earnings: earnings,
      driverTotal: _money(raw['driverTotal']),
      passengerPaid: _money(raw['passengerPaid']),
      moveraCommission: _money(raw['moveraCommission']),
      cancelFee: _money(raw['cancelFee']),
      fare: _money(raw['fare']),
      base: _money(raw['base']),
      longerRide: LiveTripMoney.longerRideOf(raw['lines'], earnings.currency),
      extras: _money(raw['extras']),
      tip: _money(raw['tip']),
      pickupPay: _money(raw['pickupPay']),
      driverBonus: _money(raw['driverBonus']),
      waiting: _money(raw['waiting']),
      debtCollected: _money(raw['debtCollected']),
      refunded: _money(raw['refunded']),
      cashCollected: _money(raw['cashCollected']),
      owedToMovera: _money(raw['owedToMovera']),
    );
  }
}

/// `DriverTripWaybill`: present only when the pickup happened.
class TripDetailsWaybill {
  const TripDetailsWaybill({
    required this.pickup,
    required this.dropoff,
    required this.stops,
    this.issuedAt,
    this.driverFirstName,
    this.plate,
    this.vehicle,
    this.seats,
    this.matchedVia,
  });

  /// The FULL address text (owner Q1: the waybill keeps it).
  final String pickup;
  final String dropoff;
  final List<String> stops;
  final DateTime? issuedAt;
  final String? driverFirstName;
  final String? plate;
  final String? vehicle;
  final int? seats;
  final String? matchedVia;

  static TripDetailsWaybill? tryParse(Object? raw) {
    if (raw is! Map) return null;
    String address(Object? p) => p is Map ? '${p['address'] ?? ''}' : '';
    final car = raw['vehicle'];
    final stops = raw['stops'];
    final make = car is Map ? '${car['make'] ?? ''}'.trim() : '';
    final model = car is Map ? '${car['model'] ?? ''}'.trim() : '';
    final name = [make, model].where((s) => s.isNotEmpty).join(' ');
    return TripDetailsWaybill(
      pickup: address(raw['pickup']),
      dropoff: address(raw['dropoff']),
      stops: [
        if (stops is List)
          for (final s in stops) address(s),
      ],
      issuedAt: DriverTripDetails._time(raw['issuedAt']),
      driverFirstName: raw['driverFirstName'] as String?,
      plate: car is Map ? car['plate'] as String? : null,
      vehicle: name.isEmpty ? null : name,
      seats: (raw['seats'] as num?)?.toInt(),
      matchedVia: raw['matchedVia'] as String?,
    );
  }
}

/// What the Trip details read gave.
sealed class TripDetailsResult {
  const TripDetailsResult();
}

/// The server's page data.
class TripDetailsLoaded extends TripDetailsResult {
  const TripDetailsLoaded(this.details);
  final DriverTripDetails details;
}

/// An older server (404) or the demo build: today's page.
class TripDetailsUseLegacy extends TripDetailsResult {
  const TripDetailsUseLegacy();
}

/// Offline, a timeout or a server error: a retry, never the exact places.
class TripDetailsFailed extends TripDetailsResult {
  const TripDetailsFailed();
}

/// `GET /api/v1/driver/trips/{tripId}/details` with the live API.
Future<TripDetailsResult> loadDriverTripDetails(String tripId) async {
  final api = LiveDriverServices.instance?.api;
  if (api == null) return const TripDetailsUseLegacy();
  try {
    final body = await api.get(
      '/api/v1/driver/trips/${Uri.encodeComponent(tripId)}/details',
    );
    final details = DriverTripDetails.tryParse(body);
    return details == null
        ? const TripDetailsFailed()
        : TripDetailsLoaded(details);
  } on ApiError catch (error) {
    // An older server has no such route: today's page.
    return error.statusCode == 404 && error.reason != 'trip_not_found'
        ? const TripDetailsUseLegacy()
        : const TripDetailsFailed();
  } catch (_) {
    return const TripDetailsFailed();
  }
}
