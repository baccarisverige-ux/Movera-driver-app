import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// CI seed 4 in its own isolate.
void main() {
  setUp(setUpMachine);
  testWidgets('tapping machine seed 4', (tester) => runMachine(tester, 4));
}
