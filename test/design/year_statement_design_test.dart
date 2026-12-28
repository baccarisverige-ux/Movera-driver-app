import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';

import 'design_pages_harness.dart';

/// Year statement in the new design (P4, approved picture wall2 11): the
/// same read, totals, months, Share; every amount the server's.
void main() {
  setUpAll(loadDesignFonts);

  Map<String, dynamic> m(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  Map<String, dynamic> totals() => {
    'rides': 1024,
    'grossFares': m(22130000),
    'tips': m(321000),
    'bonuses': m(220000),
    'adjustments': m(0),
    'pickupPay': m(0),
    'feeShare': m(0),
    'moveraCommission': m(4426000),
    'moveraFees': m(0),
    'netEarnings': m(18245000),
    'cashCollectedByDriver': m(1840000),
    'paidOutByMovera': m(16405000),
  };

  ApiClient api(List<Uri> asked) => ApiClient(
    client: MockClient((request) async {
      asked.add(request.url);
      final year = int.parse(request.url.queryParameters['year']!);
      return http.Response(
        jsonEncode({
          'year': year,
          'detail': request.url.queryParameters['detail'],
          'items': [
            {
              'kind': 'driver',
              'payeeId': 'drv_1',
              'name': 'Ali Karimi',
              'orgNumber': null,
              'address': null,
              'country': 'SE',
              'currency': 'SEK',
              'bank': null,
              'driverIds': ['drv_1'],
              ...totals(),
              'quarters': [
                {'quarter': 4, ...totals()},
              ],
              'months': [
                {'month': '$year-12', ...totals(), 'days': []},
              ],
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );

  testWidgets('the picture (393 x 852, en): wall2 11; ‹ › read the year', (
    t,
  ) async {
    final asked = <Uri>[];
    final key = await pumpDesignPage(
      t,
      YearStatementScreen(
        source: LiveIncomeStatement(api: api(asked)),
        now: DateTime(2027, 2, 1),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('182 450,00 kr'), findsWidgets);
    expect(find.text('1024 rides'), findsOneWidget);
    // Movera's fee as before: the server's number, no sign.
    expect(find.text('44 260,00 kr'), findsOneWidget);
    expect(find.text('164 050,00 kr'), findsOneWidget);
    expect(
      find.text('What Movera reports to the tax office for 2026'),
      findsOneWidget,
    );
    await designShot(t, key, 'wall2-11-built');
    await t.tap(find.byKey(const ValueKey('year-statement-older')));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump();
    expect(asked.last.queryParameters['year'], '2025');
    expect(find.text('2025'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('year-statement-newer')));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump();
    expect(asked.last.queryParameters['year'], '2026');
    // This year (2027) is the newest the menu offered: then › is off.
    await t.tap(find.byKey(const ValueKey('year-statement-newer')));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump();
    expect(asked.last.queryParameters['year'], '2027');
    final reads = asked.length;
    await t.tap(find.byKey(const ValueKey('year-statement-newer')));
    await t.pump();
    expect(asked.length, reads);
    expect(find.byKey(const ValueKey('year-statement-share')), findsOneWidget);
  });
}
