// Order M7 (L-DRIVER-CLAIM-GATE): the driver app's contract claim
// (X-Contract-Version) is a fixed version, and the old test accepted any
// claim not newer than the copy, so nothing made a release raise it. This
// gate is red when the claim is LOWER than the copy, unless [heldBack]
// names the claim with a reason and a date. The claim itself is not
// changed here.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/contracts/trip_transitions.dart';

/// A claim lower than the copy, on purpose. Take the entry out when the
/// claim is raised to the copy.
const heldBack = <String, ({String reason, String since})>{
  '0.18.233': (
    reason:
        'Job 9 (#804, support train) raised the contract copy to 0.18.245 '
        'and kept the claim at 0.18.233 on purpose: raising the claim '
        "changes what the server sends this app (status words 'Resolved' "
        "→ 'Solved', status_words_contract_test reads textsBefore0_18_245 "
        'for the claim). Raising it is its own owner step; no ledger row '
        'names it yet (builder 3).',
    since: '2026-12-22',
  ),
};

List<int> _parts(String v) => v.split('.').map(int.parse).toList();

int _compare(String a, String b) {
  final x = _parts(a), y = _parts(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}

/// Why [claim] may not stand beside [copy]; null when it may.
String? gate(
  String claim,
  String copy,
  Map<String, ({String reason, String since})> held,
) {
  final order = _compare(claim, copy);
  if (order > 0) return 'claim $claim is newer than the copy $copy';
  if (order == 0) return null;
  final entry = held[claim];
  if (entry == null) {
    return 'claim $claim is lower than the copy $copy and no entry in '
        'heldBack says why: raise the claim, or name the reason and date';
  }
  if (entry.reason.trim().isEmpty || DateTime.tryParse(entry.since) == null) {
    return 'the entry for $claim needs a reason and a date';
  }
  return null;
}

void main() {
  final copy =
      (jsonDecode(File('contracts/contract.json').readAsStringSync())
              as Map<String, dynamic>)['version']
          as String;

  test('M7: every claim of the app is the copy, or held back with a reason '
      'and a date', () {
    for (final claim in [
      ApiClient.contractVersion,
      TripTransitions.contractVersion,
    ]) {
      expect(gate(claim, copy, heldBack), isNull, reason: claim);
    }
  });

  test('M7: the gate itself: red without the entry, red for a newer claim, '
      'green at the copy', () {
    expect(gate('0.18.233', '0.18.245', const {}), isNotNull);
    expect(gate('0.18.246', '0.18.245', heldBack), isNotNull);
    expect(gate('0.18.245', '0.18.245', const {}), isNull);
    expect(
      gate('0.18.233', '0.18.245', const {
        '0.18.233': (reason: ' ', since: '2026-12-22'),
      }),
      isNotNull,
    );
  });
}
