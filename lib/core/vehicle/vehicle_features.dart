/// Rules plan/NEWCAT-STEPS-S1.md D-4 DRIVER (mockup
/// newcat-driver-vehicle-features.png): what the driver's car has for the
/// new categories. The driver declares a feature; admin approves it; the
/// driver gets rides with a feature only once it is approved.
///
/// Booster seat is the existing `child_seat` extra (section E: no new key).
enum VehicleFeature {
  wheelchairRamp('wheelchair_space'),
  boosterSeat('child_seat'),
  petsAllowed('pets_ok'),
  fullyElectric('premium_electric');

  const VehicleFeature(this.key);

  /// The API key.
  final String key;

  static VehicleFeature? fromKey(String? key) {
    for (final f in values) {
      if (f.key == key) return f;
    }
    return null;
  }
}

/// Admin's answer on one feature. `none` = not declared.
enum FeatureStatus { none, pending, approved }

class FeatureState {
  const FeatureState(
    this.feature, {
    this.on = false,
    this.status = FeatureStatus.none,
  });

  final VehicleFeature feature;
  final bool on;
  final FeatureStatus status;

  /// "Waiting for admin" shows while a feature is on and not approved.
  bool get waiting => on && status != FeatureStatus.approved;
  bool get approved => on && status == FeatureStatus.approved;
}

class CarFeatures {
  const CarFeatures({
    required this.vehicleId,
    required this.make,
    required this.model,
    required this.plate,
    required this.features,
  });

  final String vehicleId;
  final String make;
  final String model;
  final String plate;

  /// One entry per [VehicleFeature], in that order.
  final List<FeatureState> features;

  /// Unknown keys are skipped and unknown statuses read as pending, so a
  /// newer server never crashes this app.
  factory CarFeatures.fromJson(Map<String, dynamic> json) {
    final byFeature = <VehicleFeature, FeatureState>{};
    for (final raw in (json['features'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final feature = VehicleFeature.fromKey(raw['key'] as String?);
      if (feature == null) continue;
      final on = raw['on'] == true;
      final status = !on
          ? FeatureStatus.none
          : raw['status'] == 'approved'
          ? FeatureStatus.approved
          : FeatureStatus.pending;
      byFeature[feature] = FeatureState(feature, on: on, status: status);
    }
    String text(String key) => (json[key] as String? ?? '').trim();
    return CarFeatures(
      vehicleId: text('vehicleId'),
      make: text('make'),
      model: text('model'),
      plate: text('plate'),
      features: [
        for (final f in VehicleFeature.values) byFeature[f] ?? FeatureState(f),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'vehicleId': vehicleId,
    'make': make,
    'model': model,
    'plate': plate,
    'features': [
      for (final s in features)
        {'key': s.feature.key, 'on': s.on, 'status': s.status.name},
    ],
  };

  FeatureState of(VehicleFeature feature) =>
      features.firstWhere((s) => s.feature == feature);

  /// "Volvo XC40 Recharge · ABC 123".
  String get vehicleLine {
    final car = [make, model].where((s) => s.isNotEmpty).join(' ');
    return [car, plate].where((s) => s.isNotEmpty).join(' · ');
  }

  /// The features the driver gets rides with today.
  Set<VehicleFeature> get approvedForRides => {
    for (final s in features)
      if (s.approved) s.feature,
  };

  /// The car with exactly [on] switched on: a feature newly switched on
  /// waits for admin, one kept on keeps its status, one off is cleared.
  CarFeatures withOn(Set<VehicleFeature> on) => CarFeatures(
    vehicleId: vehicleId,
    make: make,
    model: model,
    plate: plate,
    features: [
      for (final s in features)
        if (!on.contains(s.feature))
          FeatureState(s.feature)
        else if (s.on)
          s
        else
          FeatureState(s.feature, on: true, status: FeatureStatus.pending),
    ],
  );
}

/// `GET` / `PUT` of the driver's car features. The server part (0.18.212)
/// is not merged yet, so the app uses [FixtureVehicleFeaturesRepository].
abstract interface class VehicleFeaturesRepository {
  Future<CarFeatures> load();

  /// Saves the features switched on; returns the car as the server has it.
  Future<CarFeatures> save(Set<VehicleFeature> on);
}

/// The fixture API: the same data as
/// test/fixtures/vehicle/vehicle_features.json, kept in memory.
class FixtureVehicleFeaturesRepository implements VehicleFeaturesRepository {
  FixtureVehicleFeaturesRepository() : _car = CarFeatures.fromJson(fixture);

  static VehicleFeaturesRepository instance =
      FixtureVehicleFeaturesRepository();

  static const Map<String, dynamic> fixture = {
    'vehicleId': 'veh_fixture_1',
    'make': 'Volvo',
    'model': 'XC40 Recharge',
    'plate': 'ABC 123',
    'features': [
      {'key': 'wheelchair_space', 'on': true, 'status': 'pending'},
      {'key': 'child_seat', 'on': true, 'status': 'approved'},
      {'key': 'pets_ok', 'on': false, 'status': 'none'},
      {'key': 'premium_electric', 'on': true, 'status': 'pending'},
    ],
  };

  CarFeatures _car;

  @override
  Future<CarFeatures> load() async => _car;

  @override
  Future<CarFeatures> save(Set<VehicleFeature> on) async =>
      _car = _car.withOn(on);
}
