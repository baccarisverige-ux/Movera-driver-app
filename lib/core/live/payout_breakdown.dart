import 'package:movera/core/money/money.dart';

/// DRIVER-WALLET-PAYOUT-DETAILS (owner 2026-12-14, contract draft
/// `Payout.breakdown`): the server's numbers of one payout week, his view.
/// The phone adds nothing up: every line is shown as the server sent it.
///
/// `breakdown { rides, tips, ridesAndTips, other?, cashReceived,
/// debt?: { amount, state }, moveraGets }`. `other` is absent when the week
/// has no adjustments; `cashReceived` is positive (money he already has
/// in the car) and shown with a minus; `debt.amount` is signed as it acts
/// on the payout (negative = taken from it).
///
/// `cleaningFee?` (contract v0.18.263 `cleaningClaims.payoutViews`): the
/// week's cleaning fees, sent only when not 0 and no longer inside `rides`
/// / `ridesAndTips`, so they are shown on their own line.
///
/// `held?: { amount, state }` (movera-contracts #255, "Held, sent later"):
/// the part of a paid payout's card transfer held out (an open dispute or
/// money not yet settled) and sent in a later transfer; absent when
/// nothing was held.
class PayoutBreakdown {
  const PayoutBreakdown({
    required this.rides,
    required this.tips,
    required this.ridesAndTips,
    required this.cashReceived,
    required this.moveraGets,
    this.other,
    this.cleaningFee,
    this.debt,
    this.held,
  });

  final Money rides;
  final Money tips;
  final Money ridesAndTips;
  final Money? other;
  final Money? cleaningFee;
  final Money cashReceived;
  final PayoutDebt? debt;
  final PayoutHeld? held;
  final Money moveraGets;

  static Money? _money(Object? json) {
    if (json is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(json));
    } on Object {
      return null;
    }
  }

  /// Null when a required line is missing or unreadable (an older server):
  /// the wallet then shows the card it showed before.
  static PayoutBreakdown? tryParse(Object? json) {
    if (json is! Map) return null;
    final rides = _money(json['rides']);
    final tips = _money(json['tips']);
    final both = _money(json['ridesAndTips']);
    final cash = _money(json['cashReceived']);
    final movera = _money(json['moveraGets']);
    if (rides == null ||
        tips == null ||
        both == null ||
        cash == null ||
        movera == null) {
      return null;
    }
    return PayoutBreakdown(
      rides: rides,
      tips: tips,
      ridesAndTips: both,
      other: _money(json['other']),
      cleaningFee: _money(json['cleaningFee']),
      cashReceived: cash,
      debt: PayoutDebt.tryParse(json['debt']),
      held: PayoutHeld.tryParse(json['held']),
      moveraGets: movera,
    );
  }
}

/// `breakdown.debt`: what he owed Movera and what the payout did with it.
enum PayoutDebtState {
  /// His debt of this week, settled by this payout.
  settled,

  /// His debt of this week, more than the payout: carried to next week.
  carried,

  /// Last week's carried debt, taken from this payout.
  fromLastWeek,
}

class PayoutDebt {
  const PayoutDebt({required this.amount, required this.state});

  final Money amount;
  final PayoutDebtState state;

  static PayoutDebt? tryParse(Object? json) {
    if (json is! Map) return null;
    final amount = PayoutBreakdown._money(json['amount']);
    final state = switch (json['state']) {
      'settled' => PayoutDebtState.settled,
      'carried' => PayoutDebtState.carried,
      'fromLastWeek' => PayoutDebtState.fromLastWeek,
      _ => null,
    };
    if (amount == null || state == null) return null;
    return PayoutDebt(amount: amount, state: state);
  }
}

/// `breakdown.held.state`.
enum PayoutHeldState {
  /// Some of the transfer is still held: `amount` = what is still held.
  held,

  /// All of it went out in a later transfer: `amount` = what was sent
  /// later.
  sent,
}

/// `breakdown.held`: the part of this paid payout's card transfer held
/// out and sent in a later transfer.
class PayoutHeld {
  const PayoutHeld({required this.amount, required this.state});

  final Money amount;
  final PayoutHeldState state;

  static PayoutHeld? tryParse(Object? json) {
    if (json is! Map) return null;
    final amount = PayoutBreakdown._money(json['amount']);
    final state = switch (json['state']) {
      'held' => PayoutHeldState.held,
      'sent' => PayoutHeldState.sent,
      _ => null,
    };
    if (amount == null || state == null) return null;
    return PayoutHeld(amount: amount, state: state);
  }
}

/// `Payout.adjustments[]`: one "Övrigt" item (a lost dispute, a bonus, a
/// correction from Movera), signed: `{ adjustmentId, type, label, tripId?,
/// tripDate?, amount, createdAt }`.
enum PayoutAdjustmentType { dispute, bonus, correction }

class PayoutAdjustment {
  const PayoutAdjustment({
    required this.id,
    required this.type,
    required this.label,
    required this.amount,
    this.tripId,
    this.tripDate,
  });

  final String id;
  final PayoutAdjustmentType type;

  /// The reason Movera wrote (free text, as sent).
  final String label;
  final String? tripId;
  final DateTime? tripDate;
  final Money amount;

  static List<PayoutAdjustment> parseList(Object? raw) => [
    if (raw is List)
      for (final row in raw)
        if (row is Map) ?tryParse(Map<String, dynamic>.from(row)),
  ];

  static PayoutAdjustment? tryParse(Map<String, dynamic> json) {
    final id = json['adjustmentId'];
    final amount = PayoutBreakdown._money(json['amount']);
    final type = switch (json['type']) {
      'dispute' => PayoutAdjustmentType.dispute,
      'bonus' => PayoutAdjustmentType.bonus,
      'correction' => PayoutAdjustmentType.correction,
      _ => null,
    };
    if (id is! String || amount == null || type == null) return null;
    final trip = json['tripId'];
    return PayoutAdjustment(
      id: id,
      type: type,
      label: json['label'] is String ? json['label'] as String : '',
      amount: amount,
      tripId: trip is String && trip.isNotEmpty ? trip : null,
      tripDate: json['tripDate'] is String
          ? DateTime.tryParse(json['tripDate'] as String)
          : null,
    );
  }
}

/// A signed amount for "Övrigt": `+20,00 kr` / `−30,00 kr` / `0,00 kr`.
String signedMoney(Money m) =>
    m.minorUnits > 0 ? '+${m.formatted}' : m.formatted;
