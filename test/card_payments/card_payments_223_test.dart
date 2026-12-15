import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/zone_settings.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';

/// Contract v0.18.223 `cardPayments.driverApp` (owner 2026-12-14): a card or
/// Apple Pay trip says "Paid by card – collect nothing" with no cash case;
/// My bank shows "Add bank to get paid" with the money kept for him and
/// opens Stripe's page; a driver with an active bank sees the next payout.
/// Fails before v0.18.223 (no paidByCard, no payout account).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  tearDown(DriverAppTexts.reset);

  for (final language in ['sv', 'en', 'fr']) {
    testWidgets('card trip: collect nothing, no cash case ($language)', (
      tester,
    ) async {
      DriverAppTexts.language = language;
      _phone(tester);
      await tester.pumpWidget(
        _host(
          const CashCollectSheet(
            fare: '80,00 kr',
            cash: '0,00 kr',
            riderName: 'Anna',
            live: true,
            paidByCard: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
      expect(find.text(tr.paidByCardCollectNothingSub), findsOneWidget);
      expect(find.byKey(const ValueKey('cash-collect-case')), findsNothing);
      expect(find.byKey(const ValueKey('cash-complete-ride')), findsOneWidget);
    });
  }

  testWidgets('cash trip unchanged: the cash case and amount stay', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    _phone(tester);
    await tester.pumpWidget(
      _host(
        const CashCollectSheet(
          fare: '80,00 kr',
          cash: '100,00 kr',
          riderName: 'Anna',
          live: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('cash-collect-case')), findsOneWidget);
    expect(find.text(tr.paidByCardCollectNothing), findsNothing);
  });

  test('payout account: parse, broken answers refused', () {
    final a = DriverPayoutAccount.of({
      'status': 'none',
      'heldBalance': {'amountMinor': 124000, 'currency': 'SEK'},
      'nextPayoutAt': null,
    });
    expect(a.status, PayoutAccountStatus.none);
    expect(a.needsBank, isTrue);
    expect(a.heldBalance.minorUnits, 124000);
    final b = DriverPayoutAccount.of({
      'status': 'active',
      'heldBalance': {'amountMinor': 0, 'currency': 'SEK'},
      'nextPayoutAt': '2026-12-21T08:00:00Z',
    });
    expect(b.needsBank, isFalse);
    expect(b.nextPayoutAt, DateTime.utc(2026, 12, 21, 8));
    expect(
      () => DriverPayoutAccount.of({'status': 'odd', 'heldBalance': {}}),
      throwsFormatException,
    );
    expect(
      () => DriverPayoutAccount.of({'status': 'none'}),
      throwsFormatException,
    );
    expect(
      PayoutOnboardingLink.of({
        'url': 'https://connect.stripe.com/setup/e/x',
      }).url.host,
      'connect.stripe.com',
    );
    expect(
      () => PayoutOnboardingLink.of({'url': 'http://evil.example'}),
      throwsFormatException,
    );
  });

  testWidgets('My bank: add bank with money kept, opens the Stripe link', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    _phone(tester);
    Uri? opened;
    await tester.pumpWidget(
      _host(
        PayoutAccountCard(
          load: () async => const DriverPayoutAccount(
            status: PayoutAccountStatus.none,
            heldBalance: Money(minorUnits: 124000, currency: 'SEK'),
          ),
          makeLink: () async => PayoutOnboardingLink(
            url: Uri.parse('https://connect.stripe.com/setup/e/x'),
          ),
          openLink: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr.payoutAddBankTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('payout-held')), findsOneWidget);
    expect(find.text(tr.payoutAddBankButton), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payout-add-bank-button')));
    await tester.pumpAndSettle();
    expect(opened?.host, 'connect.stripe.com');
  });

  testWidgets(
    'My bank: active bank shows the weekly payout; error never an amount',
    (tester) async {
      DriverAppTexts.language = 'en';
      _phone(tester);
      await tester.pumpWidget(
        _host(
          PayoutAccountCard(
            load: () async => DriverPayoutAccount(
              status: PayoutAccountStatus.active,
              heldBalance: const Money(minorUnits: 0, currency: 'SEK'),
              nextPayoutAt: DateTime.utc(2026, 12, 21, 8),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(tr.payoutActiveTitle), findsOneWidget);
      await tester.pumpWidget(
        _host(
          PayoutAccountCard(
            key: const ValueKey('b'),
            load: () async => throw const FormatException('x'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payout-load-failed')), findsOneWidget);
    },
  );

  test('Apple Pay is named in the ride history', () {
    DriverAppTexts.language = 'en';
    expect(paymentMethodText('apple_pay'), tr.paymentApplePay);
    expect(paymentMethodText('card'), tr.paymentCard);
  });

  // Fable review 2026-12-14 (money bug): "paid by card" comes ONLY from an
  // explicit paymentMethod card / apple_pay, never from "not cash".
  test('paid by card only from an explicit card / apple_pay', () {
    expect(isCardPaymentMethod('card'), isTrue);
    expect(isCardPaymentMethod('apple_pay'), isTrue);
    for (final m in [null, 'cash', 'Card', 'wallet', '', 'swish']) {
      expect(isCardPaymentMethod(m), isFalse, reason: '$m');
    }
  });

  Map<String, dynamic> offer(Object? method) => {
    'offerId': 'o1',
    'tripId': 'trp_1',
    'kind': 'radar',
    'status': 'open',
    'version': 1,
    'fare': {'amountMinor': 12000, 'currency': 'SEK'},
    'driverEarnings': {'amountMinor': 9000, 'currency': 'SEK'},
    'source': 'system',
    'pickup': {'address': 'A', 'lat': 59.3, 'lng': 18.0},
    'dropoff': {'address': 'B', 'lat': 59.31, 'lng': 18.01},
    'categoryId': 'economy',
    if (method != null) 'paymentMethod': method,
    'pickupEtaSeconds': 180,
    'pickupMeters': 900,
    'tripSeconds': 720,
    'tripMeters': 5200,
  };

  test(
    'next-trip offer keeps the wire paymentMethod; a missing one is never card',
    () {
      expect(OfferWire.parse(offer('cash')).paymentMethod, 'cash');
      expect(OfferWire.parse(offer('card')).paymentMethod, 'card');
      final none = OfferWire.parse(offer(null));
      expect(none.paymentMethod, isNull);
      expect(
        none.payment,
        'Card',
        reason: 'the label default is not a decision',
      );
      expect(isCardPaymentMethod(none.paymentMethod), isFalse);
    },
  );

  test('queued ride: a cash waybill stays a cash ride (cash box shown)', () {
    final ride = AcceptRide.fromQueuedWaybill(
      WaybillRecord(
        tripId: 'trp_q',
        statusLabel: 'queued',
        issuedAt: DateTime.utc(2026, 12, 14),
        fare: '100,00 kr',
        service: 'Movera',
        riderName: 'Anna',
        pickup: 'A, Stockholm',
        dropoff: 'B',
        source: 'radar',
        driverName: 'D',
        vehicle: 'V',
        licensePlate: 'ABC123',
        passengerCapacity: 4,
        paidByCash: true,
      ),
    );
    expect(ride.paidByCash, isTrue);
    expect(isCardPaymentMethod(ride.paymentMethod), isFalse);
  });

  test(
    'restored ride keeps paymentMethod; old saves (none) are never card',
    () {
      final saved = PersistedActiveRide.fromJson({
        ...const PersistedActiveRide(
          tripId: 'trp_r',
          stage: ActiveRideStage.onTrip,
          paymentMethod: 'apple_pay',
        ).toJson(),
      });
      expect(saved!.paymentMethod, 'apple_pay');
      final old = PersistedActiveRide.fromJson({
        ...const PersistedActiveRide(
          tripId: 'trp_o',
          stage: ActiveRideStage.onTrip,
        ).toJson(),
      });
      expect(old!.paymentMethod, isNull);
    },
  );

  test('next-trip and queued paths pass how the rider pays (source)', () {
    String read(String f) =>
        File('lib/presentation/driver/accept ride/$f').readAsStringSync();
    final next = read('accept_ride_trip_next.dart');
    final nextRide = next.substring(
      next.indexOf('AcceptRide _nextRideFor'),
      next.indexOf('PersistedActiveRide _snapshotForOffer'),
    );
    expect(nextRide, contains('paidByCash: offer.cash'));
    expect(nextRide, contains('paymentMethod: offer.paymentMethod'));
    final server = read('accept_ride_server_next.dart');
    expect(server, contains('cash: RadarOfferView.isCash(offer.payment)'));
    expect(server, contains('paymentMethod: offer.paymentMethod'));
    final ride = read('accept_ride.dart');
    expect(ride, contains('paidByCash: record.paidByCash'));
    final trip = read('accept_ride_trip.dart');
    // cardPayments.switchMethod: the method the ride is paid with NOW
    // (the server's newest projection, else the one it opened with).
    expect(
      trip.replaceAll(RegExp(r'\s+'), ''),
      contains(
        'paidByCard:isCardPaymentMethod('
        '_AcceptRidePayment(this)._paymentMethodNow',
      ),
    );
    expect(trip, isNot(contains('paidByCard: !widget.paidByCash')));
  });

  // v0.18.223 cardPayments.googlePay (owner 2026-12-14): Google Pay is back,
  // named and treated like Apple Pay (collect nothing).
  test('Google Pay: named like Apple Pay, paid by card, offer label', () {
    for (final language in ['sv', 'en', 'fr']) {
      DriverAppTexts.language = language;
      expect(paymentMethodText('google_pay'), 'Google Pay');
    }
    expect(isCardPaymentMethod('google_pay'), isTrue);
    expect(ZoneDefaults.paymentMethods, contains('google_pay'));
    final ride = OfferWire.parse(offer('google_pay'));
    expect(ride.paymentMethod, 'google_pay');
  });
}
