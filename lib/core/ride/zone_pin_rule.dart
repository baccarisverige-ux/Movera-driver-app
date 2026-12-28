/// Contract `DriverAppConfig.pickupPin.required` (Dispatch › Safety "Rider
/// PIN before Start"): whether the driver's zone asks for a PIN on every ride.
/// Off, a ride can still ask for one: the rider chose it (`pinPerZone`).
///
/// Only what Safety preferences says; each ride's own PIN step follows the
/// ride (`Trip.pinRequired`).
class ZonePinRule {
  const ZonePinRule({required this.required});

  /// A document without the setting (or with a broken one) is off, as the
  /// contract's default.
  factory ZonePinRule.fromJson(Object? json) =>
      ZonePinRule(required: json is Map && json['required'] == true);

  final bool required;

  /// The zone's rule; null until its settings are read.
  static ZonePinRule? current;
}
