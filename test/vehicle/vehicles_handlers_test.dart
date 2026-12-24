// Vehicles, driver new design (P3): the handlers do the same as before the
// new look. The owner's + opens Add car; a member has no +; "Choose this
// car" sends that car; the driver's own car and a car in use have no
// button; Back leaves.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/vehicles/live_vehicles_screen.dart';

import 'vehicles_fixtures.dart';

void main() {
  setUp(() => DriverAppTexts.language = 'en');

  Future<void> open(WidgetTester tester, Widget screen) async {
    await tester.binding.setSurfaceSize(const Size(393, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('owner: + opens Add car; Back leaves', (tester) async {
    await open(tester, LiveVehiclesScreen(account: pictureSession()));
    await tester.tap(find.byKey(const ValueKey('vehicles-add')));
    await tester.pumpAndSettle();
    expect(find.byType(AddCarScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(LiveVehiclesScreen), findsOneWidget);
    await tester.tap(find.byTooltip(tr.back));
    await tester.pumpAndSettle();
    expect(find.byType(LiveVehiclesScreen), findsNothing);
  });

  testWidgets('member: no +; the free car is chosen with one request', (
    tester,
  ) async {
    final seen = <http.Request>[];
    await open(
      tester,
      LiveVehiclesScreen(account: pictureSession(owner: false, seen: seen)),
    );
    expect(find.byKey(const ValueKey('vehicles-add')), findsNothing);
    // The driver's own car and the car in use: no button.
    expect(find.byKey(const ValueKey('car-pick-v1')), findsNothing);
    expect(find.byKey(const ValueKey('car-pick-v3')), findsNothing);
    expect(find.byKey(const ValueKey('car-in-use-v3')), findsOneWidget);
    expect(find.text(tr.fleetYourCar), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('car-pick-v2')));
    await tester.pumpAndSettle();
    final patches = seen.where(
      (r) => r.method == 'PATCH' && r.url.path == '/api/v1/driver/profile',
    );
    expect(patches, hasLength(1));
    expect(
      (jsonDecode(patches.single.body) as Map<String, dynamic>)['vehicleId'],
      'v2',
    );
  });
}
