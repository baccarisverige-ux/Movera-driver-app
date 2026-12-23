import 'dart:convert';
import 'dart:io';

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

/// Owner 2026-12-23 (ANSWERS 19:25): the car list of this phone is older
/// than the server's (contract.json#carCatalogue.vehicleIds: a makeId that
/// is gone is 400 unknown_make, a modelId that is not the make's is
/// unknown_model). The app reads the list again, empties make and model,
/// and says that the list was renewed; never "could not add the car".
final _catalogueJson =
    (jsonDecode(
              File('contracts/fixtures/car_catalogue.json').readAsStringSync(),
            )
            as Map<String, dynamic>)['catalogue']
        as Map<String, dynamic>;

void main() {
  late List<http.Request> seen;
  late List<String> refusals;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  DriverAccountSession session() {
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final client = MockClient((request) async {
      seen.add(request);
      final key = '${request.method} ${request.url.path}';
      if (key == 'GET ${CarCatalogueStore.path}') {
        return json(200, _catalogueJson);
      }
      if (key == 'POST /api/v1/driver/vehicles') {
        if (refusals.isNotEmpty) {
          return json(400, {
            'code': 'invalid_request',
            'message': 'No.',
            'requestId': 'x',
            'retryable': false,
            'reason': refusals.removeAt(0),
          });
        }
        final b = jsonDecode(request.body) as Map<String, dynamic>;
        return json(201, {
          'vehicleId': 'v1',
          'make': b['make'],
          'model': b['model'],
          'year': b['year'],
          'color': b['color'],
          'plate': b['plate'],
          'seats': b['seats'],
          'categoryIds': <String>[],
          'status': 'pending',
          'version': 1,
        });
      }
      return json(503, {
        'code': 'unavailable',
        'message': 'down',
        'requestId': 'x',
        'retryable': true,
      });
    });
    return DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: client,
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: tokens,
        ),
      ),
    );
  }

  int catalogueReads() => seen
      .where((r) => r.method == 'GET' && r.url.path == CarCatalogueStore.path)
      .length;

  Future<void> pick(WidgetTester tester, String field, String option) async {
    await tester.tap(find.byKey(ValueKey(field)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(option)));
    await tester.pumpAndSettle();
  }

  Future<void> fillRest(WidgetTester tester) async {
    await tester.enterText(find.byKey(const ValueKey('car-year')), '2022');
    await tester.enterText(find.byKey(const ValueKey('car-color')), 'Svart');
    await tester.enterText(find.byKey(const ValueKey('car-plate')), 'ABC123');
    await tester.pump();
    final fuel = find.byKey(const ValueKey('car-fuel-hybrid'));
    await tester.ensureVisible(fuel);
    await tester.tap(fuel);
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('car-save'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  for (final reason in const ['unknown_make', 'unknown_model']) {
    for (final language in const ['sv', 'fr', 'en']) {
      testWidgets('$language, $reason: the list is read again, make and '
          'model are empty, the words say the list was renewed', (
        tester,
      ) async {
        seen = [];
        refusals = [reason];
        CarCatalogueStore.instance.reset();
        SharedPreferences.setMockInitialValues({});
        DriverAppTexts.language = language;
        addTearDown(() => DriverAppTexts.language = 'en');
        await tester.binding.setSurfaceSize(const Size(400, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            home: AddCarScreen(account: session(), onAdded: (_, _) {}),
          ),
        );
        await tester.pumpAndSettle();
        await pick(tester, 'car-make', 'car-option-volkswagen');
        await pick(tester, 'car-model', 'car-option-volkswagen.golf');
        await fillRest(tester);
        await save(tester);

        expect(catalogueReads(), 2, reason: 'the list is read again');
        expect(find.text(tr.fleetCouldNotAddCar), findsNothing);
        expect(find.text(tr.fleetCarListRenewed), findsOneWidget);
        expect(find.text('Volkswagen'), findsNothing, reason: 'make emptied');
        expect(find.text('Golf'), findsNothing, reason: 'model emptied');

        // Picked again from the renewed list, the car goes in.
        await pick(tester, 'car-make', 'car-option-volvo');
        await pick(tester, 'car-model', 'car-option-volvo.v60');
        await save(tester);
        final post =
            jsonDecode(seen.lastWhere((r) => r.method == 'POST').body)
                as Map<String, dynamic>;
        expect(post['makeId'], 'volvo');
        expect(post['modelId'], 'volvo.v60');
      });
    }
  }
}
