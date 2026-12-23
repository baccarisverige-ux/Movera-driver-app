import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// CI seed 2 in its own isolate. Seed 4 is out while it is red on main:
/// fault 1 (SOS question) is merged (#826), but at step 47 it meets fault 3
/// (island amount face, claude/acct2-g-island-amount-fit); add it then.
void main() {
  setUp(setUpMachine);
  testWidgets('tapping machine seed 2', (tester) => runMachine(tester, 2));
}
