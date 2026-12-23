import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

/// Contract v0.18.223 `cardPayments.cashOnlyCountries`: countries where
/// riders pay cash only. `cardPayments.driverPayoutCountries` (Fable 2
/// payment review 2026-12-14): a driver of one of them cannot start Stripe
/// onboarding (the server answers 409 `payout_country_not_supported`).
const Set<String> cashOnlyCountries = {'TN'};

/// The driver's country (ISO, e.g. `TN`) has no Stripe bank payouts.
bool isCashOnlyCountry(String? country) =>
    country != null && cashOnlyCountries.contains(country.trim().toUpperCase());

/// Contract v0.18.223 `cardPayments.errorTexts` / `errorTextsRule`: the
/// text of a payment error reason in the driver's language, never the
/// server's English message. Only the reasons the driver app can receive:
/// the onboarding link (`payout_onboarding_unavailable` 503,
/// `payout_country_not_supported` 409) and Pay Movera by card
/// (`payments_unavailable` 503, `payment_processing` and `nothing_owed` 409,
/// which `errorTexts` does not have); `no_country` 404 answers both. Null for
/// any other reason.
/// The onboarding link's 409 for a fleet's driver who is not its owner
/// (server #444): his payouts go to the fleet.
const payoutGoesToFleet = 'payout_goes_to_company';

String? paymentErrorText(String? reason) =>
    switch (reason?.trim().toLowerCase()) {
      'payout_country_not_supported' => tr.payErrPayoutCountryNotSupported,
      'payout_onboarding_unavailable' => tr.payErrPayoutOnboardingUnavailable,
      // Paying in the app is off in his country, or not by card in his
      // currency (409, Pay Movera).
      'payments_unavailable' ||
      'pay_request_off' ||
      'currency_not_supported' => tr.payErrPaymentsUnavailable,
      'payment_processing' => tr.payErrPaymentProcessing,
      'nothing_owed' => tr.payErrNothingOwed,
      'no_country' => tr.payErrNoCountry,
      payoutGoesToFleet => tr.payErrPayoutGoesToFleet,
      _ => null,
    };

/// [paymentErrorText] of a failed call: its reason (else its code) when it
/// is an [ApiError]; null for anything else.
String? paymentErrorTextOf(Object error) =>
    error is ApiError ? paymentErrorText(error.detail) : null;
