// Owner correction (session-2026-11-06, end; restated 2026-11-28): with
// the Home sheet DOWN and the driver online, going offline works exactly
// like sheet up: a 1 s hold fills the ring and goes offline; a short tap
// does nothing (no hint). The sheet-down texts stay as they are. Going
// online stays one tap.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/radar_hold_off.dart';
import '_helpers.dart';

void main() {
  registerCommonSetUp();

  final radar = find.byKey(
    const ValueKey<String>('home-radar-sheet-down-hold'),
  );
  final hint = find.byKey(const ValueKey<String>('hold-to-go-offline-hint'));

  Future<void> goOnline(WidgetTester tester) async {
    await pumpHome(tester, const Size(375, 812));
    // Offline radar: ONE tap goes online.
    await tester.tap(find.text('OFF'));
    await tester.pump(const Duration(milliseconds: 1550));
    expect(find.text('LIVE'), findsOneWidget);
    await advanceAnimation(tester, const Duration(milliseconds: 520));
  }

  Future<void> holdFor(WidgetTester tester, int ms) async {
    final gesture = await tester.startGesture(tester.getCenter(radar));
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await advanceAnimation(tester, const Duration(milliseconds: 900));
  }

  testWidgets('sheet down: the radar is the 1 s hold, texts unchanged', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    expect(radar, findsOneWidget);
    final w = tester.widget<RadarHoldOff>(
      find.ancestor(of: radar, matching: find.byType(RadarHoldOff)),
    );
    expect(w.tapGoes, isFalse);
    expect(w.tapHint, isFalse);
    expect(w.ownHaptics, isFalse);
    expect(w.holdFor, const Duration(seconds: 1));
    // Same title, status and subtitle as before.
    expect(find.text('Radar'), findsWidgets);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('Scanning'), findsWidgets);
    expect(find.text('Hold'), findsNothing);
  });

  testWidgets('sheet down: a tap stays online, no hint', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    await tester.tap(radar);
    await advanceAnimation(tester, const Duration(seconds: 3));
    expect(hint, findsNothing);
    expect(find.text('Hold to go offline'), findsNothing);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('Tap to scan'), findsNothing);
    expectNoException(tester);
  });

  testWidgets('sheet down: a hold released at 0.5 s stays online', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    await holdFor(tester, 500);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('Tap to scan'), findsNothing);
    expect(hint, findsNothing);
  });

  testWidgets('sheet down: a 1 s hold goes offline, then one tap online', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnline(tester);
    await holdFor(tester, 1300);
    expect(find.text('Go offline?'), findsNothing);
    expect(find.text('Tap to scan'), findsOneWidget);
    await tester.tap(find.text('OFF'));
    await tester.pump(const Duration(milliseconds: 1550));
    expect(find.text('LIVE'), findsOneWidget);
    expectNoException(tester);
  });
}
