// T18 (owner 27 Dec, final; was the 1 s hold of 2026-11-06 / 2026-11-28):
// with the sheet open and online the blue button reads "OFF" with a small
// stop hand, and ONE tap goes offline. No hold, no ring, no question.
// The semantics label is unchanged ("Tap to go offline").
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:movera/presentation/driver/home/components/radar_hold_off.dart';
import '_helpers.dart';

void main() {
  registerCommonSetUp();

  final button = find.byKey(const ValueKey<String>('trip-radar-touch-target'));
  final hint = find.byKey(const ValueKey<String>('hold-to-go-offline-hint'));

  Future<void> goOnlineAndOpen(WidgetTester tester) async {
    await pumpHome(tester, const Size(375, 812));
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('ON'), findsOneWidget);
    await openPanel(tester);
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('Home button (sheet open): OFF and a stop hand', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnlineAndOpen(tester);
    final w = tester.widget<HomeGoButton>(find.byType(HomeGoButton));
    expect(w.semanticsLabel, 'Tap to go offline');
    expect(find.text('OFF'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-go-hand')), findsOneWidget);
    expect(find.text('Hold'), findsNothing);
    expect(find.byType(RadarHoldOff), findsNothing);
  });

  testWidgets('Home button: one tap goes offline, no question, no hint', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await goOnlineAndOpen(tester);
    await tester.tap(button);
    // New Year designs 22 + 25: OFF fades, loading, the red button goes,
    // then the sheet comes down with "Go".
    await settleGoButton(tester);
    expect(find.text('Go offline?'), findsNothing);
    expect(hint, findsNothing);
    expect(find.text('Go'), findsOneWidget);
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
