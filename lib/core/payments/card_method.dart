/// Contract v0.18.223 `cardPayments.driverApp` (Fable review 2026-12-14):
/// a trip is "paid by card – collect nothing" ONLY when the server said so
/// with an explicit `paymentMethod` of `card`, `apple_pay` or (v0.18.223
/// cardPayments.googlePay, Android) `google_pay`. Unknown, null
/// or any other value is never treated as paid (the driver collects).
bool isCardPaymentMethod(String? method) =>
    method == 'card' || method == 'apple_pay' || method == 'google_pay';

/// The wire `paymentMethod` of a server JSON object, or null.
String? wirePaymentMethod(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
