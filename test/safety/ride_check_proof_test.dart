import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_detector.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/accept%20ride/route_change_sheet.dart';

/// Ride Check times, false alarms and texts: PROOF ONLY (owner order
/// 2026-12-22). No code is changed on this branch. "RED" = wrong today, must
/// fail until built. "holds" = already right, must stay so.
final _t0 = DateTime.utc(2026, 12, 22, 10);
const _pickup = GeoPoint(59.3326, 18.0649);

GeoPoint _at({double north = 0, double east = 0}) => GeoPoint(
  _pickup.latitude + north / 111195,
  _pickup.longitude + east / (111195 * 0.51),
);

RideCheckDetector _detector({
  int stopMinutes = 15,
  double farKm = 5,
  double offKm = 2,
}) => RideCheckDetector(
  rules: RideCheckRules.fromAdmin(
    RideCheckAdminConfig(
      longStopMinutes: stopMinutes,
      finishFarFromDropoffKm: farKm,
      offRouteKm: offKm,
    ),
  ),
)..startTrip(_t0);

/// Every reason the card can write, with made-up measured numbers.
final _reasons = <RideCheckReason>[
  const RideCheckReason.longStop(16, null),
  RideCheckReason.droppedFar(5400, 'Main square'),
  RideCheckReason.offRoute(2400, 'Main square'),
  const RideCheckReason.longer(60),
  const RideCheckReason.crash(null),
];

void main() {
  group('numbers', () {
    test('RED: without numbers from the server the app uses 15 min, 5 km', () {
      const config = RideCheckAdminConfig();
      expect(config.longStopMinutes, 15);
      expect(config.finishFarFromDropoffMeters, 5000);
    });

    test('holds: the app uses the zone number for the long stop', () {
      final detector = _detector();
      expect(detector.observe(_at(), _t0), isNull);
      expect(
        detector.observe(_at(), _t0.add(const Duration(minutes: 14))),
        isNull,
      );
      final event = detector.observe(
        _at(),
        _t0.add(const Duration(minutes: 16)),
      );
      expect(event?.trigger, RideCheckTrigger.longStop);
    });

    test('holds: GPS lost (tunnel) is not a stop in the phone app', () {
      final detector = _detector()..observe(_at(), _t0);
      expect(
        detector.tick(_t0.add(const Duration(minutes: 20)), gps: false),
        isNull,
      );
    });
  });

  group('false alarms', () {
    test('RED: a traffic jam makes the trip longer: the car never left the '
        'route, but the app says "off the route" to Movera', () {
      final detector = _detector()
        ..planLeg('0', [_at(), _at(north: 10000)], 600, wholeTrip: true);
      RideCheckEvent? event;
      // 16 minutes in a slow queue, always on the route, always moving.
      for (var s = 0; s <= 960; s += 10) {
        event ??= detector.observe(
          _at(north: s * 5),
          _t0.add(Duration(seconds: s)),
        );
      }
      expect(event?.trigger, isNot(RideCheckTrigger.offRoute));
    });

    test('RED: the rider changed the destination: the car follows the new '
        'route and is "off" the old one', () {
      final detector = _detector()
        ..planLeg('0', [_at(), _at(north: 9000)], 3000, wholeTrip: true)
        // The trip screen plans the accepted change under the same key
        // (accept_ride_trip_next.dart _rideCheckPlan: the stop number).
        ..planLeg('0', [_at(), _at(east: 9000)], 3000, wholeTrip: true);
      expect(
        detector.observe(_at(east: 4000), _t0.add(const Duration(minutes: 5))),
        isNull,
      );
    });

    test('RED: one single wrong GPS position 4 km away', () {
      final detector = _detector()
        ..planLeg('0', [_at(), _at(north: 9000)], 3000, wholeTrip: true)
        ..observe(_at(north: 1000), _t0);
      expect(
        detector.observe(
          _at(north: 1000, east: 4000),
          _t0.add(const Duration(seconds: 1)),
        ),
        isNull,
      );
    });
  });

  group('text: no minutes, metres, km or percent in the card', () {
    for (final code in const ['en', 'sv', 'fr']) {
      test('RED: $code', () {
        final l = lookupAppLocalizations(Locale(code));
        expect([
          for (final reason in _reasons)
            if (RegExp(r'\d').hasMatch(reason.textIn(l))) reason.textIn(l),
        ], isEmpty);
      });
    }

    test('RED: the card for the server question shows the setting as if it '
        'was measured (the car stood 16 min, the setting is 15)', () {
      final (_, reason) = serverRideCheckReason(
        const TripRideCheck(checkId: 'srv_1', trigger: 'long_stop'),
        const RideCheckAdminConfig(longStopMinutes: 15),
        'Main square',
      );
      expect(
        reason.textIn(lookupAppLocalizations(const Locale('en'))),
        isNot(contains('15')),
      );
    });
  });
}
