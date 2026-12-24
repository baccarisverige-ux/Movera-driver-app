import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// CI seed 3 in its own isolate.
void main() {
  setUp(setUpMachine);
  testWidgets('tapping machine seed 3', (tester) => runMachine(tester, 3));
}
