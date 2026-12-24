import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// CI seed 7 in its own isolate.
void main() {
  setUp(setUpMachine);
  testWidgets('tapping machine seed 7', (tester) => runMachine(tester, 7));
}
