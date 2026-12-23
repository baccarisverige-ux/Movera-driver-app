import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Start trip and Finish trip since decision 319: the finger stays on the
/// button (it was a slide before) until it has filled, and lets go.
Future<void> holdRideButton(WidgetTester tester, Finder button) async {
  final finger = await tester.startGesture(tester.getCenter(button));
  for (var i = 0; i < 36; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await finger.up();
  await tester.pump();
  // "Trip started" shows, then the sheet closes by itself.
  if (find
      .byKey(const ValueKey<String>('ride-step-done'))
      .evaluate()
      .isEmpty) {
    return;
  }
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The button of the ride's next step that is held.
final Finder heldRideButton = find.byKey(
  const ValueKey<String>('active-ride-primary-action'),
);
