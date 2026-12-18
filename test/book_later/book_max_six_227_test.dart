import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';

/// Contract v0.18.227 step B BOOK-MAX-6-DAYS (owner 2026-12-15 "max 6 days
/// ahead"; contract.json#configDefaults.reservations.maxAheadDays): the
/// driver app's fallback for the booking window is 6 days, as the contract.
/// The zone's own value from the server always wins (a zone that stores 90
/// keeps 90). No screen changes.
void main() {
  test('the fallback is the contract default: 6 days', () {
    final contract =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final defaults = (contract['configDefaults'] as Map)['reservations'] as Map;
    expect(defaults['maxAheadDays'], 6);
    expect(const BookLaterRules().maxAheadDays, 6);
    expect(BookLaterRules.fromJson(const {}).maxAheadDays, 6);
  });

  test("the zone's value from the server wins", () {
    expect(
      BookLaterRules.fromJson(const {'maxAheadDays': 90}).maxAheadDays,
      90,
    );
    expect(
      BookLaterRules.fromJson(const {'maxAheadDays': 30}).maxAheadDays,
      30,
    );
  });

  test('a bad value keeps the fallback 6 (range 1-365)', () {
    for (final bad in [0, 366, 'x', null]) {
      expect(
        BookLaterRules.fromJson({'maxAheadDays': bad}).maxAheadDays,
        6,
        reason: '$bad',
      );
    }
  });
}
