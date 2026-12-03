// Job C (2026-12-01): reveal() brings the button into view first and the
// focused field on the NEXT frame (after the first move is laid out). The
// page may be popped while the keyboard animates: nothing may throw.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';

class _Form extends StatelessWidget {
  const _Form();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      children: [
        const TextField(key: ValueKey('field')),
        for (var i = 0; i < 5; i++) SizedBox(height: 60, child: Text('$i')),
        KeepAboveKeyboard(
          child: ElevatedButton(onPressed: () {}, child: const Text('Go')),
        ),
      ],
    ),
  );
}

void main() {
  // Regression guard: passes on the old code too (not a failing-first test).
  testWidgets('guard: page removed between the two reveal frames', (
    tester,
  ) async {
    final show = ValueNotifier(true);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (_, on, __) => on ? const _Form() : const SizedBox(),
        ),
      ),
    );
    await tester.showKeyboard(find.byKey(const ValueKey('field')));
    await tester.pump();
    final state =
        tester.state(find.byType(KeepAboveKeyboard, skipOffstage: false))
            as dynamic;
    state.reveal(); // first step now, second step queued for next frame
    show.value = false; // the screen leaves before that frame
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  // Regression guard: passes on the old code too (not a failing-first test).
  testWidgets('guard: screen popped while the keyboard animates', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(body: Text('home')),
      ),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const _Form()),
    );
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byKey(const ValueKey('field')));
    addTearDown(tester.view.resetViewInsets);
    nav.currentState!.pop();
    for (var inset = 50.0; inset <= 400; inset += 50) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
