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
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/recent_payouts.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// DRIVER-WALLET-PAYOUT-DETAILS fixes, through the real Wallet screen fed
/// by a mock server:
/// C. a week with `breakdown` keeps its per-trip Movera parts
///    (`moveraCredit.payoutParts`, `Payout.moveraParts`) on the card and
///    in the week detail (before: dropped when breakdown was present);
/// D. ‹ to a week the server sent without `breakdown` (an older payout)
///    shows the week, never a crash (before: `breakdown!` threw);
/// E. the week refresh sends the week's currency (contract weekRead
///    "Optional currency=SEK|EUR|TND"; before: periodStart only).
void main() {
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };

  Map<String, dynamic> week(
    String start,
    String end, {
    bool breakdown = true,
    bool parts = true,
  }) => {
    'payoutId': 'PY-$start',
    'driverId': 'D1',
    'amount': money(22900),
    'status': 'pending',
    'periodStart': '${start}T00:00:00Z',
    'periodEnd': '${end}T00:00:00Z',
    'createdAt': '${end}T01:00:00Z',
    'source': 'weekly',
    'tripCount': 4,
    'lines': [],
    if (breakdown)
      'breakdown': {
        'rides': money(30000),
        'tips': money(1000),
        'ridesAndTips': money(31000),
        'cashReceived': money(5000),
        'moveraGets': money(3100),
      },
    if (parts)
      'moveraParts': [
        {
          'tripId': 'T1',
          'endedAt': '2026-12-09T14:05:00Z',
          'receiptNumber': 'SE-2026-000123',
          'amount': money(1500),
        },
        {
          'tripId': 'T1',
          'endedAt': '2026-12-09T14:05:00Z',
          'receiptNumber': 'SE-2026-000123',
          'amount': money(-1500),
        },
      ],
  };

  late LiveDriverServices live;
  final asked = <Uri>[];

  void serve(List<Map<String, dynamic>> items) {
    asked.clear();
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    http.Response json(Object body, [int code = 200]) => http.Response(
      jsonEncode(body),
      code,
      headers: {'content-type': 'application/json'},
    );
    final client = MockClient((request) async {
      asked.add(request.url);
      final path = request.url.path;
      if (path.endsWith('/driver/payouts/week')) {
        final start = request.url.queryParameters['periodStart']!;
        final hit = items.where(
          (w) => DateTime.parse(
            w['periodStart'] as String,
          ).isAtSameMomentAs(DateTime.parse(start)),
        );
        return hit.isEmpty ? json({'code': 'not_found'}, 404) : json(hit.first);
      }
      if (path.endsWith('/driver/payouts')) {
        return json({'items': items, 'nextCursor': null});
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
    await live.dispose();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.runAsync(() => DriverLanguage.choose('en'));
    addTearDown(DriverLanguage.resetForTest);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(390 * 2, 1600 * 2);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: WalletScreen()));
    await settle(tester);
  }

  Future<void> tapWeek(WidgetTester tester, String start) async {
    final card = find.byKey(
      ValueKey<String>('wallet-week-row-${start}T00:00:00.000Z'),
    );
    await tester.ensureVisible(card);
    await tester.tap(card);
    await settle(tester);
  }

  const parts = ValueKey<String>('wallet-payout-movera-parts');

  testWidgets('C: a week with breakdown keeps its per-trip Movera parts '
      '(card and week detail)', (tester) async {
    serve([week('2026-12-07', '2026-12-14')]);
    await open(tester);
    // The week is a wallet row (breakdown) …
    expect(
      find.byKey(const ValueKey('wallet-week-row-2026-12-07T00:00:00.000Z')),
      findsOneWidget,
    );
    // … and, in the new design (wall2 9), Recent payouts lists its Movera
    // parts row by row, where the week card did.
    await tester.tap(find.byKey(const ValueKey('wallet-see-more-payouts')));
    await settle(tester);
    expect(find.byType(RecentPayoutsScreen), findsOneWidget);
    expect(find.byKey(parts), findsOneWidget);
    expect(find.byKey(const ValueKey('wallet-payout-movera-part-0')), findsOne);
    expect(find.byKey(const ValueKey('wallet-payout-movera-part-1')), findsOne);
    expect(find.textContaining('SE-2026-000123'), findsNWidgets(2));
    final row = find.byKey(
      const ValueKey('payouts-week-2026-12-07T00:00:00.000Z'),
    );
    await tester.tap(
      find.descendant(of: row, matching: find.byType(MoveraMoneyRow)),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey('wallet-week-range')), findsOneWidget);
    expect(find.byKey(parts), findsOneWidget);
    expect(find.textContaining('SE-2026-000123'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('D: ‹ to an older week without breakdown shows the week, '
      'no crash', (tester) async {
    serve([
      week('2026-12-07', '2026-12-14'),
      week('2026-11-30', '2026-12-07', breakdown: false),
    ]);
    await open(tester);
    await tapWeek(tester, '2026-12-07');
    await tester.tap(find.byKey(const ValueKey('wallet-week-older')));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('wallet-week-range')), findsOneWidget);
    expect(find.byKey(const ValueKey('wallet-week-total')), findsOneWidget);
    expect(find.textContaining('229,00 kr'), findsWidgets);
    // Its Movera parts too (the only lines the server sent).
    expect(find.byKey(parts), findsOneWidget);
  });

  testWidgets('E: the week refresh sends the week\'s currency', (tester) async {
    serve([week('2026-12-07', '2026-12-14')]);
    await open(tester);
    await tapWeek(tester, '2026-12-07');
    final reads = asked.where((u) => u.path.endsWith('/driver/payouts/week'));
    expect(reads, isNotEmpty);
    for (final u in reads) {
      expect(u.queryParameters['periodStart'], '2026-12-07T00:00:00.000Z');
      expect(u.queryParameters['currency'], 'SEK');
    }
    expect(tester.takeException(), isNull);
  });
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
