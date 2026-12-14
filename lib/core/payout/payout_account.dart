import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';

/// Contract v0.18.223 `cardPayments.driverApp` / `payout` (owner 2026-12-14:
/// card + Apple Pay rides; "When driver add bank he get all old payment"):
/// the driver's bank for card rides (Stripe Connect Express). A driver
/// without a bank still gets card rides; his share is kept in
/// [heldBalance] and paid in full in the first weekly payout after the
/// account is active. `GET /driver/payout-account`.
enum PayoutAccountStatus { none, pending, active }

class DriverPayoutAccount {
  const DriverPayoutAccount({
    required this.status,
    required this.heldBalance,
    this.nextPayoutAt,
  });

  final PayoutAccountStatus status;

  /// Card-ride money kept for the driver until his account is active.
  final Money heldBalance;

  /// The next weekly payout; null while [status] is not active.
  final DateTime? nextPayoutAt;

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
