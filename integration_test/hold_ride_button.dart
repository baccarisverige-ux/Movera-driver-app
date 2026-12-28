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
  // Once the step is saved "Trip started" shows, then the sheet closes by
  // itself. A step that ends the ride or is refused shows nothing here.
  final done = find.byKey(const ValueKey<String>('ride-step-done'));
  for (var i = 0; i < 6 && done.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  if (done.evaluate().isEmpty) return;
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The button of the ride's next step that is held.
final Finder heldRideButton = find.byKey(
  const ValueKey<String>('active-ride-primary-action'),
);

/// The demo's next-trip offer comes while a rider is in the car and takes
/// the lower part until it is answered: waits for it, and says no.
Future<void> denyNextTripOffer(WidgetTester tester) async {
  final deny = find.byKey(const ValueKey<String>('on-trip-radar-deny'));
  for (var i = 0; i < 60 && deny.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(deny, findsOneWidget);
  // Owner 24 Dec: a tap in the offer's first half second denies nothing.
  await tester.pump(const Duration(milliseconds: 600));
  await tester.tap(deny);
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
