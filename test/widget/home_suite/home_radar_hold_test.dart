// Owner decision (session-2026-11-06, restated 2026-11-28): the Home
// online radar with the sheet open works like the trip radar: a 1 s hold
// fills the green ring and goes offline. Owner correction 2026-11-28:
// a short tap shows NO hint and does nothing. Owner update 2026-11-28:
// sheet up, the radar reads "Hold · OFF" (tr.hold, tr.orbOff) like the
// trip radar; subtitle and semantics label unchanged.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/radar_hold_off.dart';
import '_helpers.dart';

void main() {
  registerCommonSetUp();

  final radar = find.byKey(const ValueKey<String>('home-radar-hold-off'));
  final hint = find.byKey(const ValueKey<String>('hold-to-go-offline-hint'));

  Future<void> goOnlineAndOpen(WidgetTester tester) async {
    await pumpHome(tester, const Size(375, 812));
    await tester.tap(find.text('OFF'));
    await tester.pump(const Duration(milliseconds: 1550));
    expect(find.text('LIVE'), findsOneWidget);
    await openPanel(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(radar, findsOneWidget);
  }

  testWidgets('Home radar (sheet open): Hold · OFF, hold-only off', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnlineAndOpen(tester);
    final w = tester.widget<RadarHoldOff>(
      find.ancestor(of: radar, matching: find.byType(RadarHoldOff)),
    );
    expect(w.tapGoes, isFalse);
    expect(w.tapHint, isFalse);
    expect(w.ownHaptics, isFalse);
    expect(w.semanticsLabel, 'Tap to go offline');
    expect(find.text('Hold'), findsOneWidget);
    expect(find.text('OFF'), findsOneWidget);
    expect(find.text('Tap'), findsNothing);
    expect(find.text('Go offline'), findsOneWidget);
  });

  testWidgets('Home radar: a short tap does nothing (no hint, stays online)', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnlineAndOpen(tester);
    await tester.tap(radar);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(hint, findsNothing);
    expect(find.text('Hold to go offline'), findsNothing);
    expect(find.text('Tap to scan'), findsNothing);
    expect(radar, findsOneWidget, reason: 'still online, sheet open');
    await advanceAnimation(tester, const Duration(seconds: 3));
    expect(hint, findsNothing);
    expect(radar, findsOneWidget);
    expectNoException(tester);
  });

  testWidgets('Home radar: a 1 s hold goes offline once', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnlineAndOpen(tester);
    final gesture = await tester.startGesture(tester.getCenter(radar));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await gesture.up();
    await advanceAnimation(tester, const Duration(milliseconds: 900));
    expect(find.text('Go offline?'), findsNothing);
    expect(find.text('Tap to scan'), findsOneWidget);
    expect(hint, findsNothing);
    expectNoException(tester);
  });

  // Job 0.18.176: start/end callbacks (the Home offer pause), never stuck.
  group('RadarHoldOff hold start/end', () {
    late List<String> log;
    Future<void> pumpHold(WidgetTester tester, {bool show = true}) async {
      log = [];
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: show
                ? RadarHoldOff(
                    tapHint: false, // as on Home (no Scaffold here)
                    onConfirmed: () => log.add('confirmed'),
                    onHoldStart: () => log.add('start'),
                    onHoldEnd: (done) => log.add('end:$done'),
                    child: const SizedBox.square(dimension: 104),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      );
    }

    final hold = find.byKey(const ValueKey<String>('home-radar-hold-off'));

    testWidgets('full hold: start, end:true before confirmed', (tester) async {
      await pumpHold(tester);
      final g = await tester.startGesture(tester.getCenter(hold));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 1100));
      await g.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(log, ['start', 'end:true', 'confirmed']);
    });

    testWidgets('early release: end:false, no confirm', (tester) async {
      await pumpHold(tester);
      final g = await tester.startGesture(tester.getCenter(hold));
      await tester.pump(const Duration(milliseconds: 500));
      await g.up();
      await tester.pump(const Duration(seconds: 2));
      expect(log, ['start', 'end:false']);
    });

    testWidgets('finger moves off: end:false', (tester) async {
      await pumpHold(tester);
      final g = await tester.startGesture(tester.getCenter(hold));
      await tester.pump(const Duration(milliseconds: 300));
      await g.moveBy(const Offset(0, 300));
      await tester.pump(const Duration(seconds: 2));
      await g.up();
      expect(log, ['start', 'end:false']);
    });

    testWidgets('watchdog ends a hold whose ring never completes', (
      tester,
    ) async {
      await pumpHold(tester);
      final g = await tester.startGesture(tester.getCenter(hold));
      await tester.pump(const Duration(milliseconds: 150));
      expect(log, ['start']);
      // Tickers stopped (e.g. app hidden): the ring cannot fill.
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: TickerMode(
              enabled: false,
              child: RadarHoldOff(
                tapHint: false,
                onConfirmed: () => log.add('confirmed'),
                onHoldStart: () => log.add('start'),
                onHoldEnd: (done) => log.add('end:$done'),
                child: const SizedBox.square(dimension: 104),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1600));
      expect(log, ['start', 'end:false']);
      await g.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(log, ['start', 'end:false']);
    });

    testWidgets('disposed mid-hold: end:false', (tester) async {
      await pumpHold(tester);
      final g = await tester.startGesture(tester.getCenter(hold));
      await tester.pump(const Duration(milliseconds: 300));
      await pumpHold(tester, show: false);
      expect(log, [
        'end:false',
      ]); // log reset by pumpHold, then dispose ended it
      await g.up();
    });
  });
}
