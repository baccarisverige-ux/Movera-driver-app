// Add car, driver new design (P3): the handlers stay. Back and X leave the
// page; a complete form sends the same POST as before and hands the car on.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<http.Request> seen;
  DriverAccountSession session() => DriverAccountSession(
    repository: DriverAccountRepository(
      ApiClient(
        client: MockClient((r) async {
          seen.add(r);
          if (r.method == 'POST') {
            final b = jsonDecode(r.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'vehicleId': 'v1',
                ...b,
                'categoryIds': <String>[],
                'status': 'pending',
                'version': 1,
              }),
              201,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('{}', 503);
        }),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    ),
  );

  setUp(() {
    seen = [];
    SharedPreferences.setMockInitialValues({});
    CarCatalogueStore.instance.reset();
    DriverAppTexts.language = 'en';
  });

  Future<void> open(WidgetTester tester, Widget page) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(
              c,
            ).push(MaterialPageRoute<void>(builder: (_) => page)),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  for (final (name, finder) in [
    ('Back', () => find.byTooltip(tr.back)),
    ('X', () => find.byTooltip(tr.close)),
  ]) {
    testWidgets('$name leaves Add car', (tester) async {
      await open(tester, AddCarScreen(account: session()));
      expect(find.byType(AddCarScreen), findsOneWidget);
      await tester.tap(finder());
      await tester.pumpAndSettle();
      expect(find.byType(AddCarScreen), findsNothing);
    });
  }

  testWidgets('a complete form sends the car and hands it on', (tester) async {
    Object? added;
    await open(
      tester,
      AddCarScreen(account: session(), onAdded: (v, _) => added = v),
    );
    for (final (k, v) in [
      ('car-make', 'Toyota'),
      ('car-model', 'Corolla'),
      ('car-year', '2023'),
      ('car-seats', '4'),
      ('car-color', 'White'),
      ('car-plate', 'DEF456'),
    ]) {
      await tester.enterText(find.byKey(ValueKey(k)), v);
    }
    await tester.tap(find.byKey(const ValueKey('car-fuel-hybrid')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('car-save')));
    await tester.pumpAndSettle();
    final post = seen.singleWhere((r) => r.method == 'POST');
    final body = jsonDecode(post.body) as Map<String, dynamic>;
    expect(body['make'], 'Toyota');
    expect(body['plate'], 'DEF456');
    expect(added, isNotNull);
  });
}
