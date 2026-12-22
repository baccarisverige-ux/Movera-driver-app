/// RideCheck settings as admin sets them (Dispatch › RideCheck). Mock until
/// a backend sends them; driver and rider apps read the same numbers.
class RideCheckAdminConfig {
  const RideCheckAdminConfig({
    this.finishFarFromDropoffKm = defaultFinishFarFromDropoffKm,
    this.longStopMinutes = defaultLongStopMinutes,
    this.on = true,
    this.offRouteKm = defaultOffRouteKm,
    this.farCheckOn = true,
    this.stopCheckOn = true,
    this.routeCheckOn = true,
    this.longerCheckOn = false,
    this.crashCheckOn = true,
  });

  /// Contract v0.18.233: a switch per reason; [on] off stops them all.
  /// [longerCheckOn] (the trip takes longer than expected) is off unless
  /// Movera turns it on: a traffic jam would set it off.
  final bool farCheckOn, stopCheckOn, routeCheckOn, longerCheckOn, crashCheckOn;

  /// Contract v0.18.9 `rideCheck.offRouteKm` (owner G7 decision 2: 2 km).
  static const double defaultOffRouteKm = 2;

  /// `rideCheck.on`: the zone asks "Is everything OK?" at all. Off: every
  /// check of the app stays quiet too (v0.18.233: also a possible crash).
  final bool on;

  /// `rideCheck.offRouteKm`: how far off the route counts as off route.
  final double offRouteKm;

  /// Contract v0.18.233 `configDefaults.rideCheck`.
  static const double defaultFinishFarFromDropoffKm = 5;
  static const int defaultLongStopMinutes = 15;

  /// The config in use. Mirrors the admin defaults until a backend sets it.
  static RideCheckAdminConfig current = const RideCheckAdminConfig();

  /// "Finished far from drop-off": when the driver taps Finish more than
  /// this many km from the drop-off, RideCheck starts.
  final double finishFarFromDropoffKm;

  /// "Unexpected long stop": no movement mid-trip for more than this many
  /// minutes starts RideCheck.
  final int longStopMinutes;

  double get finishFarFromDropoffMeters => finishFarFromDropoffKm * 1000;

  RideCheckAdminConfig copyWith({
    double? finishFarFromDropoffKm,
    int? longStopMinutes,
    bool? on,
    double? offRouteKm,
    bool? farCheckOn,
    bool? stopCheckOn,
    bool? routeCheckOn,
    bool? longerCheckOn,
    bool? crashCheckOn,
  }) => RideCheckAdminConfig(
    farCheckOn: farCheckOn ?? this.farCheckOn,
    stopCheckOn: stopCheckOn ?? this.stopCheckOn,
    routeCheckOn: routeCheckOn ?? this.routeCheckOn,
    longerCheckOn: longerCheckOn ?? this.longerCheckOn,
    crashCheckOn: crashCheckOn ?? this.crashCheckOn,
    on: on ?? this.on,
    offRouteKm: offRouteKm ?? this.offRouteKm,
    finishFarFromDropoffKm:
        finishFarFromDropoffKm ?? this.finishFarFromDropoffKm,
    longStopMinutes: longStopMinutes ?? this.longStopMinutes,
  );
}
