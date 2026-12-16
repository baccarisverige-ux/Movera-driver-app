import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fable 2 payment review (contract v0.18.223, 2026-12-14):
/// `cardPayments.errorTexts` / `errorTextsRule`: the app shows the text of a
/// payment error reason in the driver's language, never the server's English
/// message; `driverPayoutCountries`: a driver of a cash-only country
/// (Tunisia) is never offered Stripe onboarding and a 409
/// `payout_country_not_supported` shows its text. Fails before the fix.

/// The payment error reasons of `cardPayments.errorTexts` the driver app can
/// receive: the onboarding link (`payout_onboarding_unavailable` 503,
/// `payout_country_not_supported` 409) and Pay Movera by card
/// (`payments_unavailable` 503). The others answer rider or admin calls.
const _driverReasons = [
  'payout_country_not_supported',
  'payout_onboarding_unavailable',
  'payments_unavailable',
];

const _languages = ['en', 'sv', 'fr'];

Map<String, dynamic> _cardPayments() =>
    (jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>)['cardPayments']
        as Map<String, dynamic>;

/// The contract's text of [reason] in [language].
String _contractText(String reason, String language) =>
    ((_cardPayments()['errorTexts'] as Map)[reason] as Map)[language] as String;

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

Finder _key(String k) => find.byKey(ValueKey<String>(k));

void main() {
  tearDown(DriverAppTexts.reset);

  test(
    'every driver payment error reason has the contract text in en/sv/fr',
    () {
      final errorTexts = _cardPayments()['errorTexts'] as Map;
      for (final reason in _driverReasons) {
        expect(errorTexts.containsKey(reason), isTrue, reason: reason);
      }
      for (final language in _languages) {
        final arb =
            jsonDecode(
                  File(
                    'lib/l10n/parts/card_payments.$language.arb',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        final texts = arb.values.whereType<String>().toSet();
        for (final reason in _driverReasons) {
          expect(
            texts,
            contains(_contractText(reason, language)),
            reason: '$reason ($language)',
          );
        }
      }
    },
  );

  test('the app knows the contract cash-only countries (Tunisia)', () {
    expect(_cardPayments()['cashOnlyCountries'], ['TN']);
  });

  for (final language in _languages) {
    testWidgets('Tunisia driver: no Stripe onboarding offered ($language)', (
      tester,
    ) async {
      DriverAppTexts.language = language;
      _phone(tester);
      var linkAsked = false;
      await tester.pumpWidget(
        _host(
          PayoutAccountCard(
            load: () async => const DriverPayoutAccount(
              status: PayoutAccountStatus.none,
              heldBalance: Money(minorUnits: 0, currency: 'TND'),
            ),
            makeLink: () async {
              linkAsked = true;
              throw StateError('no onboarding for Tunisia');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_key('payout-add-bank-button'), findsNothing);
      expect(
        find.text(_contractText('payout_country_not_supported', language)),
        findsOneWidget,
      );
      expect(linkAsked, isFalse);
    });

    testWidgets(
      '409 payout_country_not_supported: its text, no generic error ($language)',
      (tester) async {
        DriverAppTexts.language = language;
        _phone(tester);
        await tester.pumpWidget(
          _host(
            PayoutAccountCard(
              load: () async => const DriverPayoutAccount(
                status: PayoutAccountStatus.none,
                heldBalance: Money(minorUnits: 0, currency: 'SEK'),
              ),
              makeLink: () async => throw const ApiError(
                code: 'conflict',
                reason: 'payout_country_not_supported',
                message: 'Bank payouts are not offered in your country.',
                statusCode: 409,
              ),
              openLink: (_) async => throw StateError('must not open'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(_key('payout-add-bank-button'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_key('payout-link-failed'), findsNothing);
        expect(
          find.text(_contractText('payout_country_not_supported', language)),
          findsWidgets,
        );
        // No second try of a link the server refused for his country.
        expect(_key('payout-add-bank-button'), findsNothing);
      },
    );

    testWidgets('503 payout_onboarding_unavailable: its text ($language)', (
      tester,
    ) async {
      DriverAppTexts.language = language;
      _phone(tester);
      await tester.pumpWidget(
        _host(
          PayoutAccountCard(
            load: () async => const DriverPayoutAccount(
              status: PayoutAccountStatus.none,
              heldBalance: Money(minorUnits: 0, currency: 'SEK'),
            ),
            makeLink: () async => throw const ApiError(
              code: 'unavailable',
              reason: 'payout_onboarding_unavailable',
              message: 'Adding a bank is not available now.',
              statusCode: 503,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_key('payout-add-bank-button'));
      await tester.pumpAndSettle();
      expect(_key('payout-link-failed'), findsNothing);
      expect(
        find.text(_contractText('payout_onboarding_unavailable', language)),
        findsOneWidget,
      );
      // A later try is still offered (Stripe may come back).
      expect(_key('payout-add-bank-button'), findsOneWidget);
    });

    testWidgets(
      'Pay Movera by card: 503 payments_unavailable text ($language)',
      (tester) async {
        DriverAppTexts.language = language;
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(
          MaterialApp(
            home: PayMoveraScreen(
              load: () async => PayMovera.of({
                'enabled': true,
                'owedToMovera': {'amountMinor': 2384, 'currency': 'SEK'},
                'reference': 'drv_01ALI-202611',
                'minAmount': {'amountMinor': 0, 'currency': 'SEK'},
                'stripe': true,
              }),
              startCard: () async => throw const ApiError(
                code: 'unavailable',
                reason: 'payments_unavailable',
                message: 'Card payment is not available now.',
                statusCode: 503,
              ),
              presentCard: (_) async => throw StateError('no sheet'),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        await tester.tap(_key('pay-movera-card-button'));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(
          find.text(_contractText('payments_unavailable', language)),
          findsOneWidget,
        );
      },
    );
  }

  // cardPayments.methodLocked: a card / Apple Pay / Google Pay ride is never
  // offered paying in the car; a taximeter split (pay-in-car only) is not
  // shown on its collect sheet even if one is at hand.
  testWidgets('card trip: no "collect from the rider" taximeter split', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    _phone(tester);
    const sek = 'SEK';
    await tester.pumpWidget(
      _host(
        const CashCollectSheet(
          fare: '300,00 kr',
          cash: '0,00 kr',
          riderName: 'Anna',
          live: true,
          paidByCard: true,
          taximeter: TaximeterSplit(
            fixedPrice: Money(minorUnits: 30000, currency: sek),
            collectFromRider: Money(minorUnits: 25000, currency: sek),
            moveraPart: Money(minorUnits: 5000, currency: sek),
            isFinal: true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_key('taximeter-card-compact'), findsNothing);
    expect(_key('taximeter-card'), findsNothing);
  });

  test('trip screens: no taximeter card on a card ride (source)', () {
    final source = File(
      'lib/presentation/driver/accept ride/accept_ride_taximeter.dart',
    ).readAsStringSync();
    // cardPayments.switchMethod: the method the ride is paid with NOW.
    expect(
      source,
      contains(
        'isCardPaymentMethod(_AcceptRidePayment(this)._paymentMethodNow)',
      ),
    );
  });
}
