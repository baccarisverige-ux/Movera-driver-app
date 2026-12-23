// The rows of the Home sheet had a fixed height: at large text their words
// were cut or lost their end. en, sv and fr, 320x568 and 390x844, text 2.0
// and 3.12 (at 1.0 nothing changes) (large_text_walk/whole_labels.dart).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../large_text_walk/whole_labels.dart';
import '_helpers.dart';

const _large = [2.0, 3.12];

Finder _row(String key) => find.byKey(ValueKey<String>(key));

void main() {
  registerCommonSetUp();

  testWidgets('driving time, performance, waybill and "Today" show all '
      'their words', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(390, 844));
    await openPanel(tester);
    for (final key in const [
      'home-sheet-driving-time',
      'home-sheet-performance',
      'home-sheet-last-waybill',
      'home-sheet-today',
    ]) {
      await expectWholeLabels(tester, _row(key), texts: _large);
    }
  });

  for (final (name, key) in const [
    ('the driving time', 'home-sheet-driving-time'),
    ('the performance', 'home-sheet-performance'),
  ]) {
    testWidgets('$name in its own sheet shows all its words', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpHome(tester, const Size(390, 844));
      await openPanel(tester);
      await tester.tap(_row(key));
      await advanceAnimation(tester, const Duration(milliseconds: 420));
      await expectWholeLabels(tester, find.byType(BottomSheet), texts: _large);
    });
  }
}
