import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/payments/stripe_sheet.dart';
// The plugin's real channel class (not exported): it builds what iOS receives.
// ignore: depend_on_referenced_packages, implementation_imports
import 'package:stripe_platform_interface/src/method_channel_stripe.dart';

/// Pay Movera: when the bank's own app runs the 3-D Secure check on an
/// iPhone, Stripe needs a return address to bring the driver back. This reads
/// what the app really hands to Stripe's iPhone plugin. A stand-in answers;
/// no real Stripe. The same rule as in the rider app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('bank-return-stand-in', JSONMethodCodec());
  final sent = <String, Map<String, dynamic>>{};

  setUpAll(() {
    // flutter_stripe keeps the first platform it sees: the iPhone one here.
    StripePlatform.instance = MethodChannelStripe(
      methodChannel: channel,
      platformIsIos: true,
      platformIsAndroid: false,
    );
  });

  setUp(() async {
    sent.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          sent[call.method] = Map<String, dynamic>.from(call.arguments as Map);
          return call.method == 'presentPaymentSheet'
              ? {
                  'error': {'code': 'Canceled', 'message': 'closed'},
                }
              : <String, dynamic>{};
        });
    final paid = await presentStripeSheet(
      clientSecret: 'pi_1_secret_x',
      publishableKey: 'pk_test_x',
    );
    expect(paid, isFalse);
  });

  test('stand-in check: the sheet reaches the iPhone plugin', () {
    final params = sent['initPaymentSheet']!['params'] as Map;
    expect(params['paymentIntentClientSecret'], 'pi_1_secret_x');
    expect(sent['initialise']!['publishableKey'], 'pk_test_x');
    expect(sent['initialise']!['merchantIdentifier'], kApplePayMerchantId);
  });

  test('Pay Movera sheet: the bank check has a return address', () {
    final params = sent['initPaymentSheet']!['params'] as Map;
    expect(params['returnURL'], 'movera-driver://stripe-redirect');
  });

  test("the plugin's own confirms would come back to the same app", () {
    // It builds "<urlScheme>://safepay" (stripe_ios 11.5.0 Mappers.swift:770).
    expect(sent['initialise']!['urlScheme'], 'movera-driver');
  });
}
