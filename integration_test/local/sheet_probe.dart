import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../staging/check_log.dart';
import '../staging/driver_steps.dart';

/// The ride sheet as it is laid out, against the dark over the map.
class SheetNow {
  SheetNow(this.size, this.seen, this.dark, this.min, this.max, this.position);

  final Size size;

  /// How much of the sheet is above the bottom of the screen.
  final double seen;

  /// The dark over the map: 0 = none, 1 = as with an open sheet.
  final double dark;
  final double min;
  final double max;
  final double position;

  /// What is wrong, or null. [atRest]: no slide is running.
  String? wrong(Size screen, {required bool atRest}) {
    if ((size.width - screen.width).abs() > .5) {
      return 'the sheet is ${size.width} wide, the screen ${screen.width}';
    }
    if ((size.height - max).abs() > 1) {
      return 'the sheet is ${size.height} high, not $max';
    }
    if (!atRest) return null;
    final want = min + position * (max - min);
    if ((seen - want).abs() > 2) return '$seen of the sheet is seen, not $want';
    if (seen <= min + 2 && dark > 0) return 'small sheet, dark $dark';
    if (seen > min + 60 && dark < .2) return 'open sheet, dark only $dark';
    if (dark > .9 && seen < min + 60) return 'dark $dark, small sheet';
    return null;
  }

  @override
  String toString() =>
      'sheet ${size.width.round()}x${size.height.round()} '
      'seen=${seen.round()} (small ${min.round()}, whole ${max.round()}, '
      'position ${position.toStringAsFixed(2)}) '
      'dark=${dark.toStringAsFixed(2)}';
}

/// Measures the sheet on every frame, and at rest when asked.
class SheetProbe {
  SheetProbe(this.tester) {
    tester.binding.addPersistentFrameCallback((_) => _frame());
  }

  final WidgetTester tester;
  int frames = 0;
  final Set<String> wrong = <String>{};

  Size get _screen => tester.view.physicalSize / tester.view.devicePixelRatio;

  SheetNow? now() {
    final page = find.byType(AcceptRide);
    final sheet = byKey('active-ride-panel');
    if (page.evaluate().length != 1 || sheet.evaluate().length != 1) {
      return null;
    }
    final panels = find.descendant(
      of: page,
      matching: find.byType(SlidingUpPanel),
    );
    if (!shows(panels)) return null;
    final panel = panels.evaluate().first.widget as SlidingUpPanel;
    final controller = panel.controller;
    if (controller == null || !controller.isAttached) return null;
    final box = sheet.evaluate().first.renderObject;
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    var dark = 0.0;
    for (final e
        in find
            .descendant(
              of: byKey('ride-sheet-dim'),
              matching: find.byType(Container),
            )
            .evaluate()) {
      final color = (e.widget as Container).color;
      if (color != null) dark = color.a / RideSheet.mapDim;
    }
    return SheetNow(
      box.size,
      _screen.height - box.localToGlobal(Offset.zero).dy,
      dark,
      panel.minHeight,
      panel.maxHeight,
      controller.panelPosition,
    );
  }

  void _frame() {
    final at = now();
    if (at == null) return;
    frames++;
    final bad = at.wrong(_screen, atRest: false);
    if (bad != null && wrong.add(bad)) CheckLog.say('SHEET frame: $bad; $at');
  }

  /// One check line for the sheet at rest at [name].
  void check(CheckLog log, String name) {
    final at = now();
    if (at == null) return;
    final bad = at.wrong(_screen, atRest: true);
    const title = 'the sheet and the dark over the map agree';
    bad == null
        ? log.pass('SHEET:$name', title, '$at')
        : log.fail('SHEET:$name', title, '$bad; $at');
  }

  /// The end: no frame of the run had a sheet of the wrong size.
  void end(CheckLog log) {
    const title = 'the sheet had its full size on every frame';
    if (frames == 0) return log.skip('SHEET:FRAMES', title, 'no ride page');
    wrong.isEmpty
        ? log.pass('SHEET:FRAMES', title, '$frames frames')
        : log.fail('SHEET:FRAMES', title, '${wrong.length} faults: $wrong');
  }
}
