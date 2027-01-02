import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/contracts/trip_transitions.dart';

/// `contracts/` is a byte-for-byte copy of the shared Movera contract. Change
/// it upstream and re-sync; never edit it here.
void main() {
  test('every contracts/ file matches contracts/CHECKSUMS', () {
    final dir = Directory('contracts');
    final lines = File(
      'contracts/CHECKSUMS',
    ).readAsLinesSync().where((line) => line.trim().isNotEmpty).toList();
    expect(lines, isNotEmpty);
    final listed = <String, String>{};
    for (final line in lines) {
      final match = RegExp(r'^([0-9a-f]{64})  (.+)$').firstMatch(line);
      expect(match, isNotNull, reason: 'Bad CHECKSUMS line: $line');
      listed[match!.group(2)!] = match.group(1)!;
    }
    final onDisk = dir
        .listSync(recursive: true)
        .whereType<File>()
        .map(
          (file) => file.path
              .substring(dir.path.length + 1)
              .replaceAll(Platform.pathSeparator, '/'),
        )
        .where((path) => path != 'CHECKSUMS' && !path.contains('__pycache__'))
        .toSet();
    expect(
      onDisk,
      listed.keys.toSet(),
      reason: 'contracts/ has files missing from or extra to CHECKSUMS',
    );
    for (final entry in listed.entries) {
      final digest = sha256.convert(
        File('contracts/${entry.key}').readAsBytesSync(),
      );
      expect(digest.toString(), entry.value, reason: '${entry.key} drifted');
    }
  });

  // 2026-12-26: the copy is v0.18.336 (movera-contracts dc18c570), the same in
  // all five repositories; the claim stays 0.18.252. Before:
  // Release session 21:50: the copy is v0.18.263 (movera-contracts c55c4811,
  // the cleaning fee's own payout lines). Before: v0.18.262 (ANSWERS 18:28),
  // (movera-contracts d5fa63a4); the app still claims 0.18.252
  // (g30/claim_gate_test.dart says why). Before: v0.18.254 (L-DRIVER-CARD-PAYS).
  // Bank page: the copy was v0.18.332 (movera-contracts fd08b5f4, branch
  // claude/driver-bank-checked); the claim is unchanged.
  // T25, driver 115: the copy is the working number v0.18.339
  // (movera-contracts 0d989e9c, branch claude/a2-bank-join) = contracts
  // main 0.18.336 (dc18c570) joined with the whole driver bank (fc2ee2d5),
  // the owner's order of 27 Dec; the release session gives the real number.
  // Train A (2026 jobs 4 and 3): the copy is v0.18.341 (movera-contracts
  // 34584209); copy only, the claim is unchanged.
  // Job 13 (2026): the copy is v0.18.342 (movera-contracts b4a553b2, on top
  // of 0.18.341); copy only, the driver reads nothing new from it.
  // Money check 2026-12-29: v0.18.343 (movera-contracts 03cf8771).
  // Train C, Orbit: the copy is v0.18.345 (movera-contracts 4b608833, branch
  // claude/orbit-repair-2026-12-29) = contracts main 0.18.343 (1e90e4f5) +
  // the Support page (0.18.344) + the AI that answers first, called Orbit
  // (0.18.345).
  // SOUND-VOICE (the Fable's order ~20:30 UTC 30 Dec): the copy is the
  // draft v0.18.346 (movera-contracts #301, c8f6931e final: F1 and the
  // driverChoiceWins text, contract.json sha256 f7ee819b…): driverSound,
  // offerSoundStart, DriverPreferences.offerSoundId.
  test('the copy is contract v0.18.360', () {
    expect(
      File('contracts/contract.json').readAsStringSync(),
      contains('"version": "0.18.360"'),
    );
  });

  test('the app claims contract 0.18.252, not the copy\'s number', () {
    expect(ApiClient.contractVersion, '0.18.252');
    expect(TripTransitions.contractVersion, '0.18.252');
  });

  // v0.18.87 (owner 2026-11-13 "Movera commission is how much movera
  // keep", moneyBase.commissionRow): the "Movera commission" rows read
  // TripProjection.moveraKeepsNow; the copy must carry the field and the
  // driver row rule.
  test(
    'v0.18.87: TripProjection.moveraKeepsNow and commissionRow are in the copy',
    () {
      final openapi = File('contracts/openapi.yaml').readAsStringSync();
      expect(openapi, contains('moveraKeepsNow'));
      final contract =
          jsonDecode(File('contracts/contract.json').readAsStringSync())
              as Map<String, dynamic>;
      final moneyBase = contract['moneyBase'] as Map<String, dynamic>;
      final row = moneyBase['commissionRow'] as Map<String, dynamic>;
      expect(row['driver'], isA<String>());
      expect(row['driver'] as String, contains('moveraKeepsNow'));
    },
  );

  // v0.18.89 §90 (price display): the fields PD-2 reads are in the copy, and
  // owedToMovera is the server's balance (the app never works it out).
  test('v0.18.89: priceDisplay fields are in the copy', () {
    final openapi = File('contracts/openapi.yaml').readAsStringSync();
    for (final field in ['driverTotal', 'cashToCollect', 'owedToMovera']) {
      expect(openapi, contains(field));
    }
    final contract =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final price = contract['priceDisplay'] as Map<String, dynamic>;
    for (final key in ['offer', 'tripCashToCollect', 'routeChange']) {
      expect(price[key], isNotNull, reason: key);
    }
    expect(price['owedToMovera'] as String, contains('driverTotal'));
  });

  // v0.18.92 (BQ-M22 / BQ-M24): Payout.summary (Driver gets / Movera gets),
  // the payout card's 2 lines, and lostDriverPaid are in the copy.
  test('v0.18.92: Payout.summary and lostDriverPaid are in the copy', () {
    final openapi = File('contracts/openapi.yaml').readAsStringSync();
    for (final field in ['driverGets', 'moveraGets', 'lostDriverPaid']) {
      expect(openapi, contains(field));
    }
    final contract =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final price = contract['priceDisplay'] as Map<String, dynamic>;
    final summary = price['payoutSummary'] as Map<String, dynamic>;
    expect(summary['texts'], isNotNull);
    final moneyBase = contract['moneyBase'] as Map<String, dynamic>;
    expect(moneyBase['lostDriverPaid'], isNotNull);
  });
}
