import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contrast_harness.dart';

/// Dark mode, step 0: proves the light + dark contrast helper on small
/// screens whose answer is known.
void main() {
  test('contrast ratio matches WCAG', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, .01));
    expect(contrastRatio(Colors.white, Colors.white), closeTo(1, .01));
    // #767676 on white is the classic 4.54:1.
    expect(
      contrastRatio(const Color(0xFF767676), Colors.white),
      closeTo(4.54, .01),
    );
  });

  testWidgets('a screen that follows the theme reads in both modes', (t) async {
    await expectReadableInBothModes(
      t,
      (context) => Scaffold(
        body: Center(
          child: Text(
            'Online',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ),
    );
  });

  testWidgets('hard-coded dark text is caught in dark mode only', (t) async {
    final issues = await contrastIssuesInBothModes(
      t,
      (_) => const Scaffold(
        body: Center(
          child: Text('Earnings', style: TextStyle(color: Color(0xFF1B1C20))),
        ),
      ),
    );
    expect(issues, hasLength(1));
    expect(issues.single.mode, ThemeMode.dark);
    expect(issues.single.text, 'Earnings');
    expect(issues.single.ratio, lessThan(minimumContrast));
  });

  testWidgets('grey on grey is caught in light mode, see-through text too', (
    t,
  ) async {
    final issues = await contrastIssuesIn(
      t,
      (_) => Container(
        color: const Color(0xFFF1F2F7),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Pale', style: TextStyle(color: Color(0xFFB4B8C0))),
            // Black at 20 % on light grey: pale too.
            Text('Faded', style: TextStyle(color: Color(0x33000000))),
            Text('Fine', style: TextStyle(color: Color(0xFF1B1C20))),
          ],
        ),
      ),
      mode: ThemeMode.light,
    );
    expect(issues.map((i) => i.text), ['Pale', 'Faded']);
  });

  testWidgets('a skipped text is left out', (t) async {
    final issues = await contrastIssuesIn(
      t,
      (_) => const ColoredBox(
        color: Colors.white,
        child: Center(
          child: Text('Hint', style: TextStyle(color: Color(0xFFDDDDDD))),
        ),
      ),
      mode: ThemeMode.light,
      skip: {'Hint'},
    );
    expect(issues, isEmpty);
  });

  testWidgets('tightly stacked lines are judged on their own ground', (
    t,
  ) async {
    final issues = await contrastIssuesIn(
      t,
      (_) => const ColoredBox(
        color: Color(0xFF1C242C),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('One', style: TextStyle(color: Color(0xFFF1F2F7))),
              Text('Two', style: TextStyle(color: Color(0xFFB4B8C0))),
              Text('Three', style: TextStyle(color: Color(0xFF058CFF))),
            ],
          ),
        ),
      ),
      mode: ThemeMode.dark,
    );
    expect(issues, isEmpty, reason: issues.join('\n'));
  });
}
