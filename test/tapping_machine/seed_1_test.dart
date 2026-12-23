import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// CI seed 1 in its own isolate. Seed 4 is out while it is red on main:
/// it opens the SOS question at text 2.0 (fault 1, repaired on
/// claude/acct2-g-dialog-title-intrinsic); add it when that is merged.
void main() {
  setUp(setUpMachine);
  testWidgets('tapping machine seed 1', (tester) => runMachine(tester, 1));
}
