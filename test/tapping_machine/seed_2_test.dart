import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// CI seed 2 in its own isolate.
void main() {
  setUp(setUpMachine);
  testWidgets('tapping machine seed 2', (tester) => runMachine(tester, 2));
}
