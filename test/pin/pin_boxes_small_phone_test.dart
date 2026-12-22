import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/presentation/driver/accept%20ride/pickup_pin_sheet.dart';

/// L-PIN-BOX-WIDE: on a phone 320 points wide the four code boxes fit, with
/// the same distance on both sides, also with large text. At 360 and wider
/// nothing changes.
Future<void> _open(WidgetTester t, double width, double scale) async {
  t.view.physicalSize = Size(width, 640);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: PickupPinSheet(
          submit: (_) async => const PickupPinOutcome(PickupPinResult.wrong),
        ),
      ),
    ),
  );
  await t.pump();
}

Rect _box(WidgetTester t, int i) =>
    t.getRect(find.byKey(ValueKey('pickup-pin-box-$i')));

void main() {
  for (final scale in [1.0, 2.0, 3.12]) {
    testWidgets('320 wide, text $scale: the four boxes fit, centred', (
      t,
    ) async {
      await _open(t, 320, scale);
      final left = _box(t, 0).left;
      final right = 320 - _box(t, 3).right;
      expect(left, greaterThanOrEqualTo(0));
      expect(right, greaterThanOrEqualTo(0));
      expect((left - right).abs(), lessThan(0.5));
      expect(t.takeException(), isNull);
    });
  }

  for (final width in [360.0, 412.0]) {
    testWidgets('$width wide: boxes unchanged (64 wide, 12 apart)', (t) async {
      await _open(t, width, 1);
      for (var i = 0; i < 4; i++) {
        expect(_box(t, i).width, 64);
        expect(_box(t, i).height, 76);
      }
      expect(_box(t, 1).left - _box(t, 0).right, 12);
      expect(t.takeException(), isNull);
    });
  }
}
