import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/money/money.dart';

class WaybillRecord {
  const WaybillRecord({
    required this.tripId,
    required this.statusLabel,
    required this.issuedAt,
    required this.fare,
    required this.service,
    required this.riderName,
    this.guestName,
    required this.pickup,
    required this.dropoff,
    required this.source,
    required this.driverName,
    required this.vehicle,
    required this.licensePlate,
    required this.passengerCapacity,
    this.waitingFee,
    this.longerRide,
    this.driverBonus,
    this.pickupPay,
    this.paidByCash = false,
    this.paymentMethod,
    this.riderFare,
    this.earningsBreakdown = const [],
    this.tip,
    this.debtCollected,
    this.endedEarlyBy,
    this.commission,
    this.moveraKeepsNow,
    this.moveraCommission,
    this.cashRide,
    this.cashEarlierFee,
  });

  final String tripId;
  final String statusLabel;
  final DateTime issuedAt;

  /// The driver's own money for the trip, e.g. "128,40 kr": after Movera's
  /// commission, with the pickup pay, the bonus and the waiting fee in it
  /// (owner decision 2026-10-26). Never the rider's fare.
  final String fare;
  final String service;
  final String riderName;

  /// v0.18.205 (`guestBooking`): the guest the driver picked up; the
  /// waybill sheet shows only the account holder ([riderName]; owner
  /// 2026-12-06); this field feeds the journal and History. Null for a ride for the account holder.
  final String? guestName;
  final String pickup;
  final String dropoff;
  final String source;
  final String driverName;
  final String vehicle;
  final String licensePlate;
  final int passengerCapacity;

  /// The driver's waiting fee in [fare] (Q42/Q43), e.g. "3,68 kr"; null
  /// when the trip had none.
  final String? waitingFee;

  /// Plan job 21 (contract.json#longRide.price.line): the part of [riderFare]
  /// above the agreed price, for a longer ride the rider accepted; null for
  /// none. As the server sent it; Ride completed shows it.
  final Money? longerRide;

  /// Movera's bonus in [fare] (Q16/Q18), e.g. "40 kr"; null without one.
  /// Live (BQ-F1b, owner R2): the server's `driverBonus` as it is, never
  /// with the pickup pay added on the phone.
  final String? driverBonus;

  /// BQ-F1b (owner s06:1164, "all details in waybill"): the server's
  /// pickup pay in [fare] (`Offer.pickupPay`, `TripProjection.pickupPay`),
  /// e.g. "13,95 kr"; null without one (and on a demo trip, whose pickup
  /// pay is in [driverBonus]).
  final String? pickupPay;

  /// The rider pays the driver in the car; otherwise in the app.
  final bool paidByCash;

  /// Contract v0.18.223 `cardPayments.driverApp`: the server's wire
  /// paymentMethod (`card`, `apple_pay`, `google_pay`, `cash`, …); the
  /// receipt names a card method. Null when not known.
  final String? paymentMethod;

  /// What the rider pays for the trip, e.g. "184,00 kr" (owner N11, live
  /// test 2026-10-26): on the waybill only, next to the driver's own
  /// [fare]; nowhere else does the driver see it. After a live finish it
  /// is the server's final fare. Null when not known (older saves, a
  /// sample trip).
  final String? riderFare;

  /// v0.18.10 (owner G8 Q3): the lines of [fare] ("Din andel"): trip,
  /// pickup pay, bonus, tip, Movera's changes. Empty from an older server.
  final List<EarningsLine> earningsBreakdown;

  /// The rider's tip (in [fare], outside [riderFare]); null for none.
  final TripTipInfo? tip;

  /// An earlier unpaid fee in [riderFare] that goes to that trip, not to
  /// Movera's commission; null for none.
  final Money? debtCollected;

  /// Owner 2026-11-21 14:40 (3), v0.18.140 M3: the server's split of the
  /// cash to collect when it holds the rider's earlier unpaid fee
  /// (`CompletePreview.cashDueRide` / `cashDueOutstandingFee`): "Resa"
  /// and "Tidigare avgift (till Movera)", shown on the waybill only (the
  /// collect sheet shows the one total). Both or none; never worked out
  /// on the phone.
  final Money? cashRide;
  final Money? cashEarlierFee;

  /// `rider | driver` when the trip ended before the drop-off; null when
  /// it did not.
  final String? endedEarlyBy;

  /// G32 (owner 2026-11-12, "all details in waybill"): Movera's commission
  /// as the server sent it (`TripProjection.commission`), e.g. "28,20 kr";
  /// null when not known. The waybill shows [commissionText].
  final String? commission;

  /// Contract v0.18.87 `moneyBase.commissionRow`: what Movera keeps NOW on
  /// the trip as the server sent it (`TripProjection.moveraKeepsNow`), e.g.
  /// "35,00 kr"; null when the server did not send it.
  final String? moveraKeepsNow;

  /// v0.18.226 P1c (TripProjection.moveraCommission, owner 2026-12-16 "one
  /// Movera fee everywhere"): Movera's real commission on the ride (never
  /// negative), e.g. "20,00 kr"; null from an older server (then the row
  /// shows [moveraKeepsNow] exactly as before).
  final String? moveraCommission;

  /// The row is Movera's real commission ([moveraCommission]): printed as a
  /// minus ("−20,00 kr", 0 without a sign).
  bool get commissionIsReal => moveraCommission != null;

  /// The "Movera commission" row (waybill, Ride completed): the server's
  /// [moveraKeepsNow] only (owner 2026-11-13 "Movera commission is how much
  /// movera keep"). Never the stored [commission] (what Movera kept at the
  /// paid end, higher after a later admin bonus) and never worked out on
  /// the phone (supervisor G32); null, so no row, without it. Negative when
  /// Movera pays more than its part: "−5,00 kr".
  /// v0.18.226: [moveraCommission] when the server sent it.
  String? get commissionText => moveraCommission ?? moveraKeepsNow;

  /// Stored values of [statusLabel] and [source]. They stay in English in
  /// storage; the screens show them in the driver's language.
  static const String currentTrip = 'Current trip';
  static const String nextTripSecured = 'Next trip secured';
  static const String completed = 'Completed';

  /// Owner 2026-11-26: a last trip read back after a restart (phone copy
  /// or `GET /driver/trips`): only its amount, for Home's island. No
  /// waybill is opened for it.
  static const String restoredSource = 'restored_last_trip';

  bool get restoredAmountOnly => source == restoredSource;
  static const String exclusiveOfferSource = 'Exclusive offer';
  static const String localDemoSource = 'Local demo';
  static const String demoRadarSource = 'Demo Radar';

  /// How Home matched a trip (driver-u130). These are the trip's
  /// `matchedVia` key as well: the waiting rules read them, so they must
  /// not change with the driver's language.
  static const String exclusiveReservationSource = 'Exclusive reservation';
  static const String scheduledRideSource = 'Scheduled ride';
  static const String assignedByMoveraSource = 'Assigned by Movera';

  /// An admin direct assign of a reservation: shown as "Assigned by
  /// Movera"; its key names a reservation, so it gets the scheduled
  /// waiting rules.
  static const String assignedReservationSource =
      'Reservation assigned by Movera';
  static const String moveraRadarSource = 'Movera Radar';

  /// Stored stand-ins for a name, vehicle or plate the app does not know,
  /// and the brand driver name (driver-u69). Like [statusLabel], they stay
  /// in English in storage and in the alert to Movera; the screens show
  /// them in the driver's language.
  static const String moveraDriverName = 'Movera Driver';
  static const String demoDriverName = 'Demo driver — identity unavailable';
  static const String riderUnavailable = 'Rider data unavailable';
  static const String vehicleUnavailable = 'Vehicle data unavailable';
  static const String plateUnavailable = 'Plate unavailable';

  /// What a replayed completion journal stores for the driver, vehicle
  /// and plate it does not have.
  static const String unavailable = 'Unavailable';

  /// [riderName] in the driver's language.
  String get riderNameText =>
      riderName == riderUnavailable ? tr.riderDataUnavailable : riderName;

  /// [driverName] in the driver's language.
  String get driverNameText => switch (driverName) {
    moveraDriverName => tr.moveraDriver,
    demoDriverName => tr.demoDriverIdentityUnavailable,
    unavailable => tr.unavailable,
    _ => driverName,
  };

  /// [vehicle] in the driver's language.
  String get vehicleText => switch (vehicle) {
    vehicleUnavailable => tr.vehicleDataUnavailable,
    unavailable => tr.unavailable,
    _ => vehicle,
  };

  /// [licensePlate] in the driver's language.
  String get licensePlateText => switch (licensePlate) {
    plateUnavailable => tr.plateUnavailable,
    unavailable => tr.unavailable,
    _ => licensePlate,
  };

  /// [statusLabel] in the driver's language ("Course en cours").
  String get statusText => switch (statusLabel) {
    currentTrip => tr.currentTrip,
    nextTripSecured => tr.nextTripSecured,
    completed => tr.completed,
    'Cancelled by rider' => tr.cancelledByRider,
    'Cancelled by driver' => tr.cancelledByDriver,
    'Cancelled by Movera' => tr.cancelledByMovera,
    'Cancelled by driver · reassigned' => tr.cancelledByDriver,
    'Rider no-show' => tr.riderDidNotArrive,
    'Expired' => tr.tripExpired,
    'Failed' => tr.tripFailed,
    _ => statusLabel,
  };

  /// [source] in the driver's language; names such as "Movera Radar" stay.
  String get sourceText => switch (source) {
    exclusiveOfferSource => tr.exclusiveOffer,
    localDemoSource => tr.waybillLocalDemo,
    // Live G8: a live trip restored without its source fell back to the
    // demo name ("Movera · Demoradar" on live); live trips come from
    // Movera Radar, the demo name is for the demo build only.
    demoRadarSource when LiveDriverServices.active => tr.moveraRadar,
    demoRadarSource => tr.waybillDemoRadar,
    exclusiveReservationSource => tr.exclusiveReservation,
    scheduledRideSource => tr.scheduledRide,
    assignedByMoveraSource || assignedReservationSource => tr.assignedByMovera,
    moveraRadarSource => tr.moveraRadar,
    _ => source,
  };

  /// [bonus] as the earnings label, e.g. "40 kr"; null for none.
  static String? bonusLabel(Money? bonus) =>
      bonus == null || bonus.minorUnits <= 0 ? null : bonus.formattedShort;

  /// BQ-F1b: this record with the server's own bonus and pickup pay lines
  /// (a live trip's projection: `driverBonus`, `pickupPay`); a line the
  /// server did not send is dropped, never kept from the accept.
  WaybillRecord withServerLines({Money? driverBonus, Money? pickupPay}) =>
      _with(
        driverBonus: bonusLabel(driverBonus),
        pickupPay: bonusLabel(pickupPay),
      );

  WaybillRecord copyWith({
    String? fare,
    String? waitingFee,
    bool clearWaitingFee = false,
    Money? longerRide,
    String? statusLabel,
    DateTime? issuedAt,
    String? vehicle,
    String? licensePlate,
    bool? paidByCash,
    String? paymentMethod,
    String? riderFare,
    String? driverName,
    String? pickup,
    String? dropoff,
    List<EarningsLine>? earningsBreakdown,
    TripTipInfo? tip,
    Money? debtCollected,
    String? endedEarlyBy,
    bool clearTip = false,
    bool clearDebtCollected = false,
    bool clearEndedEarlyBy = false,
    String? commission,
    bool clearCommission = false,
    String? moveraKeepsNow,
    String? moveraCommission,
    bool clearMoveraCommission = false,
    bool clearMoveraKeepsNow = false,
    Money? cashRide,
    Money? cashEarlierFee,
    bool clearCashSplit = false,
  }) {
    return WaybillRecord(
      tripId: tripId,
      statusLabel: statusLabel ?? this.statusLabel,
      issuedAt: issuedAt ?? this.issuedAt,
      fare: fare ?? this.fare,
      service: service,
      riderName: riderName,
      guestName: guestName,
      pickup: pickup ?? this.pickup,
      dropoff: dropoff ?? this.dropoff,
      source: source,
      driverName: driverName ?? this.driverName,
      vehicle: vehicle ?? this.vehicle,
      licensePlate: licensePlate ?? this.licensePlate,
      passengerCapacity: passengerCapacity,
      waitingFee: clearWaitingFee ? null : waitingFee ?? this.waitingFee,
      longerRide: longerRide ?? this.longerRide,
      driverBonus: driverBonus,
      pickupPay: pickupPay,
      paidByCash: paidByCash ?? this.paidByCash,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      riderFare: riderFare ?? this.riderFare,
      earningsBreakdown: earningsBreakdown ?? this.earningsBreakdown,
      tip: clearTip ? null : tip ?? this.tip,
      debtCollected: clearDebtCollected
          ? null
          : debtCollected ?? this.debtCollected,
      endedEarlyBy: clearEndedEarlyBy
          ? null
          : endedEarlyBy ?? this.endedEarlyBy,
      commission: clearCommission ? null : commission ?? this.commission,
      moveraKeepsNow: clearMoveraKeepsNow
          ? null
          : moveraKeepsNow ?? this.moveraKeepsNow,
      moveraCommission: clearMoveraCommission
          ? null
          : moveraCommission ?? this.moveraCommission,
      cashRide: clearCashSplit ? null : cashRide ?? this.cashRide,
      cashEarlierFee: clearCashSplit
          ? null
          : cashEarlierFee ?? this.cashEarlierFee,
    );
  }

  WaybillRecord _with({String? driverBonus, String? pickupPay}) =>
      WaybillRecord(
        tripId: tripId,
        statusLabel: statusLabel,
        issuedAt: issuedAt,
        fare: fare,
        service: service,
        riderName: riderName,
        guestName: guestName,
        pickup: pickup,
        dropoff: dropoff,
        source: source,
        driverName: driverName,
        vehicle: vehicle,
        licensePlate: licensePlate,
        passengerCapacity: passengerCapacity,
        waitingFee: waitingFee,
        longerRide: longerRide,
        driverBonus: driverBonus,
        pickupPay: pickupPay,
        paidByCash: paidByCash,
        paymentMethod: paymentMethod,
        riderFare: riderFare,
        earningsBreakdown: earningsBreakdown,
        tip: tip,
        debtCollected: debtCollected,
        endedEarlyBy: endedEarlyBy,
        commission: commission,
        moveraKeepsNow: moveraKeepsNow,
        moveraCommission: moveraCommission,
        cashRide: cashRide,
        cashEarlierFee: cashEarlierFee,
      );
}

abstract interface class WaybillRepository {
  WaybillRecord? get current;
  WaybillRecord? get next;
  WaybillRecord? get last;

  ValueListenable<WaybillRecord?> get currentListenable;
  ValueListenable<WaybillRecord?> get nextListenable;
  ValueListenable<WaybillRecord?> get lastListenable;

  void beginCurrent(WaybillRecord record);
  void secureNext(WaybillRecord record);
  void completeCurrent();
  void discardCurrent();
  void clearNext();
  void reset();

  /// Replaces the last trip with newer money from the server (a tip given
  /// after the trip); kept when the last trip is another one by then.
  void updateLast(WaybillRecord record);

  /// Owner 2026-11-26 ("Why cant see last trip (amount in island)"): the
  /// last finished trip read back after the app restarts (the phone's
  /// save or `GET /driver/trips`). Only fills an empty slot: a trip
  /// finished on this run is never replaced; [over] (an earlier restored
  /// copy still shown) may be.
  void restoreLast(WaybillRecord record, {WaybillRecord? over});

  /// Move a secured next trip into the current slot.
  ///
  /// Returns the promoted current record, or null if no trip is queued or
  /// another trip is still active. Never replaces an active trip.
  WaybillRecord? promoteNextToCurrent();
}

/// Frontend implementation. A persistent/backend repository can replace this
/// without changing trip screens.
class InMemoryWaybillRepository implements WaybillRepository {
  InMemoryWaybillRepository._();

  static final InMemoryWaybillRepository instance =
      InMemoryWaybillRepository._();

  final ValueNotifier<WaybillRecord?> _current = ValueNotifier<WaybillRecord?>(
    null,
  );
  final ValueNotifier<WaybillRecord?> _next = ValueNotifier<WaybillRecord?>(
    null,
  );
  final ValueNotifier<WaybillRecord?> _last = ValueNotifier<WaybillRecord?>(
    null,
  );

  @override
  WaybillRecord? get current => _current.value;

  @override
  WaybillRecord? get next => _next.value;

  @override
  WaybillRecord? get last => _last.value;

  @override
  ValueListenable<WaybillRecord?> get currentListenable => _current;

  @override
  ValueListenable<WaybillRecord?> get nextListenable => _next;

  @override
  ValueListenable<WaybillRecord?> get lastListenable => _last;

  @override
  void beginCurrent(WaybillRecord record) {
    // A stale screen must not replace an independently active ride.
    if (current != null && current!.tripId != record.tripId) return;
    _current.value = record;
  }

  @override
  void secureNext(WaybillRecord record) {
    // A queued ride must be explicitly released before a different one wins.
    if (next != null && next!.tripId != record.tripId) return;
    _next.value = record;
  }

  @override
  void completeCurrent() {
    final active = current;
    if (active == null) {
      return;
    }

    _last.value = active.copyWith(
      statusLabel: WaybillRecord.completed,
      issuedAt: DateTime.now(),
    );
    _current.value = null;
  }

  @override
  void discardCurrent() {
    _current.value = null;
  }

  @override
  void clearNext() {
    _next.value = null;
  }

  @override
  WaybillRecord? promoteNextToCurrent() {
    final queued = next;
    if (queued == null || current != null) {
      return null;
    }
    final promoted = queued.copyWith(statusLabel: WaybillRecord.currentTrip);
    _current.value = promoted;
    _next.value = null;
    return promoted;
  }

  @override
  void updateLast(WaybillRecord record) {
    if (last?.tripId != record.tripId) return;
    _last.value = record;
  }

  @override
  void restoreLast(WaybillRecord record, {WaybillRecord? over}) {
    if (last != null && (over == null || !identical(last, over))) return;
    _last.value = record;
  }

  @override
  void reset() {
    _current.value = null;
    _next.value = null;
    _last.value = null;
  }

  void setLastForTesting(WaybillRecord? record) {
    _last.value = record;
  }
}

/// Compatibility facade while older screens/tests migrate to WaybillRepository.
class WaybillStore {
  WaybillStore._();

  static final InMemoryWaybillRepository _repository =
      InMemoryWaybillRepository.instance;

  static WaybillRecord? get current => _repository.current;
  static set current(WaybillRecord? value) {
    if (value == null) {
      _repository.discardCurrent();
    } else {
      _repository.beginCurrent(value);
    }
  }

  static WaybillRecord? get next => _repository.next;
  static set next(WaybillRecord? value) {
    if (value == null) {
      _repository.clearNext();
    } else {
      _repository.secureNext(value);
    }
  }

  static WaybillRecord? get last => _repository.last;
  static set last(WaybillRecord? value) {
    _repository.setLastForTesting(value);
  }

  static ValueListenable<WaybillRecord?> get currentNotifier =>
      _repository.currentListenable;
  static ValueListenable<WaybillRecord?> get nextNotifier =>
      _repository.nextListenable;
  static ValueListenable<WaybillRecord?> get lastNotifier =>
      _repository.lastListenable;

  static void beginCurrent(WaybillRecord record) =>
      _repository.beginCurrent(record);
  static void secureNext(WaybillRecord record) =>
      _repository.secureNext(record);
  static void completeCurrent() => _repository.completeCurrent();
  static void clearNext() => _repository.clearNext();
  static WaybillRecord? promoteNextToCurrent() =>
      _repository.promoteNextToCurrent();
  static void reset() => _repository.reset();
}

/// What the passenger paid for one trip and what the driver keeps.
///
/// The fare text is the one shown to the driver ("128,40 kr" or
/// "126.75 kr"). Amounts are kept in öre and keep its decimal separator.
class WaybillPayment {
  const WaybillPayment._(
    this._fareOre,
    this._comma,
    this._currency,
    this._feeRate,
    this._bonusOre,
    this._waitOre,
  );

  /// Movera's share of each fare. Placeholder until per-trip pricing comes
  /// from the backend; change here.
  static const double serviceFeeRate = 0.25;

  /// The driver's share of [fare] as money: [fare] less Movera's fee, the
  /// fee taken on [fare] without Movera's [bonus] (the rider never pays
  /// the bonus, so it is all the driver's). The same split as [fromFare]
  /// for a fare without a waiting fee. Owner decision 2026-10-26: this,
  /// never [fare], is what a demo offer shows the driver (the server
  /// sends `Offer.driverEarnings` for its own). A fare of 0 or less, or a
  /// bonus in another currency, is left as it is.
  static Money shareOf(
    Money fare, {
    Money? bonus,
    double feeRate = serviceFeeRate,
  }) {
    if (fare.minorUnits <= 0) return fare;
    final bonusMinor = bonus == null || bonus.currency != fare.currency
        ? 0
        : bonus.minorUnits.clamp(0, fare.minorUnits);
    final fee = ((fare.minorUnits - bonusMinor) * feeRate).round();
    return Money(minorUnits: fare.minorUnits - fee, currency: fare.currency);
  }

  /// Null when [fare] holds no amount (for example "—"). [feeRate] is
  /// Movera's share. [bonus] (e.g. "40 kr", Q16/Q18) is Movera's extra
  /// already in [fare]: the rider never pays it and Movera takes no fee
  /// on it, so it all goes to the driver's earnings. [waitingFee] (Q43,
  /// e.g. "18,39 kr") is the driver's waiting fee already in [fare]: it is
  /// all the driver's too, so Movera takes no fee on it (driver-u52).
  static WaybillPayment? fromFare(
    String fare, {
    double feeRate = serviceFeeRate,
    String? bonus,
    String? waitingFee,
  }) {
    // driver-32: "1 234,50 kr" has a thousands group; read the whole label.
    // driver-r4-15: a "24,75 €" or "12.950 DT" fare keeps its currency.
    final money = _money(fare);
    if (money == null) return null;
    final fareOre = money.minorUnits;
    final currency = money.currency;
    final bonusOre =
        (bonus == null
                ? 0
                : Money.parseLabel(bonus, currency: currency)?.minorUnits ?? 0)
            .clamp(0, fareOre);
    final wait = waitingFee == null ? null : _money(waitingFee);
    final waitOre = wait?.currency == currency ? wait!.minorUnits : 0;
    return WaybillPayment._(
      fareOre,
      fare.contains(','),
      currency,
      feeRate,
      bonusOre,
      waitOre.clamp(0, fareOre - bonusOre),
    );
  }

  /// In [_currency]'s minor units (öre, cents, millimes).
  final int _fareOre;
  final bool _comma;
  final String _currency;
  final double _feeRate;
  final int _bonusOre;
  final int _waitOre;

  /// What the rider pays: the fare without Movera's bonus.
  int get _riderOre => _fareOre - _bonusOre;

  /// Movera's fee: on the rider's fare without the waiting fee.
  int get _feeOre => ((_riderOre - _waitOre) * _feeRate).round();

  /// Paid by the passenger: the base price plus the waiting fee.
  String get fare => _format(_riderOre);

  /// The trip's base price: what the passenger paid without the waiting
  /// fee (driver-u50).
  String get basePrice => _format(_riderOre - _waitOre);

  /// The driver's waiting fee in the fare; null without one.
  String? get waitingFee => _waitOre > 0 ? _format(_waitOre) : null;
  String get serviceFee => _format(_feeOre);

  /// The driver's: the rider's fare after Movera's fee, plus the bonus
  /// (the waiting fee is in the rider's fare and pays no fee).
  String get earnings => _format(_fareOre - _feeOre);

  /// Movera's bonus in the earnings; null without one.
  String? get bonus => _bonusOre > 0 ? _format(_bonusOre) : null;

  /// [label] as money: a whole label in any currency ("1 234,50 kr",
  /// "126.75 kr", "12.950 DT"), else the first amount in it, in the zone's
  /// currency (Job 3 / L12; a two-decimal amount).
  static Money? _money(String label) {
    final money = Money.parseLabel(label);
    if (money != null) return money;
    final match = RegExp(r'\d+(?:[.,]\d{1,2})?').firstMatch(label);
    if (match == null) return null;
    final value = double.tryParse(match.group(0)!.replaceAll(',', '.'));
    return value == null ? null : Money.zone((value * 100).round());
  }

  String _format(int ore) {
    if (_currency != 'SEK') {
      return Money(minorUnits: ore, currency: _currency).formatted;
    }
    final kronor = ore ~/ 100;
    final cents = (ore % 100).toString().padLeft(2, '0');
    // The comma form groups thousands like Money.formatted: "1 234,50 kr".
    if (_comma) {
      final digits = '$kronor';
      final grouped = digits.replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+$)'),
        (_) => ' ',
      );
      return '$grouped,$cents kr';
    }
    return '$kronor.$cents kr';
  }
}
