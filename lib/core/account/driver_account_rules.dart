/// Account rules set by admin (Round 3, Q25), per country. The defaults
/// mirror the contract's; the zone's document sets them
/// (`DriverAppConfig.drivingLimits`).
/// Document expiry (Q26) follows the server's onboarding settings
/// (contract v0.17.0, `lib/core/onboarding`).
library;

import 'package:flutter/foundation.dart';

/// Driving and rest (Q25), from Dispatch › country rules: after
/// [workHours] online the driver rests [restHours] before going online
/// again.
class DrivingRestRule {
  const DrivingRestRule({
    this.on = true,
    this.workHours = 12,
    this.restHours = 6,
    this.warnMinutesLeft = const <int>[30, 10],
    this.blockAtLimit = true,
    this.breakMinutes = defaultBreakMinutes,
  });

  /// Contract v0.18.288 `drivingLimits.on`; false = no limit at all.
  final bool on;
  final int workHours;
  final int restHours;

  /// Island warnings, in minutes left before the limit (contract v0.18.288
  /// `drivingLimits.warnFirstMin` and `warnLastMin`).
  final List<int> warnMinutesLeft;

  /// At the limit the driver can't go online until the rest is over
  /// (contract v0.18.288 `drivingLimits.blockOnline`); false = warnings only.
  final bool blockAtLimit;

  /// SV (contract.json#drivingLimits.restMinutes, "the break length the app
  /// shows"; owner "Rest rules (break length) as admin setting with
  /// default"): the zone's break, shown on the Driving time sheet.
  final int breakMinutes;

  /// Contract `configDefaults.drivingLimits.restMinutes`.
  static const defaultBreakMinutes = 30;

  /// `DriverAppConfig.drivingLimits` of the zone. A missing or wrong value is
  /// the contract's default (`configDefaults.drivingLimits`). The hours stay
  /// the server's (`Driver.drivingTime`).
  factory DrivingRestRule.fromJson(Object? json) {
    final limits = json is Map ? json : const <Object?, Object?>{};
    const seed = DrivingRestRule();
    int minutes(String key, int fallback) => switch (limits[key]) {
      final int value when value >= 1 && value <= 120 => value,
      _ => fallback,
    };
    return DrivingRestRule(
      on: limits['on'] is bool ? limits['on'] as bool : seed.on,
      warnMinutesLeft: <int>{
        minutes('warnFirstMin', seed.warnMinutesLeft.first),
        minutes('warnLastMin', seed.warnMinutesLeft.last),
      }.toList(growable: false),
      blockAtLimit: limits['blockOnline'] is bool
          ? limits['blockOnline'] as bool
          : seed.blockAtLimit,
      breakMinutes: switch (limits['restMinutes']) {
        final num value when value >= 0 => value.toInt(),
        _ => defaultBreakMinutes,
      },
    );
  }

  /// The same settings as [other].
  bool sameAs(DrivingRestRule other) =>
      on == other.on &&
      workHours == other.workHours &&
      restHours == other.restHours &&
      blockAtLimit == other.blockAtLimit &&
      breakMinutes == other.breakMinutes &&
      listEquals(warnMinutesLeft, other.warnMinutesLeft);

  Duration get work => Duration(hours: workHours);
  Duration get rest => Duration(hours: restHours);
}

class DriverAccountRules {
  const DriverAccountRules({
    this.country = 'SE',
    this.rest = const DrivingRestRule(),
  });

  /// The driver's country (Sweden in the demo).
  static DriverAccountRules current = const DriverAccountRules();

  final String country;
  final DrivingRestRule rest;
}
