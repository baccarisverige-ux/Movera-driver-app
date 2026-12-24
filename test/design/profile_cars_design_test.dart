import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/contact_change_screen.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/vehicles/live_vehicles_screen.dart';
import 'package:movera/presentation/driver/vehicles/vehicles.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

/// Profile, Vehicles and Add car in the new design (approved pictures
/// wprof1, wveh3 and wadd1), and that what they do is as before.
Map<String, Object?> _car(
  String id,
  String make,
  String model,
  int year,
  String plate,
  String color,
  int seats,
  List<String> types, {
  String? driver,
  bool? active,
  bool inUse = false,
}) => {
  'vehicleId': id,
  'make': make,
  'model': model,
  'year': year,
  'color': color,
  'plate': plate,
  'seats': seats,
  'categoryIds': types,
  'status': 'approved',
  'driverId': driver,
  'active': active,
  'inUse': inUse,
  'version': 1,
};

final _cars = [
  _car(
    'v1',
    'Mercedes-Benz',
    'E 220',
    2022,
    'ABC 123',
    'Black',
    4,
    ['economy', 'comfort'],
    driver: 'd1',
    active: true,
  ),
  _car('v2', 'Toyota', 'Corolla', 2023, 'DEF 456', 'White', 4, ['economy']),
  _car(
    'v3',
    'Volkswagen',
    'Caravelle',
    2021,
    'GHJ 789',
    'Black',
    8,
    ['xl'],
    driver: 'd2',
    active: false,
    inUse: true,
  ),
];

DriverAccountSession _session(List<http.Request> seen, {bool owner = true}) {
  http.Response ok(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
  return DriverAccountSession(
    repository: DriverAccountRepository(
      ApiClient(
        client: MockClient((request) async {
          seen.add(request);
          return switch ('${request.method} ${request.url.path}') {
            'GET /api/v1/driver/vehicles' => ok({'items': _cars}),
            'POST /api/v1/driver/vehicles' => ok(_cars[1], 201),
            _ => ok({
              'code': 'unavailable',
              'message': 'down',
              'requestId': 'x',
              'retryable': true,
            }, 503),
          };
        }),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    ),
  )..replace(
    DriverAccount.fromJson({
      'driverId': 'd1',
      'accountStatus': 'active',
      'firstName': 'Eva',
      'lastName': 'Exempel',
      'version': 1,
      'country': 'SE',
      'email': 'namn@example.test',
      'emailVerified': true,
      'vehicleId': 'v1',
      'fleet': {
        'fleetId': 'f1',
        'name': 'Exempel Taxi AB',
        'role': owner ? 'owner' : 'member',
        'status': 'approved',
        'version': 1,
      },
    }),
  );
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(loadDesignFonts);
  late DriverRuntimeConfig before;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    before = DriverRuntimeConfig.current;
    CarCatalogueStore.instance.reset();
  });
  tearDown(() {
    DriverRuntimeConfig.current = before;
    DriverAppTexts.language = 'en';
  });

  Widget profile(List<http.Request> seen) {
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      authRequired: true,
    );
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    return DriverRuntimeScope(
      session: controller,
      homeBuilder: () => const SizedBox(),
      account: _session(seen),
      child: const DriverProfile(),
    );
  }

  testWidgets('Profile (wprof1)', (t) async {
    final key = await pumpDesignPage(t, profile([]));
    await _settle(t);
    await designShot(t, key, 'wprof1-built');
    expect(find.text('Mercedes-Benz E 220 · ABC 123'), findsOneWidget);
    for (final (row, page) in [
      (tr.contactChangePhone, ContactChangeScreen),
      (tr.myFleet, MyFleetScreen),
      (tr.vehicles, DriverVehicles),
    ]) {
      await t.tap(find.text(row));
      await t.pumpAndSettle();
      expect(find.byType(page), findsOneWidget, reason: row);
      await t.tap(find.byTooltip(tr.back).last);
      await t.pumpAndSettle();
    }
    // Live: the words about his account, not about the demo's data.
    await t.scrollUntilVisible(_key('profile-logout'), 200);
    await t.tap(_key('profile-logout'));
    await t.pumpAndSettle();
    expect(find.text(ptr.profLogOutLive), findsOneWidget);
    expect(find.text(ptr.profLogOutClears), findsNothing);
    await designShot(t, key, 'logout-built');
    await t.tap(find.text(tr.stay));
    await t.pumpAndSettle();
    expect(find.byType(DriverProfile), findsOneWidget);
  });

  testWidgets('Vehicles (wveh3)', (t) async {
    final seen = <http.Request>[];
    final key = await pumpDesignPage(
      t,
      LiveVehiclesScreen(account: _session(seen)),
    );
    await _settle(t);
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await _settle(t);
    await designShot(t, key, 'wveh3-built');
    expect(find.text(tr.fleetYourCar), findsOneWidget);
    expect(_key('car-pick-v1'), findsNothing);
    expect(t.widget<MoveraButton>(_key('car-pick-v2')).onTap, isNotNull);
    expect(_key('car-in-use-v3'), findsOneWidget);
    expect(_key('car-pick-v3'), findsNothing);
    await t.tap(_key('vehicles-add'));
    await t.pumpAndSettle();
    expect(find.byType(AddCarScreen), findsOneWidget);
  });

  testWidgets('Vehicles: a member has the X, not the plus', (t) async {
    await pumpDesignPage(
      t,
      LiveVehiclesScreen(account: _session([], owner: false)),
    );
    await _settle(t);
    expect(_key('vehicles-add'), findsNothing);
    expect(_key('movera-page-close'), findsOneWidget);
  });

  testWidgets('Add car (wadd1)', (t) async {
    final seen = <http.Request>[];
    final key = await pumpDesignPage(
      t,
      AddCarScreen(account: _session(seen), onAdded: (_, _) {}),
    );
    await _settle(t);
    for (final (field, text) in [
      ('car-make', 'Toyota'),
      ('car-model', 'Corolla'),
      ('car-year', '2023'),
      ('car-color', 'White'),
      ('car-plate', 'DEF 456'),
    ]) {
      await t.enterText(_key(field), text);
    }
    await t.pump();
    await t.tap(_key('car-fuel-hybrid'));
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(t);
    await designShot(t, key, 'wadd1-built');
    await t.tap(_key('car-save'));
    await _settle(t);
    final body =
        jsonDecode(seen.lastWhere((r) => r.method == 'POST').body) as Map;
    expect(body['make'], 'Toyota');
    expect(body['year'], 2023);
    expect(body['fuel'], 'hybrid');
    expect(body['seats'], 4);
  });

  // In every language, on the smallest phone, with the largest text.
  for (final language in ['en', 'fr', 'sv']) {
    for (final (name, page) in [
      ('Profile', () => profile([])),
      ('Vehicles', () => LiveVehiclesScreen(account: _session([]))),
      ('Add car', () => AddCarScreen(account: _session([]))),
    ]) {
      testWidgets('$name, $language, text 3.12', (t) async {
        DriverAppTexts.language = language;
        await pumpDesignPage(t, page());
        t.view.physicalSize = const Size(320, 568);
        t.platformDispatcher.textScaleFactorTestValue = 3.12;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await _settle(t);
        for (var i = 0; i < 12; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -400));
          await t.pump(const Duration(milliseconds: 60));
        }
        expect(t.takeException(), isNull);
      });
    }
  }
}
