import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/bank_account.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payments/payment_error_text.dart';

/// Contract `driverBankDetails`, `DriverAppConfig.bankDetails`: where the
/// driver of this zone gives his bank.
enum BankDetailsMode {
  /// On Stripe's own pages (as before; also for a zone that says nothing).
  stripe,

  /// He types it in the app and Movera checks it.
  typed;

  static BankDetailsMode of(Object? json) =>
      json is Map && json['mode'] == 'typed' ? typed : stripe;

  static BankDetailsMode current = stripe;
}

/// The words of contract 0.18.332 `driverBankDetails.review` the app reads.
abstract final class BankDetailsWire {
  static const state = 'state';

  /// The sum of his waiting weeks, worked out by the server: one Money for
  /// each currency, his country's first. The app never adds up.
  static const waitingPayouts = 'waitingPayouts';

  static const approvedNotice = 'bank_approved';
  static const refusedNotice = 'bank_refused';

  /// The link of both notices.
  static const link = 'movera-driver://bank';
}

/// How far Movera is with his bank.
enum BankState {
  none('none'),

  /// He typed it; the bank statement is not in Documents yet.
  statementMissing('statement_missing'),
  inReview('in_review'),
  refused('refused'),
  approved('approved'),

  /// A word this app does not know: no pill, never the word itself.
  unknown('');

  const BankState(this.wire);
  final String wire;

  static BankState of(Map<String, dynamic> json) {
    final word = json[BankDetailsWire.state];
    // A server without the states: only that there is no bank is certain.
    if (word == null && json['status'] == 'none') return none;
    if (word is! String || word.isEmpty) return unknown;
    return values.firstWhere((s) => s.wire == word, orElse: () => unknown);
  }
}

/// `GET /driver/bank-details`: masked, never a full number or the holder's
/// name. A refusal has no reason here: whatever the server sends beside the
/// state is not read.
class DriverBankDetails {
  const DriverBankDetails({
    required this.state,
    this.last4,
    this.bankName,
    this.holdUntil,
    this.waitingTotal,
  });

  final BankState state;
  final String? last4;
  final String? bankName;

  /// Payouts wait until then because the bank was changed; null: no wait.
  final DateTime? holdUntil;

  /// What he gets for his waiting weeks, the server's number, in his
  /// country's currency (the first of the list: one number, never two added);
  /// null when it sent none that can be read (then no number is shown).
  final Money? waitingTotal;

  factory DriverBankDetails.of(Map<String, dynamic> json) {
    final last4 = json['last4'];
    final name = json['bankName'];
    final hold = json['holdUntil'];
    return DriverBankDetails(
      state: BankState.of(json),
      last4: last4 is String && RegExp(r'^[0-9A-Z]{4}$').hasMatch(last4)
          ? last4
          : null,
      bankName: name is String && name.trim().isNotEmpty ? name.trim() : null,
      holdUntil: hold is String ? DateTime.tryParse(hold) : null,
      waitingTotal: switch (json[BankDetailsWire.waitingPayouts]) {
        [final first, ...] => _money(first),
        _ => null,
      },
    );
  }

  static Money? _money(Object? raw) {
    if (raw is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(raw));
    } on FormatException {
      return null;
    }
  }
}

/// The body of `PUT /driver/bank-details`: one form, always an IBAN. Kept
/// only while the form is open; it has no [toString] of its own, so no log
/// can print a number.
class BankDetailsInput {
  const BankDetailsInput({required this.holder, required this.iban});

  final String holder;
  final String iban;

  Map<String, dynamic> toJson() => {
    'holderName': holder.trim(),
    'kind': 'iban',
    'iban': {'iban': BankAccountRules.compact(iban)},
  };
}

/// Why a save was refused (`driverBankDetails.refusals`), in the driver's
/// language; never the server's words.
String bankDetailsErrorText(Object error) {
  final reason = error is ApiError ? error.detail : null;
  return switch (reason) {
    'reauth_required' => tr.bankErrSignInAgain,
    'recent_contact_change' => tr.bankErrRecentContactChange,
    'company_driver_no_bank' => tr.payErrPayoutGoesToFleet,
    'bank_country_not_supported' => tr.payErrPayoutCountryNotSupported,
    'iban_country_not_supported' => tr.bankErrIbanCountry,
    'holder_name_differs' => _holderText((error as ApiError).details),
    'holder_missing' => tr.bankAddHolderName,
    'invalid_iban' => tr.bankCheckIban,
    _ => paymentErrorText(reason) ?? tr.bankErrNotSaved,
  };
}

/// Whose name the account must be in: the refusal's details `whose:own |
/// whose:company`, `first:`, `last:`. Without all three only that it was not
/// saved, never half a sentence. OPEN with the owner: whose name is right;
/// the server decides it and the app only says it, here.
String _holderText(List<String> details) {
  String part(String key) => details
      .firstWhere((d) => d.startsWith('$key:'), orElse: () => '$key:')
      .substring(key.length + 1)
      .trim();
  final (first, last) = (part('first'), part('last'));
  if (first.isEmpty || last.isEmpty) return tr.bankErrNotSaved;
  return switch (part('whose')) {
    'own' => tr.bankErrHolderOwn(first, last),
    'company' => tr.bankErrHolderCompany(first, last),
    _ => tr.bankErrNotSaved,
  };
}
