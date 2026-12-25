import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/bank_account.dart';
import 'package:movera/core/payments/payment_error_text.dart';

/// Contract `driverBankDetails` (0.18.281), `DriverAppConfig.bankDetails`:
/// where the driver of this zone gives his bank.
enum BankDetailsMode {
  /// On Stripe's own pages (as before; also for a zone that says nothing).
  stripe,

  /// He types it in the app and Movera keeps it.
  typed;

  static BankDetailsMode of(Object? json) =>
      json is Map && json['mode'] == 'typed' ? typed : stripe;

  static BankDetailsMode current = stripe;
}

/// `GET /driver/bank-details`: masked, never a full number, a clearing number
/// or the holder's name.
class DriverBankDetails {
  const DriverBankDetails({
    required this.saved,
    this.last4,
    this.bankName,
    this.holdUntil,
  });

  final bool saved;
  final String? last4;
  final String? bankName;

  /// Payouts wait until then because the bank was changed; null: no wait.
  final DateTime? holdUntil;

  /// Throws [FormatException] on an answer this app cannot read.
  factory DriverBankDetails.of(Map<String, dynamic> json) {
    final status = json['status'];
    final last4 = json['last4'];
    if (status != 'none' && status != 'saved') {
      // Never the answer itself: it is about a bank account.
      throw const FormatException('bank-details answer');
    }
    final name = json['bankName'];
    final hold = json['holdUntil'];
    return DriverBankDetails(
      saved: status == 'saved',
      last4: last4 is String && RegExp(r'^[0-9A-Z]{4}$').hasMatch(last4)
          ? last4
          : null,
      bankName: name is String && name.trim().isNotEmpty ? name.trim() : null,
      holdUntil: hold is String ? DateTime.tryParse(hold) : null,
    );
  }
}

/// The body of `PUT /driver/bank-details`. Kept only while the form is open;
/// it has no [toString] of its own, so no log can print a number.
class BankDetailsInput {
  const BankDetailsInput.swedish({
    required this.holder,
    required this.clearing,
    required this.account,
  }) : iban = null,
       bic = null;

  const BankDetailsInput.iban({
    required this.holder,
    required String this.iban,
    this.bic,
  }) : clearing = null,
       account = null;

  /// The countries a bank account may be in (`driverBankDetails.defaults`).
  static const Set<String> countries = {'SE', 'FR'};

  static bool countryAllowed(String iban) {
    final text = BankAccountRules.compact(iban);
    return text.length >= 2 && countries.contains(text.substring(0, 2));
  }

  final String holder;
  final String? clearing;
  final String? account;
  final String? iban;
  final String? bic;

  Map<String, dynamic> toJson() {
    final code = BankAccountRules.compact(bic ?? '');
    return {
      'holderName': holder.trim(),
      'kind': iban == null ? 'se' : 'iban',
      if (iban case final value?)
        'iban': {
          'iban': BankAccountRules.compact(value),
          if (code.isNotEmpty) 'bic': code,
        }
      else
        'se': {
          'clearingNumber': BankAccountRules.digits(clearing!),
          'accountNumber': BankAccountRules.digits(account!),
        },
    };
  }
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
    'invalid_bic' => tr.bankBicFormat,
    'invalid_clearing' => tr.bankCheckClearing,
    'invalid_account' => tr.bankAccountDigits,
    _ => paymentErrorText(reason) ?? tr.bankErrNotSaved,
  };
}

/// Whose name the account must be in (`driverBankDetails.holderName`): the
/// refusal's details `whose:own | whose:company`, `first:`, `last:`. Without
/// all three only that it was not saved, never half a sentence.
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
