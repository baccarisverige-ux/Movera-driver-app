import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// The fixed seeds CI runs (under 2 minutes). Wider runs:
/// `flutter test test/tapping_machine --dart-define=MACHINE_SEEDS=0-199`.
/// To repeat a red seed N exactly, run it alone: MACHINE_SEEDS=N-N (in a
/// batch, earlier seeds leave app state behind, so the same seed can take
/// other steps).
/// Only for wide runs: CI runs one file per seed (seed_N_test.dart), each in
/// its own isolate, because seeds in one isolate leave app state behind.
const _ci = <int>[];

void main() {
  const wide = String.fromEnvironment('MACHINE_SEEDS');
  final seeds = wide.isEmpty
      ? _ci
      : [
          for (
            var s = int.parse(wide.split('-').first);
            s <= int.parse(wide.split('-').last);
            s++
          )
            s,
        ];
  setUp(setUpMachine);
  for (final seed in seeds) {
    testWidgets('tapping machine seed $seed', (tester) async {
      await runMachine(tester, seed);
    });
  }
}
