import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// CI seed 5 in its own isolate.
void main() {
  setUp(setUpMachine);
  testWidgets('tapping machine seed 5', (tester) => runMachine(tester, 5));
}
