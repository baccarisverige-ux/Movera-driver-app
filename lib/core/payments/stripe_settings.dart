import 'package:flutter_stripe/flutter_stripe.dart';

/// How a bank app brings the driver back into Movera on an iPhone. The scheme
/// is registered in ios/Runner/Info.plist and is the driver app's own: both
/// Movera apps can be on one phone. On Android Stripe's own library registers
/// and uses its own address; nothing here changes that.
///
/// The Pay Movera sheet is given [stripeReturnUrl]; Stripe's plugin would
/// build `movera-driver://safepay` from [stripeReturnScheme] by itself for a
/// confirm outside the sheet (the app has none today).
const stripeReturnScheme = 'movera-driver';
const stripeReturnUrl = '$stripeReturnScheme://stripe-redirect';

/// The only place that sets Stripe up (tool/tests/test_bank_return_address.py
/// goes red on another one), so no payment runs without the way back.
Future<void> applyStripeSettings(
  String publishableKey, {
  required String merchantIdentifier,
}) async {
  Stripe.publishableKey = publishableKey;
  Stripe.merchantIdentifier = merchantIdentifier;
  Stripe.urlScheme = stripeReturnScheme;
  await Stripe.instance.applySettings();
}
