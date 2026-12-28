import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// contract.json#driverPayoutDetails.debt (openapi PayoutDebt): a payout
/// that pays last week's debt carries `breakdown.debt { amount < 0, state
/// fromLastWeek }` and "Payout.amount is not changed by it (the transfer
/// is Payout.amount - fromLastWeek - held shares)". What the driver is
/// shown as what he gets ("To be paid" / "Paid out") is the server's
/// transfer: Payout.amount less that debt.
///
/// The REAL flow: Wallet reads GET /driver/payouts, the driver opens the
/// week (GET /driver/payouts/week) and reads its bold total.
///
/// Fails before: the week detail (and its card) showed Payout.amount as
/// what he gets, the debt line −120,00 kr above it taken off nowhere, so
/// the shown total was 120 kr more than the transfer.
void main() {
  LiveDriverServices? live;
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };

  // Contract sum: Payout.amount = ridesAndTips + other − cashReceived
  // (+ settled debt) = 600 − 100 = 500 kr; last week's debt 120 kr is
  // netted from the transfer: he gets 380 kr.
  Map<String, dynamic> week({required bool paid}) => {
    'payoutId': 'PY-1',
    'driverId': 'D1',
    'amount': money(50000),
    'status': paid ? 'paid' : 'pending',
    'periodStart': '2026-12-07T00:00:00Z',
    'periodEnd': '2026-12-14T00:00:00Z',
    'createdAt': '2026-12-14T01:00:00Z',
    'source': 'weekly',
    'tripCount': 6,
    'lines': [],
    'summary': {'driverGets': money(60000), 'moveraGets': money(9000)},
    'breakdown': {
      'rides': money(55000),
      'tips': money(5000),
      'ridesAndTips': money(60000),
      'cashReceived': money(10000),
      'debt': {'amount': money(-12000), 'state': 'fromLastWeek'},
      'moveraGets': money(9000),
    },
    'adjustments': [],
    if (paid) 'paidAt': '2026-12-15T07:00:00Z',
    if (!paid) 'payoutDueLocal': '2026-12-21T08:00',
  };

  void serve(Map<String, dynamic> item) {
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    http.Response json(Object body, [int code = 200]) => http.Response(
      jsonEncode(body),
      code,
      headers: {'content-type': 'application/json'},
    );
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/driver/payouts/week')) return json(item);
      if (path.endsWith('/driver/payouts')) {
        return json({
          'items': [item],
          'nextCursor': null,
          'nextPayoutLocal': '2026-12-21T08:00',
        });
      }
      if (path.endsWith('/driver/earnings')) {
        return json({
          'currency': 'SEK',
          'currencies': ['SEK'],
          'periods': [],
        });
      }
      return json({'items': []});
    });
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    );
    live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: api,
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Money.zoneCurrency = 'SEK';
  });
  tearDown(() async {
    LiveDriverServices.instance = null;
    Money.forgetZone();
    await live?.dispose();
    live = null;
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  String textOf(WidgetTester tester, Finder f) {
    expect(f, findsOneWidget);
    return tester
        .widgetList<Text>(
          find.descendant(of: f, matching: find.byType(Text), matchRoot: true),
        )
        .map((t) => t.data ?? t.textSpan!.toPlainText())
        .join(' ');
  }

  test('what he gets = Payout.amount less the fromLastWeek debt', () {
    final p = DriverPayout.tryParse(week(paid: false))!;
    expect(p.amount.minorUnits, 50000);
    expect(p.toBePaid.minorUnits, 38000);
    // Other debt states never change what he gets.
    for (final (state, minor) in [('carried', -12000), ('settled', 3000)]) {
      final other = week(paid: false);
      (other['breakdown'] as Map)['debt'] = {
        'amount': money(minor),
        'state': state,
      };
      expect(DriverPayout.tryParse(other)!.toBePaid.minorUnits, 50000);
    }
  });

  for (final paid in [false, true]) {
    testWidgets('real flow: the ${paid ? 'paid' : 'waiting'} week that pays '
        'last week\'s debt shows what he gets with the debt taken off', (
      tester,
    ) async {
      await tester.runAsync(() => DriverLanguage.choose('en'));
      addTearDown(DriverLanguage.resetForTest);
      serve(week(paid: paid));
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(390 * 2, 1600 * 2);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: WalletScreen()));
      await settle(tester);
      final title = paid ? 'Paid out' : 'To be paid';
      final gets = const Money(minorUnits: 38000, currency: 'SEK').formatted;
      final card = find.byKey(
        const ValueKey<String>('wallet-week-row-2026-12-07T00:00:00.000Z'),
      );
      expect(
        textOf(
          tester,
          find.descendant(
            of: card,
            matching: find.byKey(const ValueKey<String>('wallet-week-payout')),
          ),
        ),
        gets,
      );
      // New design (wwal7): the row's status word beside the amount.
      expect(
        find.descendant(
          of: card,
          matching: find.text(paid ? 'Paid' : 'Waiting'),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      await settle(tester);
      expect(
        textOf(tester, find.byKey(const ValueKey<String>('wallet-week-debt'))),
        contains('120,00'),
      );
      expect(
        textOf(tester, find.byKey(const ValueKey<String>('wallet-week-total'))),
        '$title $gets',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    });
  }
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
