// Fable rounds 1-5 (route-eta-2026-12-01): every driver BLOCKER has a named
// regression test. This index fails if one is renamed or deleted, so a
// blocker never loses its guard silently; the behaviour is asserted in the
// named test itself.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _nav = 'test/route_eta/navigation_round3_test.dart';
const _late = 'test/audit/scheduled_late_eta_test.dart';

const _blockers = <(String, String, String)>[
  (
    'R1-1 empty estimate geometry was an error (line deleted)',
    'test/core/routing/road_route_source171_test.dart',
    'no geometry: an approximate route with no points, no error',
  ),
  (
    'R1-2 multi-stop: no ETA to a middle stop',
    'test/route_eta/review_round_test.dart',
    'round 2: to a middle stop the island uses the next-stop ETA',
  ),
  (
    'R1 straight two-point lines drawn',
    'test/route_eta/no_straight_line_test.dart',
    'the shared style draws nothing for a straight two-point line',
  ),
  (
    'R3 a leg version during a request was lost',
    _nav,
    'a new leg version during a request is asked again after it',
  ),
  (
    'R3 first empty answer showed "unavailable"',
    _nav,
    'a first empty answer is a neutral waiting state',
  ),
  (
    'R4 late check on the straight guess',
    _late,
    'far in a straight line, but the road is quick: kept',
  ),
  (
    'R4 late check on an estimate',
    _late,
    'an estimate (no road line) never takes the ride back',
  ),
  (
    'R4 "Route updating" forever',
    _nav,
    'updating with no road line escalates to retry and re-asks',
  ),
  (
    'R5 a failed 20 s re-ask kept the escalation',
    _nav,
    'a failed 20 s re-ask resets the escalation',
  ),
  (
    'R5 live build used the demo x1.35',
    _nav,
    'authRequired: no demo drive time',
  ),
  (
    'R6 an old failure reset the escalation',
    _nav,
    'an old request failing keeps the current escalation',
  ),
  (
    'E2E whole trip scenario',
    'test/route_eta/trip_scenario_e2e_test.dart',
    'e2e trip scenario: the road line stays drawn after every event',
  ),
];

void main() {
  for (final (blocker, file, title) in _blockers) {
    test(blocker, () {
      final src = File(file).readAsStringSync();
      // The title as a test name (in quotes), not a comment that mentions it.
      final at = src.indexOf("'$title") + 1;
      expect(at, greaterThan(0), reason: '$file must keep: $title');
      // Fable round 6: the named test runs (no skip) and asserts something.
      final start = src.lastIndexOf(RegExp(r'\b(test|testWidgets)\('), at);
      expect(start, greaterThan(-1), reason: '$title: a test(...)');
      final opener = src.substring(start, at);
      expect(
        opener,
        matches(RegExp(r"^(test|testWidgets)\(\s*'?$")),
        reason: '$title: plain test, not a skip/todo',
      );
      final rest = src.substring(at);
      final next = rest.indexOf(RegExp(r'\n\s*(test|testWidgets|group)\('));
      final body = next == -1 ? rest : rest.substring(0, next);
      expect(body.contains('skip:'), isFalse, reason: '$title: not skipped');
      expect(
        RegExp(r'\bexpect\(').hasMatch(body),
        isTrue,
        reason: '$title: at least 1 expect',
      );
    });
  }
}
