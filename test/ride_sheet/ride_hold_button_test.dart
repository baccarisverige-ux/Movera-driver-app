// Decision 319, A.6: Start trip and Finish trip are held.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_hold_button.dart';

import 'ride_sheet_harness.dart' show byKey, holdFor, watchVibration;

void main() {
  late int done;
  late Future<void> Function() step;
  setUp(() {
    done = 0;
    step = () async => done++;
  });

  Future<void> show(
    WidgetTester tester, {
    String label = 'Start trip',
    bool askFirst = false,
    bool tapOnly = false,
    TextDirection direction = TextDirection.ltr,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 277,
              child: RideHoldButton(
                key: const ValueKey('hold'),
                label: label,
                hint: 'Hold to start trip',
                askFirst: askFirst,
                tapOnly: tapOnly,
                onDone: () => step(),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  final button = byKey('hold');

  testWidgets('a short touch does nothing and says how', (tester) async {
    await show(tester);
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hold to start trip'), findsOneWidget);
    await holdFor(tester, button, const Duration(milliseconds: 1500));
    await tester.pump(const Duration(seconds: 2));
    expect(done, 0);
    expect(find.text('Hold to start trip'), findsNothing);
    expect(find.text('Start trip'), findsOneWidget);
  });

  testWidgets('held for the whole time: once, with a small and then a strong '
      'vibration', (tester) async {
    final felt = watchVibration(tester);
    await show(tester);
    final finger = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Keep holding'), findsWidgets);
    expect(byKey('ride-hold-fill'), findsOneWidget);
    expect(felt, ['lightImpact']);
    expect(done, 0);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    expect(done, 1);
    expect(felt, ['lightImpact', 'heavyImpact']);
    // The finger stays down for long: never a second time.
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await finger.up();
    await tester.pump(const Duration(seconds: 3));
    expect(done, 1);
  });

  testWidgets('a finger that slips off starts nothing', (tester) async {
    await show(tester);
    final finger = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await finger.moveBy(const Offset(0, 80));
    await tester.pump(const Duration(seconds: 3));
    await finger.moveBy(const Offset(0, -80));
    await tester.pump(const Duration(seconds: 3));
    await finger.up();
    await tester.pump(const Duration(seconds: 3));
    expect(done, 0);
  });

  testWidgets('a little move of the finger is no slip', (tester) async {
    await show(tester);
    final finger = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await finger.moveBy(const Offset(30, 30));
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
    await finger.up();
    expect(done, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a slow network: holding again sends nothing more', (
    tester,
  ) async {
    final answer = Completer<void>();
    step = () {
      done++;
      return answer.future;
    };
    await show(tester);
    await holdFor(tester, button);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await holdFor(tester, button);
    await holdFor(tester, button);
    expect(done, 1);
    answer.complete();
    await tester.pump();
    expect(find.text('Start trip'), findsOneWidget);
    // Refused by the server: he can hold again.
    await holdFor(tester, button);
    expect(done, 2);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a second finger does not start it, a call from the phone '
      'stops it', (tester) async {
    await show(tester);
    final first = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    final second = await tester.startGesture(
      tester.getCenter(button) + const Offset(40, 0),
    );
    await first.cancel();
    await tester.pump(const Duration(seconds: 3));
    await second.up();
    await tester.pump(const Duration(seconds: 3));
    expect(done, 0);
  });

  testWidgets('another step under the finger: the hold is over', (
    tester,
  ) async {
    await show(tester);
    final finger = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await show(tester, label: 'Finish trip');
    await tester.pump(const Duration(seconds: 3));
    await finger.up();
    await tester.pump(const Duration(seconds: 3));
    expect(done, 0);
  });

  testWidgets('the button goes away under the finger: nothing, no error', (
    tester,
  ) async {
    await show(tester);
    final finger = await tester.startGesture(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpWidget(const SizedBox.shrink());
    await finger.moveBy(const Offset(0, 90));
    await finger.up();
    await tester.pump(const Duration(seconds: 3));
    expect(done, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the code is needed: a normal tap opens it', (tester) async {
    await show(tester, tapOnly: true);
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 500));
    expect(done, 1);
  });

  testWidgets('a screen reader and a keyboard press; Finish asks first', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await show(tester);
    tester.semantics.tap(find.semantics.byLabel('Start trip'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(done, 1);

    await show(tester, label: 'Finish trip', askFirst: true);
    tester.semantics.tap(find.semantics.byLabel('Finish trip'));
    await tester.pumpAndSettle();
    expect(done, 1);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(done, 2);

    await show(tester);
    Focus.of(
      tester.element(
        find.descendant(of: button, matching: find.byType(GestureDetector)),
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 500));
    expect(done, 3);
    semantics.dispose();
  });

  testWidgets('right to left it fills from the right', (tester) async {
    for (final (direction, fromLeft) in [
      (TextDirection.ltr, true),
      (TextDirection.rtl, false),
    ]) {
      await show(tester, direction: direction);
      final finger = await tester.startGesture(tester.getCenter(button));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      final fill = tester.widget<ClipPath>(byKey('ride-hold-fill'));
      final box = fill.clipper!.getClip(const Size(277, 50)).getBounds();
      expect(box.left == 0, fromLeft);
      expect(box.right == 277, !fromLeft);
      await finger.cancel();
      await tester.pump(const Duration(seconds: 3));
    }
  });
}
