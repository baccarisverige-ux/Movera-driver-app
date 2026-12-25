import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/presentation/driver/my wallet/year_statement.dart';

/// Contract `driverIncomeYear.payee`: one row per payee the driver had in the
/// year and currency (himself and a company). Each row shows its own trips,
/// also on a day he drove for both. Fake values only.
Map<String, dynamic> _m(int minor) => {'amountMinor': minor, 'currency': 'SEK'};
Map<String, dynamic> _t(int rides, int net) => {
  'rides': rides,
  'grossFares': _m(net),
  'tips': _m(0),
  'bonuses': _m(0),
  'moveraCommission': _m(0),
  'netEarnings': _m(net),
  'cashCollectedByDriver': _m(0),
  'paidOutByMovera': _m(0),
};

Map<String, dynamic> _row({
  required String payeeId,
  required String kind,
  required String name,
  required int net,
  required String time,
  required bool trips,
}) => {
  'kind': kind,
  'payeeId': payeeId,
  'name': name,
  'orgNumber': null,
  'currency': 'SEK',
  if (kind == 'company') 'ownPartOnly': true,
  // A new optional field an app from today does not know.
  if (kind == 'driver')
    'unstampedCheck': {
      'entries': 1,
      'payouts': 0,
      'driverIds': ['drv_1'],
    },
  ..._t(1, net),
  'months': [
    {
      'month': '2025-01',
      ..._t(1, net),
      'days': [
        {
          'day': '2025-01-10',
          ..._t(1, net),
          if (trips)
            'trips': [
              {
                'localTime': '2025-01-10T$time',
                'tripId': 'trp_$payeeId',
                'lineKind': 'trip',
                'paymentMethod': 'card',
                ..._t(1, net),
              },
            ],
        },
      ],
    },
  ],
};

LiveIncomeStatement _source({String company = 'Test Taxi AB'}) =>
    LiveIncomeStatement(
      api: ApiClient(
        client: MockClient((request) async {
          final trips = request.url.queryParameters['detail'] == 'trips';
          return http.Response(
            jsonEncode({
              'year': 2025,
              'detail': request.url.queryParameters['detail'],
              'items': [
                _row(
                  payeeId: 'drv_1',
                  kind: 'driver',
                  name: 'Inc Test',
                  net: 10000,
                  time: '08:00',
                  trips: trips,
                ),
                _row(
                  payeeId: 'flt_1',
                  kind: 'company',
                  name: company,
                  net: 25000,
                  time: '17:00',
                  trips: trips,
                ),
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    );

void main() {
  final months = find.byKey(const ValueKey<String>('year-month-2025-01'));
  final days = find.byKey(const ValueKey<String>('year-day-2025-01-10'));

  Future<void> pump(WidgetTester tester, LiveIncomeStatement source) async {
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: YearStatementScreen(source: source, now: DateTime(2026, 2, 1)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('both rows are shown, each with its payee; a field the app does '
      'not know is ignored', (tester) async {
    await pump(tester, _source());
    expect(tester.takeException(), isNull);
    expect(find.text('Inc Test'), findsOneWidget);
    expect(find.textContaining('Test Taxi AB'), findsOneWidget);
    expect(months, findsNWidgets(2));
  });

  for (final company in ['Test Taxi AB', 'Inc Test']) {
    testWidgets('the same day in both rows: each shows only its own trips '
        '(company "$company")', (tester) async {
      await pump(tester, _source(company: company));
      await tester.tap(months.first);
      await tester.pumpAndSettle();
      await tester.tap(days);
      await tester.pumpAndSettle();
      expect(find.textContaining('trp_drv_1'), findsOneWidget);
      expect(find.textContaining('trp_flt_1'), findsNothing);

      // The other row's day opens and closes by itself.
      await tester.tap(months.last);
      await tester.pumpAndSettle();
      await tester.tap(days.last);
      await tester.pumpAndSettle();
      expect(find.textContaining('trp_drv_1'), findsOneWidget);
      expect(find.textContaining('trp_flt_1'), findsOneWidget);
      await tester.tap(days.first);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: days.last, matching: find.textContaining('trp_')),
        findsOneWidget,
      );
      expect(find.textContaining('trp_flt_1'), findsOneWidget);
    });
  }
}
