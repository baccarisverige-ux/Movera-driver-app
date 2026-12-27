// Owner 2026-12-26: a swipe up from the phone's own bottom line (to change
// app) also dragged the Home sheet open. A finger that starts on that line
// never moves the sheet; one that starts higher opens it as before. When
// the app goes away in the middle of a drag, the sheet goes back.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import '_helpers.dart';

const _size = Size(390, 844);
const _open = 0.9999968833457942;

PanelController _panel(WidgetTester t) =>
    t.widget<SlidingUpPanel>(find.byType(SlidingUpPanel)).controller!;
double _pos(WidgetTester t) => _panel(t).panelPosition;

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Home on a phone whose own line at the bottom is [line] pt high;
/// [gestures] is the strip Android keeps for its own swipes.
Future<void> _home(WidgetTester t, {double line = 34, double? gestures}) async {
  final d = t.view.devicePixelRatio;
  t.view.padding = FakeViewPadding(top: 47 * d, bottom: line * d);
  t.view.viewPadding = FakeViewPadding(top: 47 * d, bottom: line * d);
  t.view.systemGestureInsets = FakeViewPadding(bottom: (gestures ?? 0) * d);
  addTearDown(t.view.reset);
  addTearDown(() => t.binding.setSurfaceSize(null));
  await pumpHome(t, _size);
  await _settle(t);
}

Future<TestGesture> _pull(
  WidgetTester t,
  double fromBottom, {
  double x = 40,
  int steps = 12,
  double by = -16,
}) async {
  final g = await t.startGesture(Offset(x, _size.height - fromBottom));
  for (var i = 0; i < steps; i++) {
    await g.moveBy(Offset(0, by));
    await t.pump(const Duration(milliseconds: 16));
  }
  return g;
}

void main() {
  registerCommonSetUp();

  for (final x in [40.0, 195.0, 350.0]) {
    for (final fromBottom in [1.0, 9.0, 20.0, 33.5]) {
      testWidgets('starts $fromBottom pt up, on the phone\'s line, at $x: '
          'the sheet never moves', (t) async {
        await _home(t);
        final g = await _pull(t, fromBottom, x: x);
        expect(_pos(t), 0, reason: 'while the finger moves');
        await g.up();
        await _settle(t);
        expect(_pos(t), 0);
        expectNoException(t);
      });
    }
  }

  for (final (x, fromBottom) in [(40.0, 35.0), (40.0, 66.0), (195.0, 100.0)]) {
    testWidgets('starts $fromBottom pt up at $x, over the line: opens', (
      t,
    ) async {
      await _home(t);
      await (await _pull(t, fromBottom, x: x)).up();
      await _settle(t);
      expect(_pos(t), closeTo(1, .001));
      expectNoException(t);
    });
  }

  testWidgets('open sheet: a finger from the line does not move it, one from '
      'the dock closes it', (t) async {
    await _home(t);
    _panel(t).panelPosition = 1;
    await _settle(t);
    await (await _pull(t, 20)).up();
    await _settle(t);
    expect(_pos(t), 1);
    await (await _pull(t, 33, by: 4)).up();
    await _settle(t);
    expect(_pos(t), 1);
    await (await _pull(t, 100, by: 8, steps: 11)).up();
    await _settle(t);
    expect(_pos(t), closeTo(0, .001));
  });

  testWidgets('a phone without the line: as before', (t) async {
    await _home(t, line: 0);
    await (await _pull(t, 7)).up();
    await _settle(t);
    expect(_pos(t), 0);
    await (await _pull(t, 9)).up();
    await _settle(t);
    expect(_pos(t), closeTo(_open, .001));
  });

  testWidgets('Android: its gesture strip counts too, never over an icon', (
    t,
  ) async {
    await _home(t, line: 24, gestures: 32);
    await (await _pull(t, 27)).up();
    await _settle(t);
    expect(_pos(t), 0);
    final strip = t.getRect(
      find.byKey(const ValueKey<String>('home-sheet-dead-zone')),
    );
    // T18 (owner 27 Dec): the flat bar's two icons.
    for (final tip in ['home-bar-arrows-icon', 'home-bar-keypad-icon']) {
      expect(
        t.getRect(find.byKey(ValueKey<String>(tip))).bottom,
        lessThanOrEqualTo(strip.top + .01),
        reason: tip,
      );
    }
  });

  testWidgets('iPhone: the strip covers no icon', (t) async {
    await _home(t);
    final strip = t.getRect(
      find.byKey(const ValueKey<String>('home-sheet-dead-zone')),
    );
    expect(strip.height, 34);
    // T18 (owner 27 Dec): the flat bar's two icons.
    for (final tip in ['home-bar-arrows-icon', 'home-bar-keypad-icon']) {
      expect(
        t.getRect(find.byKey(ValueKey<String>(tip))).bottom,
        lessThanOrEqualTo(strip.top),
        reason: tip,
      );
    }
  });

  for (final (name, x, up) in [
    ('an icon', 40.0, 66.0),
    ('radar', 195.0, 100.0),
  ]) {
    testWidgets('app goes inactive in the middle of a drag from $name: back '
        'to closed', (t) async {
      await _home(t);
      final g = await _pull(t, up, x: x, steps: 30);
      expect(_pos(t), greaterThan(.5));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pump();
      // The finger is still on the glass, but no longer ours.
      await g.moveBy(const Offset(0, -60));
      await _settle(t);
      expect(_pos(t), closeTo(0, .001));
      await g.up();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _settle(t);
      expect(_pos(t), closeTo(0, .001));
      // And the next drag works as always.
      await (await _pull(t, up, x: x)).up();
      await _settle(t);
      expect(_pos(t), closeTo(1, .001));
      expectNoException(t);
    });

    testWidgets('the phone takes the finger in a drag from $name: back to '
        'closed', (t) async {
      await _home(t);
      final g = await _pull(t, up, x: x, steps: 30);
      expect(_pos(t), greaterThan(.5));
      await g.cancel();
      await _settle(t);
      expect(_pos(t), closeTo(0, .001));
    });
  }

  testWidgets('open sheet, app goes inactive while it is pulled down: open '
      'again', (t) async {
    await _home(t);
    _panel(t).panelPosition = 1;
    await _settle(t);
    final g = await _pull(t, 66, by: 16, steps: 1);
    await g.moveTo(Offset(40, _size.height - 1));
    await t.pump();
    expect(_pos(t), lessThan(.95));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await _settle(t);
    expect(_pos(t), closeTo(1, .001));
    await g.up();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(t);
    expect(_pos(t), closeTo(1, .001));
  });
}
