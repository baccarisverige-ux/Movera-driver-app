import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_credit_harness.dart';

/// Contract v0.18.209 `moveraCredit.earnings` (Rules plan
/// LANE-B-JOB1-STEPS-S2.md D-4): `EarningsPeriod.moveraCredit` = Σ the
/// period's movera_credit entries (in `net`); the wallet shows it as a line
/// of the week, paid in the weekly payout. The server's number only.
void main() {
  final now = DateTime.now().toUtc();
  Map<String, dynamic> report({int? credit, int owesYou = 0}) => {
    'driverId': 'D1',
    'period': 'week',
    'currency': 'SEK',
    'currencies': ['SEK'],
    'periods': [
      {
        'periodStart': now.subtract(const Duration(days: 2)).toIso8601String(),
        'periodEnd': now.add(const Duration(days: 5)).toIso8601String(),
        'tripCount': 1,
        'gross': sek(25000),
        'commission': sek(0),
        'tips': sek(0),
        'adjustments': sek(0),
        'cashCollected': sek(20000),
        'net': sek(25000),
        'moveraCredit': ?(credit == null ? null : sek(credit)),
      },
    ],
    'moveraBalance': {'owedToMovera': sek(0), 'moveraOwesYou': sek(owesYou)},
  };

  test('EarningsWeek.moveraCredit: the period\'s credit as sent; null from '
      'an older server or another currency', () {
    expect(
      EarningsWeek.of(report(credit: 5000), DateTime.now()).moveraCredit,
      const Money(minorUnits: 5000, currency: 'SEK'),
    );
    expect(EarningsWeek.of(report(), DateTime.now()).moveraCredit, isNull);
    final euro = report(credit: 5000);
    ((euro['periods'] as List).single as Map)['moveraCredit'] = {
      'amountMinor': 5000,
      'currency': 'EUR',
    };
    expect(EarningsWeek.of(euro, DateTime.now()).moveraCredit, isNull);
  });

  group('wallet', () {
    late LiveDriverServices live;
    void serve(Map<String, dynamic> body) {
      final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/driver/earnings')) {
          return jsonAnswer(200, body);
        }
        return jsonAnswer(200, {'items': []});
      });
      live = LiveDriverServices(
        client: client,
        origin: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
        api: ApiClient(
          client: client,
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: tokens,
        ),
        location: NoGps(),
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
      await live.dispose();
    });

    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: WalletScreen()));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    // New design (wwal7): "Paid in your weekly payout." stands inside the
    // promotion row; it has its own key and its own check.
    String textOf(WidgetTester tester, String key) {
      final paidOut = find
          .descendant(
            of: find.byKey(const ValueKey<String>('wallet-credit-paid-out')),
            matching: find.byType(Text),
            matchRoot: true,
          )
          .evaluate()
          .map((e) => e.widget)
          .toSet();
      return tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(ValueKey<String>(key)),
              matching: find.byType(Text),
            ),
          )
          .where((t) => !paidOut.contains(t))
          .map((t) => t.data ?? '')
          .join(' ');
    }

    testWidgets('wallet_credit_line: the week shows Movera promotion '
        '+50,00 kr, paid in the weekly payout', (tester) async {
      serve(report(credit: 5000, owesYou: 5000));
      await open(tester);
      expect(
        textOf(tester, 'wallet-movera-credit'),
        'Movera promotion +50,00 kr',
      );
      expect(
        find.byKey(const ValueKey<String>('wallet-credit-paid-out')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('no credit in the week (older server): no line', (
      tester,
    ) async {
      serve(report());
      await open(tester);
      expect(
        find.byKey(const ValueKey<String>('wallet-movera-credit')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('wallet-cash-collected')),
        findsOneWidget,
      );
    });

    testWidgets('a reversal (negative credit) is shown with its sign', (
      tester,
    ) async {
      serve(report(credit: -5000));
      await open(tester);
      expect(
        textOf(tester, 'wallet-movera-credit'),
        'Movera promotion −50,00 kr',
      );
    });
  });
}
