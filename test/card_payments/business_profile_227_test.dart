import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_active_trip.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';

/// Contract v0.18.227 step A BUSINESS-ALL-METHODS (owner 2026-12-15 option
/// A): a Business ride may be paid in the car. The driver app has no
/// Business logic: it reads only the trip's paymentMethod and the server's
/// cashToCollect, so a business pay-in-car trip shows the normal amount to
/// collect and a business card trip "Paid by card – collect nothing", exactly
/// as personal ones. A rideProfile field on the trip (the server sends none to
/// the driver today) changes nothing.
Map<String, Object?> _trip(String method, {String? profile}) => {
  'tripId': 'trp_business_1',
  'status': 'rider_onboard',
  'version': 6,
  'categoryId': 'economy',
  'paymentMethod': method,
  'rideProfile': ?profile,
  'acceptedAt': '2026-12-16T10:00:00Z',
  'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Sergels torg'},
  'dropoff': {'lat': 59.3143, 'lng': 18.0735, 'address': 'Medborgarplatsen'},
  'fare': {'amountMinor': 15000, 'currency': 'SEK'},
  'driverTotal': {'amountMinor': 12000, 'currency': 'SEK'},
  'cashToCollect': {
    'amountMinor': method == 'cash' ? 15000 : 0,
    'currency': 'SEK',
  },
};

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  tearDown(DriverAppTexts.reset);

  test('business pay-in-car trip: the normal cash to collect, as personal', () {
    final business = LiveActiveTrip.snapshotOf(
      _trip('cash', profile: 'business'),
    )!;
    final personal = LiveActiveTrip.snapshotOf(_trip('cash'))!;
    expect(business.paidByCash, isTrue);
    expect(isCardPaymentMethod(business.paymentMethod), isFalse);
    expect(business.cashToCollect, isNotNull);
    expect(business.cashToCollect, personal.cashToCollect);
    expect(business.paymentMethod, personal.paymentMethod);
  });

  for (final method in ['card', 'apple_pay', 'google_pay']) {
    test('business $method trip: paid, nothing to collect, as personal', () {
      final business = LiveActiveTrip.snapshotOf(
        _trip(method, profile: 'business'),
      )!;
      final personal = LiveActiveTrip.snapshotOf(_trip(method))!;
      expect(business.paidByCash, isFalse);
      expect(isCardPaymentMethod(business.paymentMethod), isTrue);
      expect(business.cashToCollect, isNull);
      expect(business.paymentMethod, personal.paymentMethod);
    });
  }

  testWidgets('business card trip: the sheet says collect nothing', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    final ride = LiveActiveTrip.snapshotOf(_trip('card', profile: 'business'))!;
    await tester.pumpWidget(
      _host(
        CashCollectSheet(
          fare: '150,00 kr',
          cash: '0,00 kr',
          riderName: 'Anna',
          live: true,
          paidByCard: isCardPaymentMethod(ride.paymentMethod),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
    expect(find.byKey(const ValueKey('cash-collect-case')), findsNothing);
  });

  testWidgets('business pay-in-car trip: the sheet shows the cash case', (
    tester,
  ) async {
    DriverAppTexts.language = 'en';
    final ride = LiveActiveTrip.snapshotOf(_trip('cash', profile: 'business'))!;
    await tester.pumpWidget(
      _host(
        CashCollectSheet(
          fare: '150,00 kr',
          cash: ride.cashToCollect ?? '',
          riderName: 'Anna',
          live: true,
          paidByCard: isCardPaymentMethod(ride.paymentMethod),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('cash-collect-case')), findsOneWidget);
    expect(find.text(tr.paidByCardCollectNothing), findsNothing);
  });
}
