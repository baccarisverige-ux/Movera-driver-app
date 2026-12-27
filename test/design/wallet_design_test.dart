import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/presentation/driver/my%20wallet/recent_payouts.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Wallet in the new design (P4, approved picture wwal7) and Recent
/// payouts (wall2 9): the same reads and handlers, every amount the
/// server's, the picture beside the approved one.
void main() {
  setUpAll(loadDesignFonts);

  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  final now = DateTime.now().toUtc();

  Map<String, dynamic> week(
    String start,
    String end, {
    required int payout,
    bool paid = true,
    String? paidAt,
  }) => {
    'payoutId': 'PY-$start',
    'driverId': 'D1',
    'amount': money(payout),
    'status': paid ? 'paid' : 'pending',
    'periodStart': '${start}T00:00:00Z',
    'periodEnd': '${end}T00:00:00Z',
    'createdAt': '${end}T01:00:00Z',
    'source': 'weekly',
    'tripCount': 30,
    'lines': [],
    'breakdown': {
      'rides': money(payout),
      'tips': money(0),
      'ridesAndTips': money(payout),
      'cashReceived': money(0),
      'moveraGets': money(payout ~/ 5),
    },
    'adjustments': [],
    'paidAt': ?paidAt,
  };

  final weeks = [
    week(
      '2026-12-14',
      '2026-12-21',
      payout: 621500,
      paidAt: '2026-12-21T07:00:00Z',
    ),
    week(
      '2026-12-07',
      '2026-12-14',
      payout: 590400,
      paidAt: '2026-12-14T07:00:00Z',
    ),
    week(
      '2026-11-30',
      '2026-12-07',
      payout: 450225,
      paidAt: '2026-12-07T07:00:00Z',
    ),
  ];

  late LiveDriverServices live;

  void serve({bool owes = true, Map<String, dynamic>? account}) {
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    http.Response json(Object body, [int code = 200]) => http.Response(
      jsonEncode(body),
      code,
      headers: {'content-type': 'application/json'},
    );
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/driver/payouts/week')) {
        return json({'code': 'x'}, 404);
      }
      if (path.endsWith('/driver/payouts')) {
        return json({
          'items': weeks,
          'nextCursor': null,
          'nextPayoutLocal': '2026-12-28T08:00',
        });
      }
      if (path.endsWith('/driver/payout-account')) {
        return json(
          account ??
              {
                'status': 'active',
                'heldBalance': money(0),
                'nextPayoutAt': null,
              },
        );
      }
      if (path.endsWith('/driver/earnings')) {
        return json({
          'driverId': 'D1',
          'period': 'week',
          'currency': 'SEK',
          'currencies': ['SEK'],
          'periods': [
            {
              'periodStart': now
                  .subtract(const Duration(days: 2))
                  .toIso8601String(),
              'periodEnd': now.add(const Duration(days: 5)).toIso8601String(),
              'tripCount': 3,
              'gross': money(600000),
              'commission': money(114000),
              'tips': money(0),
              'adjustments': money(0),
              'cashCollected': money(124000),
              'net': money(486000),
            },
          ],
          'moveraBalance': {
            'owedToMovera': money(owes ? 24800 : 0),
            'moveraOwesYou': money(0),
          },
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
    await live.dispose();
  });

  Future<GlobalKey> open(WidgetTester t) async {
    serve();
    final key = await pumpDesignPage(t, const WalletScreen());
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    return key;
  }

  testWidgets('the picture (393 x 852, en): wwal7', (t) async {
    final key = await open(t);
    expect(find.text('4 860,00 kr'), findsOneWidget);
    expect(find.text('See more payouts'), findsOneWidget);
    expect(find.text('248,00 kr'), findsOneWidget);
    expect(find.text('1 240,00 kr'), findsOneWidget);
    // The two latest weeks, the amount the week card showed (toBePaid).
    expect(find.text('6 215,00 kr'), findsOneWidget);
    expect(find.text('5 904,00 kr'), findsOneWidget);
    expect(find.text('4 502,25 kr'), findsNothing);
    expect(find.text('Bank added'), findsOneWidget);
    expect(find.byKey(const ValueKey('wallet-next-payout')), findsOneWidget);
    // T17 (APPROVED-driver-wallet-no-car.png): no car and no point under
    // the card; the next payout line stands 13 pt under it.
    expectNoCarMascot(t);
    final card = find.descendant(
      of: find.byType(WalletHero),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == Colors.white,
      ),
    );
    expect(card, findsOneWidget);
    final next = find.descendant(
      of: find.byType(WalletHero),
      matching: find.byKey(const ValueKey('wallet-next-payout')),
    );
    expect(
      t.getTopLeft(next).dy - t.getBottomLeft(card).dy,
      closeTo(WalletHero.gapUnderCard, 0.5),
    );
    await designShot(t, key, 'wwal7-built');
  });

  testWidgets('See more payouts lists every week; a week opens its page', (
    t,
  ) async {
    final key = await open(t);
    await t.tap(find.byKey(const ValueKey('wallet-see-more-payouts')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(RecentPayoutsScreen), findsOneWidget);
    expect(find.text('Recent payouts'), findsOneWidget);
    expect(find.text('4 502,25 kr'), findsOneWidget);
    await designShot(t, key, 'wall2-9-built');
    await t.tap(find.text('7 – 13 Dec').last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(PayoutWeekScreen), findsOneWidget);
    t.takeException();
  });

  testWidgets('owed → Pay Movera; bank row → My bank; year statement', (
    t,
  ) async {
    await open(t);
    await t.tap(find.byKey(const ValueKey('wallet-pay-movera')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(PayMoveraScreen), findsOneWidget);
    Navigator.of(t.element(find.byType(PayMoveraScreen))).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));

    await t.scrollUntilVisible(find.text('Payout account'), 100);
    await t.tap(find.text('Payout account'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(MyBank), findsOneWidget);
    Navigator.of(t.element(find.byType(MyBank))).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));

    await t.scrollUntilVisible(
      find.byKey(const ValueKey('wallet-year-statement')),
      100,
    );
    await t.tap(find.byKey(const ValueKey('wallet-year-statement')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(YearStatementScreen), findsOneWidget);
    t.takeException();
  });

  testWidgets('payout week (wall2 10): the picture; ‹ › and Other open', (
    t,
  ) async {
    serve();
    final pictured = {
      ...week(
        '2026-12-07',
        '2026-12-14',
        payout: 398600,
        paidAt: '2026-12-21T07:00:00Z',
      ),
      'tripCount': 38,
      'breakdown': {
        'rides': money(390100),
        'tips': money(8500),
        'ridesAndTips': money(398600),
        'other': money(6000),
        'cashReceived': money(6000),
        'moveraGets': money(81900),
      },
      'adjustments': [
        {
          'adjustmentId': 'ADJ1',
          'type': 'bonus',
          'amount': money(6000),
          'label': 'Weekend bonus',
        },
      ],
    };
    final items = [
      DriverPayout.tryParse(weeks[0])!,
      DriverPayout.tryParse(pictured)!,
    ];
    final key = await pumpDesignPage(
      t,
      PayoutWeekScreen(weeks: items, index: 1),
    );
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Payout'), findsOneWidget);
    expect(find.text('3 986,00 kr'), findsNWidgets(2));
    expect(find.text('38 trips'), findsOneWidget);
    expect(find.text('3 901,00 kr'), findsOneWidget);
    expect(find.text('+60,00 kr'), findsOneWidget);
    expect(find.text('−60,00 kr'), findsOneWidget);
    // Movera's fee as today: no sign, outside the sum.
    expect(find.text('819,00 kr'), findsOneWidget);
    await designShot(t, key, 'wall2-10-built');
    await t.tap(find.byKey(const ValueKey('wallet-week-other-toggle')));
    await t.pump();
    expect(find.byKey(const ValueKey('wallet-week-adj-ADJ1')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('wallet-week-newer')));
    await t.pump();
    expect(find.text('14 Dec – 20 Dec'), findsOneWidget);
    t.takeException();
  });

  testWidgets('Pay Movera (wall2 12): the picture; Copy and pay by card', (
    t,
  ) async {
    serve();
    var started = 0;
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final key = await pumpDesignPage(
      t,
      PayMoveraScreen(
        load: () async => PayMovera.of({
          'enabled': true,
          'owedToMovera': money(23840),
          'reference': 'drv_01EX-202612',
          'payLink': 'https://pay.example/MOVERA1',
          'minAmount': money(0),
          'stripe': true,
        }),
        startCard: () async {
          started++;
          throw StateError('no card in the design test');
        },
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('You owe Movera'), findsOneWidget);
    expect(find.text('238,40 kr'), findsNWidgets(2));
    expect(find.text('drv_01EX-202612'), findsOneWidget);
    expect(find.text('Pay 238,40 kr by card'), findsOneWidget);
    await designShot(t, key, 'wall2-12-built');
    await t.tap(find.byKey(const ValueKey('pay-movera-copy-reference')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(copied, ['drv_01EX-202612']);
    expect(find.text('Copied'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('pay-movera-card-button')));
    await t.pump();
    expect(started, 1);
    t.takeException();
  });

  for (final added in [false, true]) {
    testWidgets('My bank (wban1, ${added ? 'bank added' : 'no bank'})', (
      t,
    ) async {
      serve(
        account: added
            ? {
                'status': 'active',
                'heldBalance': money(0),
                'nextPayoutAt': '2026-12-28T08:00:00Z',
              }
            : {
                'status': 'none',
                'heldBalance': money(124050),
                'nextPayoutAt': null,
              },
      );
      final key = await pumpDesignPage(t, const MyBank());
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump();
      expect(find.text('My bank'), findsOneWidget);
      if (added) {
        expect(
          find.text('Bank added: card rides are paid every week'),
          findsOneWidget,
        );
        expect(find.text('Next payout'), findsOneWidget);
        expect(find.text('28 Dec 2026'), findsOneWidget);
      } else {
        expect(find.text('Add bank to get paid'), findsOneWidget);
        expect(find.text('Waiting for you'), findsOneWidget);
        expect(find.text('1 240,50 kr'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('payout-add-bank-button')),
          findsOneWidget,
        );
      }
      await designShot(
        t,
        key,
        added ? 'wban1-right-built' : 'wban1-left-built',
      );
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
