import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';

/// Contract v0.18.223 `cardPayments.driverApp` / `payout` (owner 2026-12-14:
/// card + Apple Pay rides; "When driver add bank he get all old payment"):
/// the driver's bank for card rides (Stripe Connect Express). A driver
/// without a bank still gets card rides; his share is kept in
/// [heldBalance] and paid in full in the first weekly payout after the
/// account is active. `GET /driver/payout-account`.
enum PayoutAccountStatus { none, pending, active }

/// Contract v0.18.226 `payoutHold.bankChange` (owner Q4 2026-12-16): the
/// driver's bank account was changed, so his payouts wait until [until]
/// (default 72 hours). Only the new bank's last 4 is known to the app.
class PayoutBankHold {
  const PayoutBankHold({required this.until, required this.newLast4});

  final DateTime until;
  final String newLast4;

  /// Null when the server sent none or a shape this app cannot read (an
  /// older or newer server never breaks the account read).
  static PayoutBankHold? of(Object? json) {
    if (json is! Map) return null;
    final until = json['until'];
    final last4 = json['newLast4'];
    final at = until is String ? DateTime.tryParse(until) : null;
    if (at == null ||
        last4 is! String ||
        !RegExp(r'^[0-9]{4}$').hasMatch(last4)) {
      return null;
    }
    return PayoutBankHold(until: at, newLast4: last4);
  }
}

/// `payoutPause { reason }` (server #444, optional): Movera paused the
/// driver's payouts. No date is known; an admin ends it.
enum PayoutPause {
  /// Left, or was removed from, a fleet with money earned there.
  leftFleet,

  /// Paused by an admin, or for a reason this app does not know.
  byMovera;

  static PayoutPause? of(Object? json) => json is! Map
      ? null
      : json['reason'] == 'left_company'
      ? leftFleet
      : byMovera;
}

class DriverPayoutAccount {
  const DriverPayoutAccount({
    required this.status,
    required this.heldBalance,
    this.nextPayoutAt,
    this.bankHold,
    this.pause,
  });

  final PayoutAccountStatus status;

  /// Card-ride money kept for the driver until his account is active.
  final Money heldBalance;

  /// The next weekly payout; null while [status] is not active.
  final DateTime? nextPayoutAt;

  /// v0.18.226: payouts paused after a bank change; null when none runs.
  final PayoutBankHold? bankHold;

  /// Null when payouts are not paused, or on a server without the field.
  final PayoutPause? pause;

  /// The driver still has to add (or finish adding) his bank.
  bool get needsBank => status != PayoutAccountStatus.active;

  /// Throws [FormatException] on a broken answer (never a made-up amount).
  factory DriverPayoutAccount.of(Map<String, dynamic> json) {
    final status = switch (json['status']) {
      'none' => PayoutAccountStatus.none,
      'pending' => PayoutAccountStatus.pending,
      'active' => PayoutAccountStatus.active,
      _ => null,
    };
    final held = json['heldBalance'];
    if (status == null || held is! Map) {
      throw FormatException('payout-account answer', json);
    }
    final amount = Money.fromJson(Map<String, dynamic>.from(held));
    if (amount.minorUnits < 0) {
      throw FormatException('payout-account heldBalance below 0', json);
    }
    final next = json['nextPayoutAt'];
    return DriverPayoutAccount(
      status: status,
      heldBalance: amount,
      nextPayoutAt: status == PayoutAccountStatus.active && next is String
          ? DateTime.tryParse(next)
          : null,
      bankHold: PayoutBankHold.of(json['bankHold']),
      pause: PayoutPause.of(json['payoutPause']),
    );
  }
}

/// `POST /driver/payout-account/onboarding-link`: Stripe's own pages where
/// the driver adds his bank, opened in the browser. Only an https link is
/// ever opened (the same rule as the Pay Movera link).
class PayoutOnboardingLink {
  const PayoutOnboardingLink({required this.url});

  final Uri url;

  factory PayoutOnboardingLink.of(Map<String, dynamic> json) {
    final url = PayMovera.linkOf(json['url']);
    if (url == null) {
      throw FormatException('payout onboarding link', json);
    }
    return PayoutOnboardingLink(url: url);
  }
}
