import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/session/driving_time_clock.dart';

/// Contract v0.18.288 (`contract.json#drivingLimits.switches`): the app
/// follows `on`, `warnFirstMin`, `warnLastMin` and `blockOnline` of
/// `DriverAppConfig.drivingLimits`; missing or wrong = on, 30, 10, block.
void main() {
  tearDown(() => DriverAccountRules.current = const DriverAccountRules());

  DrivingRestRule applied(Map<String, dynamic>? limits) {
    DriverAppConfig.fromJson(<String, dynamic>{
      'drivingLimits': ?limits,
    }).apply();
    return DriverAccountRules.current.rest;
  }

  late DateTime now;
  DrivingTimeClock driving({required int minutes}) {
    now = DateTime(2026, 12, 25, 9);
    return DrivingTimeClock(now: () => now)
      ..loadServer(drivenMinutes: minutes, maxMinutes: 720, reached: false)
      ..sync(online: true)
      ..syncDriving(true);
  }

  test('the warning minutes are the zone\'s', () {
    expect(applied({'warnFirstMin': 45, 'warnLastMin': 15}).warnMinutesLeft, [
      45,
      15,
    ]);
    expect(applied({'warnFirstMin': 20, 'warnLastMin': 20}).warnMinutesLeft, [
      20,
    ]);
  });

  test('missing or wrong values are the contract defaults', () {
    final defaults =
        ((jsonDecode(File('contracts/contract.json').readAsStringSync())
                    as Map)['configDefaults']
                as Map)['drivingLimits']
            as Map;
    for (final limits in <Map<String, dynamic>?>[
      null,
      {},
      {'on': 1, 'warnFirstMin': 0, 'warnLastMin': 121, 'blockOnline': 'no'},
      {'warnFirstMin': '45', 'warnLastMin': null},
    ]) {
      final rule = applied(limits);
      expect(rule.on, defaults['on'], reason: '$limits');
      expect(rule.blockAtLimit, defaults['blockOnline'], reason: '$limits');
      expect(rule.warnMinutesLeft, [
        defaults['warnFirstMin'],
        defaults['warnLastMin'],
      ], reason: '$limits');
      expect(rule.breakMinutes, defaults['restMinutes']);
    }
  });

  test('off: no limit, no rest, nothing used', () {
    applied({'on': false});
    final clock = driving(minutes: 715);
    now = now.add(const Duration(minutes: 10));
    expect(clock.worked, const Duration(minutes: 725));
    expect(clock.restUntil, isNull);
    expect(clock.usedFraction, 0);
  });

  test('warn only: past the limit no rest until', () {
    applied({'blockOnline': false});
    final clock = driving(minutes: 715);
    now = now.add(const Duration(minutes: 10));
    expect(clock.left, Duration.zero);
    expect(clock.restUntil, isNull);
    expect(clock.usedFraction, 1);
    // Offline, the server says reached and names no time to wait for.
    clock
      ..sync(online: false)
      ..loadServer(drivenMinutes: 725, maxMinutes: 720, reached: true);
    expect(clock.restUntil, isNull);
  });

  test('a changed rule tells the listeners once', () {
    var told = 0;
    void listener() => told++;
    DrivingTimeClock.instance.addListener(listener);
    addTearDown(() => DrivingTimeClock.instance.removeListener(listener));
    applied({'warnFirstMin': 45, 'warnLastMin': 15});
    expect(told, 1);
    applied({'warnFirstMin': 45, 'warnLastMin': 15});
    expect(told, 1);
  });
}
