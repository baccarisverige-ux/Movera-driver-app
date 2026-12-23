import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/money/money.dart';

/// The money of a live trip as its projection carries it (contract §2,
/// §3.5): the rider's `fare`, the driver's `driverEarnings` with
/// `pickupPay` and `driverBonus` on top (the server keeps both out of
/// `driverEarnings` and pays them from Movera's share), the waiting lines and
/// what a cash rider hands over. The server works it out on `complete`:
/// a finish away from the drop-off is priced by what was driven (km and
/// minutes on board), never below the category's minimum
/// (`minimum_adjust`) and never above the booked fare (owner N9, live
/// test 2026-10-26), so the booked numbers the app kept from the offer
/// are not the trip's.
class LiveTripMoney {
  const LiveTripMoney({
    required this.riderFare,
    required this.driverEarnings,
    this.pickupPay,
    this.driverBonus,
    this.waitingFee,
    Money? cashToCollect,
    this.driverTotal,
    this.earningsBreakdown = const [],
    this.tip,
    this.debtCollected,
    this.finish,
    this.commission,
    this.moveraKeepsNow,
    this.moveraCommission,
    this.moveraCredit,
    this.walletApplied,
    this.taximeter,
    this.longerRide,
  }) : _cashToCollect = cashToCollect;

  /// The projection's money, or null without a `fare` and
  /// `driverEarnings` (the rider's view, an old server).
  static LiveTripMoney? tryParse(Map<String, dynamic> projection) {
    Money? money(Object? value) {
      if (value is! Map) return null;
      try {
        return Money.fromJson(Map<String, dynamic>.from(value));
      } on FormatException {
        return null;
      }
    }

    final fare = money(projection['fare']);
    final earnings = money(projection['driverEarnings']);
    if (fare == null || earnings == null) return null;
    Money? waiting;
    final lines = projection['fareLines'];
    if (lines is List) {
      for (final line in lines) {
        if (line is! Map) continue;
        if (line['code'] != 'waiting' && line['code'] != 'stop_waiting') {
          continue;
        }
        final amount = money(line['amount']);
        if (amount == null || amount.currency != fare.currency) continue;
        waiting = waiting == null ? amount : waiting + amount;
      }
    }
    final pickupPay = money(projection['pickupPay']);
    final bonus = money(projection['driverBonus']);
    final finish = TripFinishInfo.tryParse(projection['finish']);
    final total = money(projection['driverTotal']) ?? finish?.driverTotal;
    final debt = money(projection['debtCollected']);
    final commission = money(projection['commission']);
    final keepsNow = money(projection['moveraKeepsNow']);
    final rideCommission = money(projection['moveraCommission']);
    final wallet = money(projection['walletApplied']);
    return LiveTripMoney(
      longerRide: longerRideOf(lines, fare.currency),
      // v0.18.209 (contract.json#moveraCredit.taximeter): driver view only,
      // pay in the car only; as sent, never worked out here.
      taximeter: projection['paymentMethod'] == 'cash'
          ? TaximeterSplit.tryParse(projection['taximeter'])
          : null,
      // v0.18.209 (contract.json#moveraCredit.cashDue): pay in the car only.
      moveraCredit: projection['paymentMethod'] == 'cash'
          ? positiveMoveraCredit(projection['moveraCredit'], fare.currency)
          : null,
      walletApplied:
          wallet != null &&
              wallet.currency == fare.currency &&
              wallet.minorUnits > 0
          ? wallet
          : null,
      commission: commission?.currency == fare.currency ? commission : null,
      moveraKeepsNow: keepsNow?.currency == fare.currency ? keepsNow : null,
      moveraCommission: rideCommission?.currency == fare.currency
          ? rideCommission
          : null,
      driverTotal: total != null && total.currency == earnings.currency
          ? total
          : null,
      earningsBreakdown: EarningsLine.parseList(
        projection['earningsBreakdown'] ??
            (projection['finish'] is Map
                ? (projection['finish'] as Map)['earningsBreakdown']
                : null),
        currency: earnings.currency,
      ),
      tip: TripTipInfo.tryParse(projection['tip']),
      debtCollected:
          debt != null && debt.currency == fare.currency && debt.minorUnits > 0
          ? debt
          : null,
      finish: finish,
      riderFare: fare,
      driverEarnings: earnings,
      pickupPay: pickupPay != null && pickupPay.currency == earnings.currency
          ? pickupPay
          : null,
      driverBonus: bonus != null && bonus.currency == earnings.currency
          ? bonus
          : null,
      waitingFee: waiting != null && waiting.minorUnits > 0 ? waiting : null,
      cashToCollect:
          money(projection['cashToCollect']) ?? finish?.cashToCollect,
    );
  }

  /// Contract v0.18.245 `longRide.driverLine`: the fare line `delay`, the
  /// part of [riderFare] above the agreed price (inside it, never added);
  /// null for none.
  final Money? longerRide;

  static Money? longerRideOf(Object? lines, String currency) {
    if (lines is! List) return null;
    for (final line in lines) {
      if (line is! Map || line['code'] != 'delay') continue;
      final amount = line['amount'];
      if (amount is! Map) return null;
      try {
        final money = Money.fromJson(Map<String, dynamic>.from(amount));
        return money.currency == currency && money.minorUnits > 0
            ? money
            : null;
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  /// What the rider pays (`fare`).
  final Money riderFare;

  /// The driver's share after Movera's commission (`driverEarnings`).
  final Money driverEarnings;

  /// Movera's pickup pay, on top of the earnings; null for none.
  final Money? pickupPay;

  /// The admin's driver bonus, on top of the earnings; null for none.
  final Money? driverBonus;

  /// The `waiting` and `stop_waiting` lines, all the driver's; null for
  /// none.
  final Money? waitingFee;

  final Money? _cashToCollect;

  /// Contract v0.18.10 (owner G8 Q3 "One number"): the server's one driver
  /// money number (earnings + pickup pay + bonus + tip + Movera's changes);
  /// null from an older server.
  final Money? driverTotal;
  final List<EarningsLine> earningsBreakdown;

  /// The rider's tip, all the driver's; null for none.
  final TripTipInfo? tip;

  /// An earlier unpaid fee the rider paid with this trip: it goes to that
  /// trip, never Movera's commission (G8 live bug 318 kr).
  final Money? debtCollected;

  /// How the trip ended (rider or driver ended early).
  final TripFinishInfo? finish;

  /// G32: Movera's commission as the server keeps it
  /// (`TripProjection.commission` = fare − debtCollected − driverEarnings
  /// − pickupPay − driverBonus); null when it did not send one.
  final Money? commission;

  /// Contract v0.18.87 `moneyBase.commissionRow` (owner 2026-11-13 "Movera
  /// commission is how much movera keep"): what Movera keeps NOW on the
  /// trip (`TripProjection.moveraKeepsNow` on the driver view: riderPaid −
  /// driverTotal − debtCollected of HIS trip, a later admin bonus or pay
  /// change already off). On a reassigned trip this is not the admin's
  /// moneySplit.movera: a lost driver's payment is another driver's money
  /// and is never in his number (contract v0.18.90
  /// `moneyBase.lostDriverPaid.driverView`). The "Movera commission" rows
  /// show only this; null (row hidden) when the server does not send it —
  /// never [commission] as a fallback.
  final Money? moveraKeepsNow;

  /// v0.18.226 P1c (TripProjection.moveraCommission, owner 2026-12-16 "one
  /// Movera fee everywhere"): Movera's real commission on the ride, never
  /// negative, the same number as the Trip details page; null from an older
  /// server.
  final Money? moveraCommission;

  /// Contract v0.18.209 `moveraCredit.fixedAtStart`: the discount Movera
  /// pays the driver, fixed and stored on the trip when it started
  /// (`TripProjection.moveraCredit`); null for none, a card trip or an
  /// older server.
  final Money? moveraCredit;

  /// Contract v0.18.209 `moveraCredit.order` (owner D4, wallet first):
  /// the wallet part of the fare as the server sent it
  /// (`TripProjection.walletApplied`); null for none or another currency.
  final Money? walletApplied;

  /// Contract v0.18.209 `moveraCredit.taximeter` (owner 2026-12-11): the
  /// full fare as the taximeter's fixed price and the split rider +
  /// "faktura/kredit Movera" (`TripProjection.taximeter`); null when the
  /// server sends none (the setting off: today's screens).
  final TaximeterSplit? taximeter;

  /// The cash to collect stored on the trip when it has a Movera credit:
  /// the server's `TripProjection.cashToCollect` exactly as sent (the
  /// server already took the wallet part and the credit off the fare,
  /// contract `moveraCredit.cashDue`). The phone never works it out.
  /// Shown only offline at the trip end; the trip is completed with the
  /// server's CompletePreview. Null without a credit or the server's
  /// `cashToCollect`.
  Money? get storedCollectWithCredit {
    final credit = moveraCredit;
    final cash = _cashToCollect;
    return credit == null || cash == null || cash.currency != credit.currency
        ? null
        : cash;
  }

  /// The driver's own money for the trip ("You get"): earnings plus
  /// pickup pay plus bonus, so `fare − commission` is exactly this.
  ///
  /// Price audit 2026-11-14 gap 11 (contract v0.18.89 §90): only the
  /// server's [driverTotal]; null without it, so the screens show "—",
  /// never a sum worked out on the phone.
  Money? get driverPay => driverTotal;

  /// On a cash trip, what the rider hands over: the server's
  /// `cashToCollect` when a wallet paid part, else the whole fare.
  Money get cash => _cashToCollect ?? riderFare;

  /// The server's own cash to collect (`cashToCollect`, or the finish
  /// block's); null when it sent none (contract v0.18.89 §90: every
  /// pay-in-car trip carries it from accept).
  Money? get cashToCollect => _cashToCollect;

  /// Contract v0.18.89 `TripFinish.owedToMovera`: this trip's balance with
  /// Movera (above 0 the driver owes Movera); null when not sent. Server
  /// P89S: the cash he holds for the trip (counted cash + a cash tip) − driverTotal,
  /// so a cash tip already in his hand is not owed to him again. The app
  /// never works it out.
  Money? get owedToMovera => finish?.owedToMovera;
}
