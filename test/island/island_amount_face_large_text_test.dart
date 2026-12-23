import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';

/// Tapping machine fault 3 (seeds 4, 27, 48, 75, 78, 89): the island's
/// "TODAY / 183.25 kr" face is a label over an amount in the 50.4 px pill.
/// From text 1.3 the two lines were taller than the pill (2.6-5.6 px at 1.3,
/// 57 px at 2.0). It now shrinks only when it does not fit; at text 1.0 it
/// is exactly as before.
void main() {
  for (final scale in <double>[1.0, 1.3, 2.0, 3.12]) {
    testWidgets('island amount face at text $scale fits the pill', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 150,
              height: 50.4 - 2 * 8,
              child: DigitalIslandParts.amountFace(
                'face',
                'TODAY',
                '183.25 kr',
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('183.25 kr'), findsOneWidget);
    });
  }
}
