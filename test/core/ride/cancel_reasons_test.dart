import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/cancel_reasons.dart';

/// M28 (contract.json#pickupWaiting.cancelReasons): the zone's published
/// list (`DriverAppConfig.cancelReasons`) decides which reasons the driver
/// is shown and in which order. The words are the app's own, and a driver
/// can always cancel: a list the app cannot use is the built-in one.
void main() {
  setUp(() {
    CancelReasons.current = const CancelReasons();
    DriverAppTexts.language = 'en';
  });
  tearDown(() {
    CancelReasons.current = const CancelReasons();
    DriverAppTexts.language = 'en';
    Money.forgetZone();
  });

  void publish(Object? reasons, {int version = 1}) => DriverAppConfig.fromJson({
    'version': version,
    'cancelReasons': ?reasons,
  }).apply();

  List<String> codes(CancelReasonGroup group) => [
    for (final reason in CancelReasons.current.of(group)) reason.code,
  ];
  List<String> builtIn(CancelReasonGroup group) => [
    for (final reason in const CancelReasons().of(group)) reason.code,
  ];
  const driverGroups = [
    CancelReasonGroup.driverBeforeTrip,
    CancelReasonGroup.driverDuringTrip,
    CancelReasonGroup.scheduled,
    CancelReasonGroup.driverNextTrip,
  ];

  test('one published reason before the trip: one reason is shown', () {
    publish({
      'driverBeforeTrip': ['unsafe_pickup'],
    });
    expect(codes(CancelReasonGroup.driverBeforeTrip), ['unsafe_pickup']);
    // The sheets the config does not name keep the built-in list.
    for (final group in driverGroups.skip(1)) {
      expect(codes(group), builtIn(group), reason: group.name);
    }
  });

  test('every sheet in the published order, each reason once', () {
    publish({
      for (final group in driverGroups)
        group.name: [...builtIn(group).reversed, builtIn(group).first],
    });
    for (final group in driverGroups) {
      expect(codes(group), builtIn(group).reversed, reason: group.name);
    }
  });

  test('a newer config replaces the list; one without it brings the '
      'built-in list back', () {
    publish({
      'driverBeforeTrip': ['unsafe_pickup'],
    });
    publish({
      'driverBeforeTrip': ['other_before_start', 'unsafe_pickup'],
    }, version: 2);
    expect(codes(CancelReasonGroup.driverBeforeTrip), [
      'other_before_start',
      'unsafe_pickup',
    ]);
    publish(null, version: 3);
    expect(
      codes(CancelReasonGroup.driverBeforeTrip),
      builtIn(CancelReasonGroup.driverBeforeTrip),
    );
  });

  test('an empty, broken or unknown list: the built-in list', () {
    for (final broken in <Object?>[
      null,
      'none',
      <Object>[],
      <String, Object>{},
      for (final list in <Object>[
        <Object>[],
        'unsafe_pickup',
        [1, null, 'NOT A CODE'],
        ['a_reason_of_a_newer_server'],
        // The code of another sheet: the server refuses it on this one.
        ['rider_no_show', 'admin_other', 'plans_changed'],
      ])
        {for (final group in driverGroups) group.name: list},
    ]) {
      publish(broken);
      for (final group in driverGroups) {
        expect(codes(group), builtIn(group), reason: '${group.name} $broken');
      }
    }
  });

  test('codes the app does not know are left out', () {
    publish({
      'driverDuringTrip': ['a_new_one', 'other_on_trip', 'rider_no_show'],
    });
    expect(codes(CancelReasonGroup.driverDuringTrip), ['other_on_trip']);
  });

  test('a driver on his way can always cancel: "Rider not at pickup" is '
      'only offered at the pickup, so it is never the whole list', () {
    publish({
      'driverBeforeTrip': ['rider_not_at_pickup'],
    });
    expect(
      codes(CancelReasonGroup.driverBeforeTrip),
      builtIn(CancelReasonGroup.driverBeforeTrip),
    );
  });

  test('the no-show reason stays, whatever the config says', () {
    for (final noShow in <Object?>[
      <Object>[],
      'none',
      ['other_on_trip'],
    ]) {
      publish({
        'driverBeforeTrip': ['unsafe_pickup'],
        'noShow': noShow,
      });
      final reason = CancelReasons.current.noShow;
      expect(reason.code, 'rider_no_show');
      expect(CancelReasons.current.counts(reason.code), isFalse);
    }
  });

  test('the words and "does not count" stay the app\'s own', () {
    publish({
      'driverBeforeTrip': ['unsafe_pickup'],
    });
    for (final language in ['en', 'sv', 'fr']) {
      DriverAppTexts.language = language;
      final shown = CancelReasons.current.byCode('unsafe_pickup')!;
      final own = const CancelReasons().byCode('unsafe_pickup')!;
      expect(shown.title, own.title, reason: language);
      expect(shown.subtitle, own.subtitle, reason: language);
      expect(shown.counts, isFalse);
    }
    // A reason that is not offered any more is still known by its code.
    expect(CancelReasons.current.counts('vehicle_issue_before_start'), isFalse);
    expect(
      CancelReasons.current.byCode('vehicle_issue_before_start'),
      isNotNull,
    );
  });

  test('the admin\'s own zone documents: every sheet has its reasons', () {
    for (final file in Directory('test/fixtures/config').listSync()) {
      if (!file.path.contains('driver_app_config.')) continue;
      final json = jsonDecode(File(file.path).readAsStringSync()) as Map;
      DriverAppConfig.fromJson(json).apply();
      for (final group in driverGroups) {
        expect(
          codes(group),
          (json['cancelReasons'] as Map)[group.name],
          reason: '${file.path} ${group.name}',
        );
      }
    }
  });
}
