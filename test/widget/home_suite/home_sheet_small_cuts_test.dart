// Row L-DRIVER-SMALL-CUTS: "12 h 00 min left to drive" and the rows of its
// sheet lost their end on a small phone at NORMAL text size. en, sv and fr,
// 320x568 and 390x844, text 1.0 and 1.5.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../large_text_walk/whole_labels.dart';
import '_helpers.dart';

const _normal = [1.0, 1.5];
const _row = ValueKey<String>('home-sheet-driving-time');

void main() {
  registerCommonSetUp();

  testWidgets('the driving time row shows all its words', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(390, 844));
    await openPanel(tester);
    await expectWholeLabels(tester, find.byKey(_row), texts: _normal);
  });

  testWidgets('the driving time sheet shows all its words', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(390, 844));
    await openPanel(tester);
    await tester.tap(find.byKey(_row));
    await advanceAnimation(tester, const Duration(milliseconds: 420));
    await expectWholeLabels(tester, find.byType(BottomSheet), texts: _normal);
  });
}
