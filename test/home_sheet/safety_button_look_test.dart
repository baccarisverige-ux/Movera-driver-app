import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '_home.dart';

// P1 (owner, approved 24 Dec): the safety button stays a 48 pt round
// button; its icon is the rider app's own shield
// (assets/images/safety_kit_shield.png, 20 x 24 pt, its own colours).
void main() {
  testWidgets('the safety button shows the rider app\'s shield', (
    tester,
  ) async {
    await pumpHome(tester, language: 'en');
    final button = find.byKey(const ValueKey<String>('home-safety-button'));
    expect(button, findsOneWidget);
    final image = find.descendant(
      of: button,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName ==
                'assets/images/safety_kit_shield.png',
      ),
    );
    expect(image, findsOneWidget);
    expect(tester.getSize(image), const Size(20, 24));
    expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
  });
}
