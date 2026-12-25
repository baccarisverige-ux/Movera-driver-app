import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/core/earnings/cash_balance.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:movera/core/waybill/waybill.dart';

/// A stored payment method as the driver reads it: 'Cash' and 'Card'
/// (kept in English) in the driver's language, anything else (a method
/// name such as Swish, or '—') as stored (driver-u155).
String paymentMethodText(String? method) =>
    switch (method?.trim().toLowerCase()) {
      'cash' => tr.cash,
      'card' => tr.paymentCard,
      // v0.18.223 (contract PaymentMethod apple_pay): Apple Pay by name.
      'apple_pay' || 'apple pay' => tr.paymentApplePay,
      // v0.18.223 (cardPayments.googlePay): Google Pay by name.
      'google_pay' || 'google pay' => tr.paymentGooglePay,
      null || '' => '—',
      _ => method!.trim(),
    };

/// How a finished trip ended, in the driver's language: "Completed",
/// "Cancelled by rider", … A trip released back to dispatch was the
/// driver's cancel (driver-86).
/// v0.10.4: terminal outcomes use the contract words (statusWords
/// tripStatus).
String tripOutcomeText(TripStatus status) => switch (status) {
  TripStatus.completed ||
  TripStatus.cancelledByRider ||
  TripStatus.cancelledByDriver ||
  TripStatus.cancelledByAdmin ||
  TripStatus.cancelledBySystem ||
  TripStatus.noShow ||
  TripStatus.expired ||
  TripStatus.failed => statusWord(tr, 'tripStatus', status.wireName)!,
  TripStatus.searching ||
  TripStatus.requested => tr.swTripStatusCancelledByDriver,
  _ => tr.tripEnded,
};

/// Completed-trip projection for History (D7).
///
/// Distinct from [WaybillRecord]: a waybill is the live/queued slip, history
/// is the finished row. Screens bind this record instead of dummy copy.
class TripHistoryRecord {
  const TripHistoryRecord({
    required this.tripId,
    required this.riderName,
    this.guestName,
    required this.whenLabel,
    required this.pickup,
    required this.dropoff,
    required this.fare,
    required this.category,
    this.distance = '—',
    this.duration = '—',
    this.tip = '—',
    this.paymentMethod = '—',
    this.appPaymentMethod,
    this.completedAt,
    this.status = TripStatus.completed,
    this.fareMinorUnits,
    this.cancellationActor,
    this.cancellationReasonCode,
    this.cashCollected,
    this.driverBonus,
    this.waitingFee,
    this.feeEarned,
    this.pickupPoint,
    this.dropoffPoint,
    this.owedToMovera,
  });

  final String tripId;

  /// Where the trip was picked up and dropped off, as this phone saved
  /// them (v0.17.0): the past-ride map's pins when the server cannot be
  /// asked for the route. Null on older rows.
  final GeoPoint? pickupPoint;
  final GeoPoint? dropoffPoint;
  final String riderName;

  /// v0.18.205 (`guestBooking.history`): the guest the driver picked up;
  /// null for a ride for the account holder ([riderName]).
  final String? guestName;
  final String whenLabel;
  final String pickup;
  final String dropoff;

  /// The driver's own money for the trip, e.g. "126,75 kr": after
  /// Movera's commission, pickup pay, bonus and waiting fee in it (owner
  /// decision 2026-10-26). Never the rider's fare.
  final String fare;
  final String category;
  final String distance;
  final String duration;
  final String tip;
  final String paymentMethod;

  /// Contract v0.18.229 (`appPaymentMethods.viewers.driver`): klarna,
  /// revolut_pay or link when the server said `paymentMethod: "card"` with
  /// this real id; null otherwise (and on rows saved before v0.18.229). Only
  /// the words change ("Paid in the app – collect nothing"); [paymentMethod]
  /// stays "card", so every card rule applies.
  final String? appPaymentMethod;
  final DateTime? completedAt;
  final TripStatus status;
  final int? fareMinorUnits;
  final String? cancellationActor;
  final String? cancellationReasonCode;

  /// R8-4: the cash taken from the rider, e.g. "250 kr"; it can differ
  /// from [fare] (rider promotions). Null when not recorded: an older
  /// cash trip then counts as its fare.
  final String? cashCollected;

  /// Contract v0.18.89 `TripFinish.owedToMovera` (§90) as the server sent
  /// it, e.g. "45,00 kr" (above 0 the driver owes Movera); null when not
  /// known. Against a live server the balance line shows only this.
  final String? owedToMovera;

  /// Q16/Q18: Movera's bonus already in [fare], e.g. "40 kr"; null for
  /// none. Shown as "incl. +40 kr Movera bonus".
  final String? driverBonus;

  /// Q43: the driver's waiting fee already in [fare], e.g. "18,39 kr", as
  /// on the trip's waybill; null for none. Movera takes no fee on it
  /// (driver-u19). Rows saved before it was kept have none.
  final String? waitingFee;

  /// driver-r5-13: on a trip that did not complete, the fee the driver
  /// was told they earn, e.g. "45,00 kr": the rider's cancel fee, or the
  /// driver's share of the no-show fee with any paid wait. Null for none
  /// (and on rows saved before it was kept).
  final String? feeEarned;

  /// What the trip earned the driver: the fare when completed, else
  /// [feeEarned] (zero without one); null when it cannot be read.
  Money? get earnedMoney {
    if (status == TripStatus.completed) return fareMoney;
    final fee = feeEarned;
    return fee == null ? Money.zone(0) : Money.parseLabel(fee);
  }

  /// The rider paid cash in the car (Q23).
  bool get paidByCash => paymentMethod.trim().toLowerCase() == 'cash';

  /// Contract v0.18.223 `cardPayments.driverApp`: paid by card, Apple Pay
  /// or Google Pay ('Card' as the phone stored it, or the server's wire
  /// `card` / `apple_pay` / `google_pay`).
  bool get paidByCard => isCardPaymentMethod(
    paymentMethod.trim().toLowerCase().replaceAll(' ', '_'),
  );

  /// On a completed cash trip: the driver's earnings ([fare]) − the cash
  /// collected, owed by (−) or to (+) the driver. [fare] is already after
  /// Movera's commission (owner decision 2026-10-26), so no fee is taken
  /// off again. Null otherwise.
  ///
  /// Price audit 2026-11-14 gap 13: against a live server only the
  /// server's [owedToMovera]; null without it (the line is hidden), never
  /// fare − cash worked out on the phone. The demo still works it out.
  CashBalance? get cashBalance {
    if (!paidByCash || status != TripStatus.completed) return null;
    final owedLabel = owedToMovera;
    final owed = owedLabel == null ? null : Money.parseLabel(owedLabel);
    if (owed != null) {
      final share = Money.parseLabel(fare, currency: owed.currency);
      // Not known: no line, never his own share as the cash he took.
      final label = cashCollected;
      final cash = label == null
          ? null
          : Money.parseLabel(label, currency: owed.currency);
      return share == null || cash == null
          ? null
          : CashBalance.fromServer(
              fare: share,
              cashCollected: cash,
              owedToMovera: owed,
            );
    }
    if (LiveDriverServices.active) return null;
    return CashBalance.fromLabels(
      fare: fare,
      cashCollected: cashCollected ?? fare,
    );
  }

  Money? get fareMoney => status != TripStatus.completed
      ? null
      : fareMinorUnits == null
      ? Money.parseLabel(fare)
      // The label names the currency (a Paris trip is in euros, R3).
      : Money(
          minorUnits: fareMinorUnits!,
          currency: Money.parseLabel(fare)?.currency ?? Money.zoneCurrency,
        );
}

abstract interface class TripHistoryRepository {
  List<TripHistoryRecord> list();

  TripHistoryRecord? byTripId(String tripId);
}

class MemoryTripHistoryRepository implements TripHistoryRepository {
  MemoryTripHistoryRepository({List<TripHistoryRecord>? seed})
    : _rows = List<TripHistoryRecord>.from(seed ?? stockholmSeed);

  final List<TripHistoryRecord> _rows;

  static const stockholmSeed = <TripHistoryRecord>[
    TripHistoryRecord(
      tripId: 'ride-001',
      riderName: 'Angelica Holm',
      whenLabel: 'Today, 14:42',
      pickup: 'Central Station',
      dropoff: 'Södermalm',
      fare: '126 kr',
      category: 'Comfort',
      distance: '6.8 km',
      duration: '18 min',
    ),
    TripHistoryRecord(
      tripId: 'ride-002',
      riderName: 'Maya Lind',
      whenLabel: 'Today, 12:18',
      pickup: 'Vasastan',
      dropoff: 'Solna centrum',
      fare: '94 kr',
      category: 'Movera',
      distance: '8.1 km',
      duration: '22 min',
    ),
  ];

  @override
  List<TripHistoryRecord> list() => List<TripHistoryRecord>.unmodifiable(_rows);

  @override
  TripHistoryRecord? byTripId(String tripId) {
    for (final row in _rows) {
      if (row.tripId == tripId) {
        return row;
      }
    }
    return null;
  }
}
