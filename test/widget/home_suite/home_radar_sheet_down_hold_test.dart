// T18 (owner 27 Dec, final): ONE tap goes online ("Go"); going offline is
// ONE tap with the sheet UP only ("OFF" + a stop hand). With the sheet
// DOWN and online the button reads "ON" and a tap or a hold does nothing.
// No 1 s hold and no ring any more (was the owner correction of
// 2026-11-06 / 2026-11-28).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '_helpers.dart';

void main() {
  registerCommonSetUp();

  final button = find.byKey(const ValueKey<String>('trip-radar-touch-target'));
  final hint = find.byKey(const ValueKey<String>('hold-to-go-offline-hint'));

  Future<void> goOnline(WidgetTester tester) async {
    await pumpHome(tester, const Size(375, 812));
    // Offline: ONE tap on "Go" goes online.
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('ON'), findsOneWidget);
  }

  Future<void> holdFor(WidgetTester tester, int ms) async {
    final gesture = await tester.startGesture(tester.getCenter(button));
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await advanceAnimation(tester, const Duration(milliseconds: 900));
  }

  testWidgets('sheet down: "ON", no hand, no tap', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    expect(tester.widget<GestureDetector>(button).onTap, isNull);
    expect(find.byKey(const ValueKey<String>('home-go-hand')), findsNothing);
    expect(find.text('OFF'), findsNothing);
    expect(find.text('Hold'), findsNothing);
  });

  testWidgets('sheet down: a tap stays online, no hint', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    await tester.tap(button);
    await advanceAnimation(tester, const Duration(seconds: 3));
    expect(hint, findsNothing);
    expect(find.text('Hold to go offline'), findsNothing);
    expect(find.text('ON'), findsOneWidget);
    expect(find.text('Go'), findsNothing);
    expectNoException(tester);
  });

  testWidgets('sheet down: even a long hold stays online', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    await holdFor(tester, 1500);
    expect(find.text('ON'), findsOneWidget);
    expect(find.text('Go offline?'), findsNothing);
    expect(hint, findsNothing);
  });

  testWidgets('sheet up: one tap on "OFF" goes offline, then one tap online', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    await openPanel(tester);
    expect(find.text('OFF'), findsOneWidget);
    await holdRadarOff(tester);
    expect(find.text('Go'), findsOneWidget);
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    // Online again; the sheet came down as today, so it reads "ON".
    expect(find.text('ON'), findsOneWidget);
    expectNoException(tester);
  });
}
