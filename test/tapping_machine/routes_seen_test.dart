import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tapping_machine.dart';

/// The machine's page checks read the Navigator stack; this proves that
/// they see the pages at all (a first version saw none).
void main() {
  testWidgets('the machine sees every page on the stack', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: key, home: const Text('home')),
    );
    key.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('second')),
    );
    await tester.pumpAndSettle();
    expect(machinePages().length, 2);
  });
}
