import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/movera_radar_orb.dart';

// P1 (SPEC-BUILD, whometop11 / whome5): the radar disc is flat #8E939C with
// dark words; HOLD stays red, and the offer, booked and exclusive faces stay
// as they are.

BoxDecoration _core(WidgetTester tester) {
  final ink = tester
      .widgetList<Ink>(find.byType(Ink))
      .firstWhere(
        (i) =>
            i.decoration is BoxDecoration &&
            (i.decoration! as BoxDecoration).shape == BoxShape.circle,
      );
  return ink.decoration! as BoxDecoration;
}

Future<void> _pump(WidgetTester tester, MoveraRadarOrb orb) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: orb)),
      ),
    );

const _disc = Color(0xFF8E939C);

void main() {
  for (final (name, active) in [('off', false), ('on', true)]) {
    testWidgets('radar $name: the disc is flat #8E939C', (tester) async {
      await _pump(
        tester,
        MoveraRadarOrb(
          title: 'Radar',
          status: name == 'on' ? 'ON' : 'OFF',
          subtitle: 'Tap here',
          active: active,
        ),
      );
      final core = _core(tester);
      final colors = core.color != null
          ? [core.color!]
          : (core.gradient! as RadialGradient).colors;
      expect(colors.toSet(), {_disc});
    });
  }

  testWidgets('HOLD keeps its red disc', (tester) async {
    await _pump(
      tester,
      const MoveraRadarOrb(
        title: 'Radar',
        status: 'HOLD',
        subtitle: 'Not active',
        blocked: true,
      ),
    );
    final colors = (_core(tester).gradient! as RadialGradient).colors;
    expect(colors.first, const Color(0xD9C4432A));
  });

  for (final (name, orb) in [
    (
      'an offer',
      const MoveraRadarOrb(
        title: 'Radar',
        status: 'NEW',
        subtitle: 'Offer',
        active: true,
        offer: true,
      ),
    ),
    (
      'booked',
      const MoveraRadarOrb(
        title: 'Radar',
        status: '07:40',
        subtitle: 'Booked',
        active: true,
        reserve: true,
      ),
    ),
    (
      'exclusive',
      const MoveraRadarOrb(
        title: 'Radar',
        status: 'NEW',
        subtitle: 'Exclusive',
        active: true,
        offer: true,
        exclusive: true,
      ),
    ),
  ]) {
    testWidgets('$name keeps its disc as today', (tester) async {
      await _pump(tester, orb);
      final colors = (_core(tester).gradient! as RadialGradient).colors;
      expect(colors.first, const Color(0xD98F999C));
    });
  }
}
