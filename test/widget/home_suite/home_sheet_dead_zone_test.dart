// Owner 2026-12-03: the bottom 8 pt (about 2 mm) of the driver Home sheet
// is dead to touch (no drag, no tap); everything from 9 pt up behaves as
// before. The sheet keeps its place across an app switch. "Idag" never
// hides behind the radar orb.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import '_helpers.dart';

const _size = Size(390, 844);

double _pos(WidgetTester t) => t
    .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
    .controller!
    .panelPosition;

Future<void> _settle(WidgetTester t) =>
    advanceAnimation(t, const Duration(milliseconds: 900));

/// A slow upward drag (12 steps of 16 pt, 16 ms apart), then release.
Future<void> _dragUp(
  WidgetTester t,
  double fromBottom, {
  double x = 195,
}) async {
  final g = await t.startGesture(Offset(x, _size.height - fromBottom));
  for (var i = 0; i < 12; i++) {
    await g.moveBy(const Offset(0, -16));
    await t.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await _settle(t);
}

void main() {
  registerCommonSetUp();

  for (final fromBottom in [0.5, 4.0, 7.9]) {
    testWidgets('drag starting $fromBottom pt from bottom does nothing', (
      t,
    ) async {
      addTearDown(() => t.binding.setSurfaceSize(null));
      await pumpHome(t, _size);
      expect(_pos(t), 0);
      await _dragUp(t, fromBottom);
      expect(_pos(t), 0, reason: 'bottom 8 pt is dead');
      expectNoException(t);
    });
  }

  testWidgets('a tap in the bottom 8 pt fires no dock button', (t) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pumpHome(t, _size);
    final before = find.byType(Scaffold).evaluate().length;
    // T18 (owner 27 Dec): the flat bar's two icons.
    for (final tip in ['home-bar-preferences', 'home-bar-quick-pages']) {
      final x = t.getCenter(find.byKey(ValueKey<String>(tip))).dx;
      for (final fromBottom in [0.5, 4.0, 7.9]) {
        await t.tapAt(Offset(x, _size.height - fromBottom));
        await _settle(t);
        expect(find.byType(WalletScreen), findsNothing, reason: tip);
        expect(
          find.byKey(const ValueKey<String>('home-quick-pages')),
          findsNothing,
          reason: tip,
        );
        expect(
          find.byType(Scaffold).evaluate().length,
          before,
          reason: '$tip: no screen opened',
        );
        expect(_pos(t), 0, reason: tip);
      }
    }
    // No dock button sits inside the dead strip.
    for (final tip in ['home-bar-preferences', 'home-bar-quick-pages']) {
      final r = t.getRect(find.byKey(ValueKey<String>(tip)));
      expect(r.bottom, lessThanOrEqualTo(_size.height - 8), reason: tip);
    }
  });

  testWidgets('drag starting at 9 pt opens the sheet as before', (t) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pumpHome(t, _size);
    await _dragUp(t, 9);
    // (main: 0.9999968833457942 for this exact gesture)
    // Same final extent as main for the same gesture: fully open.
    expect(_pos(t), closeTo(0.9999968833457942, 1e-9));
    expectNoException(t);
  });

  testWidgets('drag from the handle opens the sheet as before', (t) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pumpHome(t, _size);
    await _dragUp(t, 100, x: 40); // handle row, left of the orb
    expect(_pos(t), closeTo(0.9999968833457942, 1e-9));
  });

  testWidgets('paused -> resumed keeps the Home sheet closed', (t) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pumpHome(t, _size);
    expect(_pos(t), 0);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
      await t.pump();
    }
    await _settle(t);
    expect(_pos(t), 0);
  });

  for (final scale in [1.0, 1.3, 1.6, 2.0]) {
    testWidgets(
      '"Idag" never overlaps the radar orb, collapsed or mid-drag (text x$scale)',
      (t) async {
        addTearDown(() => t.binding.setSurfaceSize(null));
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpHome(t, _size);
        final today = find.byKey(const ValueKey<String>('home-sheet-today'));
        final orb = find.byKey(const ValueKey<String>('home-go-button'));
        expect(orb, findsOneWidget);
        void check(String at) {
          final shown = t
              .widget<Opacity>(
                find.ancestor(of: today, matching: find.byType(Opacity)).first,
              )
              .opacity;
          if (shown == 0) return; // not drawn: cannot hide behind the orb
          final a = t.getRect(today);
          final b = t.getRect(orb);
          expect(
            a.bottom + 2 <= b.top,
            isTrue,
            reason: '$at: Idag $a vs radar $b',
          );
        }

        check('collapsed');
        final g = await t.startGesture(Offset(40, _size.height - 60));
        for (var i = 0; i < 60; i++) {
          await g.moveBy(const Offset(0, -4));
          await t.pump(const Duration(milliseconds: 16));
          check('mid-drag step $i (pos ${_pos(t).toStringAsFixed(3)})');
        }
        await g.up();
        await _settle(t);
        // Every sheet position on the way up, 0.002 apart.
        final c = t
            .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
            .controller!;
        c.panelPosition = 0;
        await t.pump();
        for (var p = 0.0; p <= 0.5; p += 0.002) {
          c.panelPosition = p;
          await t.pump();
          check('position ${p.toStringAsFixed(3)}');
        }
      },
    );
  }

  // Owner 2026-12-03: "Idag" only shows once it is fully above the radar
  // orb, with a small gap (never half behind it), and comes in over a
  // tenth of the sheet's way. The new head (P1) moves where that is, so
  // the rule is measured on the screen instead of 222ebc1's numbers.
  testWidgets('normal text: "Idag" shows only fully above the radar, then '
      'fades in', (t) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    await pumpHome(t, _size);
    final today = find.byKey(const ValueKey<String>('home-sheet-today'));
    final c = t.widget<SlidingUpPanel>(find.byType(SlidingUpPanel)).controller!;
    double shown() => t
        .widget<Opacity>(
          find.ancestor(of: today, matching: find.byType(Opacity)).first,
        )
        .opacity;
    double? first;
    for (var i = 0; i <= 100; i++) {
      c.panelPosition = i / 100;
      await t.pump();
      final orb = t.getRect(
        find.byKey(const ValueKey<String>('home-go-button')),
      );
      if (shown() > 0) {
        first ??= i / 100;
        expect(
          t.getRect(today).bottom,
          lessThanOrEqualTo(orb.top - 4),
          reason: 'at ${i / 100}',
        );
      }
    }
    expect(first, isNotNull);
    expect(first, greaterThan(0.02), reason: 'not shown at rest');
    // Fully shown a tenth of the way later, and while open.
    c.panelPosition = first! + 0.1;
    await t.pump();
    expect(shown(), 1);
    c.panelPosition = 1;
    await t.pump();
    expect(shown(), 1);
  });
}
