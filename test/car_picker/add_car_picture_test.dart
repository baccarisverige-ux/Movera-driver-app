// Add car, driver new design (P3): the picture test at 393 x 852, English,
// put beside the approved picture wadd1.png (left screen) in the report.
// Example data only: the picture's Toyota Corolla 2023, White, DEF 456,
// Hybrid, picked from a small example catalogue.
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
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../vehicle/vehicles_fixtures.dart';

void main() {
  setUpAll(loadPictureFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CarCatalogueStore.instance.reset();
    DriverAppTexts.language = 'en';
  });
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('Add car 393 x 852 en, beside wadd1.png', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == CarCatalogueStore.path) {
          return http.Response(
            jsonEncode({
              'version': 1,
              'attribution': 'Example list.',
              'makes': [
                {
                  'makeId': 'toyota',
                  'name': 'Toyota',
                  'models': [
                    {'modelId': 'toyota.corolla', 'name': 'Corolla'},
                  ],
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 503);
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: AddCarScreen(
          account: DriverAccountSession(
            repository: DriverAccountRepository(api),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final (field, option) in [
      ('car-make', 'car-option-toyota'),
      ('car-model', 'car-option-toyota.corolla'),
    ]) {
      await tester.tap(find.byKey(ValueKey(field)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(option)));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byKey(const ValueKey('car-year')), '2023');
    await tester.enterText(find.byKey(const ValueKey('car-seats')), '4');
    await tester.enterText(find.byKey(const ValueKey('car-color')), 'White');
    await tester.enterText(find.byKey(const ValueKey('car-plate')), 'DEF 456');
    await tester.tap(find.byKey(const ValueKey('car-fuel-hybrid')));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(AddCarScreen),
      matchesGoldenFile('goldens/add_car_393x852_en.png'),
    );
  });
}
