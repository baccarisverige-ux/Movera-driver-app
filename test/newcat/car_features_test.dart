import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/vehicle/vehicle_features.dart';
import 'package:movera/presentation/driver/vehicles/car_features_screen.dart';

/// Written before the code: Rules plan/NEWCAT-STEPS-S1.md D-4 DRIVER and
/// mockup plan/mockups/newcat-driver-vehicle-features.png ("My car
/// features"). The driver declares wheelchair ramp, booster seat (the
/// child_seat extra, section E), pets allowed and fully electric; each one
/// switched on shows "Waiting for admin" until admin approves it. The API
/// is the fixture test/fixtures/vehicle/vehicle_features.json.
Map<String, dynamic> _fixture() =>
    jsonDecode(
          File('test/fixtures/vehicle/vehicle_features.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

class _FakeRepo implements VehicleFeaturesRepository {
  _FakeRepo(this.current);
  CarFeatures current;
  final saved = <Set<VehicleFeature>>[];

  @override
  Future<CarFeatures> load() async => current;

  @override
  Future<CarFeatures> save(Set<VehicleFeature> on) async {
    saved.add(on);
    return current = current.withOn(on);
  }
}

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  group('fixture', () {
    test('parses the four features and their admin status', () {
      final car = CarFeatures.fromJson(_fixture());
      expect(car.vehicleLine, 'Volvo XC40 Recharge · ABC 123');
      expect(car.features.map((f) => f.feature).toList(), VehicleFeature.values);
      expect(car.of(VehicleFeature.wheelchairRamp).status,
          FeatureStatus.pending);
      expect(car.of(VehicleFeature.boosterSeat).status, FeatureStatus.approved);
      expect(car.of(VehicleFeature.petsAllowed).on, isFalse);
      expect(car.of(VehicleFeature.fullyElectric).on, isTrue);
    });

    test('booster seat reuses the child_seat key (no new category)', () {
      expect(VehicleFeature.boosterSeat.key, 'child_seat');
      expect(VehicleFeature.values.map((f) => f.key),
          ['wheelchair_space', 'child_seat', 'pets_ok', 'premium_electric']);
    });

    test('rides with a feature only after approval', () {
      final car = CarFeatures.fromJson(_fixture());
      expect(car.approvedForRides,
          {VehicleFeature.boosterSeat});
    });

    test('unknown keys and statuses never crash', () {
      final car = CarFeatures.fromJson({
        'make': 'Kia',
        'features': [
          {'key': 'hover_mode', 'on': true, 'status': 'approved'},
          {'key': 'pets_ok', 'on': true, 'status': 'weird'},
        ],
      });
      expect(car.of(VehicleFeature.petsAllowed).status, FeatureStatus.pending);
      expect(car.of(VehicleFeature.wheelchairRamp).on, isFalse);
    });

    test('switching a feature on asks admin again; off clears it', () {
      final car = CarFeatures.fromJson(_fixture()).withOn({
        VehicleFeature.boosterSeat,
        VehicleFeature.petsAllowed,
      });
      expect(car.of(VehicleFeature.petsAllowed).status, FeatureStatus.pending);
      expect(car.of(VehicleFeature.boosterSeat).status,
          FeatureStatus.approved);
      expect(car.of(VehicleFeature.wheelchairRamp).on, isFalse);
      expect(car.of(VehicleFeature.wheelchairRamp).status, FeatureStatus.none);
    });

    test('the built-in fixture repository serves the same data', () async {
      final car = await FixtureVehicleFeaturesRepository().load();
      final json = CarFeatures.fromJson(_fixture());
      expect(car.vehicleLine, json.vehicleLine);
      for (final f in VehicleFeature.values) {
        expect(car.of(f).on, json.of(f).on);
        expect(car.of(f).status, json.of(f).status);
      }
    });
  });

  Widget host(VehicleFeaturesRepository repo, String lang) {
    DriverAppTexts.language = lang;
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      home: CarFeaturesScreen(repository: repo),
    );
  }

  testWidgets('my car features screen as in the mockup (en)', (tester) async {
    final repo = _FakeRepo(CarFeatures.fromJson(_fixture()));
    await tester.pumpWidget(host(repo, 'en'));
    await tester.pumpAndSettle();
    expect(find.text('My car features'), findsOneWidget);
    expect(find.text('Volvo XC40 Recharge · ABC 123'), findsOneWidget);
    expect(find.text('Wheelchair ramp'), findsOneWidget);
    expect(find.text('Booster seat'), findsOneWidget);
    expect(find.text('Pets allowed'), findsOneWidget);
    expect(find.text('Fully electric (Premium)'), findsOneWidget);
    expect(find.text('Waiting for admin'), findsNWidgets(2));
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Admin approves every feature'), findsOneWidget);
  });

  testWidgets('turning pets on shows Waiting for admin and saves', (
    tester,
  ) async {
    final repo = _FakeRepo(CarFeatures.fromJson(_fixture()));
    await tester.pumpWidget(host(repo, 'en'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('car-feature-pets_ok')));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for admin'), findsNWidgets(3));
    await tester.ensureVisible(find.byKey(const ValueKey('car-features-save')));
    await tester.tap(find.byKey(const ValueKey('car-features-save')));
    await tester.pumpAndSettle();
    expect(repo.saved.single, {
      VehicleFeature.wheelchairRamp,
      VehicleFeature.boosterSeat,
      VehicleFeature.petsAllowed,
      VehicleFeature.fullyElectric,
    });
  });

  testWidgets('Swedish and French texts', (tester) async {
    for (final (lang, title, waiting) in [
      ('sv', 'Min bils funktioner', 'Väntar på admin'),
      ('fr', 'Équipements de ma voiture', 'En attente de l’admin'),
    ]) {
      final repo = _FakeRepo(CarFeatures.fromJson(_fixture()));
      await tester.pumpWidget(host(repo, lang));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget, reason: lang);
      expect(find.text(waiting), findsNWidgets(2), reason: lang);
    }
  });

  test('offers show the new category labels (sv)', () {
    DriverAppTexts.language = 'sv';
    String offer(String id) => categoryNameText(CategoryCatalog.labelOf(id));
    expect(offer('wheelchair'), 'Rullstol');
    expect(offer('premium_electric'), 'Premium El');
    expect(offer('women_for_women'), 'Kvinnor för kvinnor');
    expect(offer('courier'), 'Bud');
    expect(offer('transport'), 'Transport');
    expect(offer('child_seat'), tr.categoryBoosterSeat);
  });
}
