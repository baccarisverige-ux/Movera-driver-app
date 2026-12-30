// New Year design 30 (owner approved 2026-12-29: "Save it"; Rules repo
// plan/NEW-YEAR-DESIGN.md, picture plan/pictures/mockups/radar-red-blue.mp4,
// colour only): the radar light turning around Home's button while online
// keeps EXACTLY today's animation (size, speed, opacity, timing); only its
// colour follows the button: sheet up (red STOP button) the same red as the
// button (design 26), sheet down (blue ON button) the same blue as the
// button.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';

import '_home.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Color _disc(WidgetTester tester) =>
    (tester.widget<DecoratedBox>(_key('home-go-blue')).decoration
            as BoxDecoration)
        .color!;

/// Paints Home's live radar light on its own and reads, without
/// premultiplied alpha, the strongest pixel just behind its lead: the
/// light's own colour and its strongest opacity.
Future<({Color colour, double alpha})> _light(WidgetTester tester) async {
  final paint = tester.widget<CustomPaint>(_key('home-go-light'));
  final painter = paint.painter!;
  const scale = 4.0;
  const side = HomeGoLook.size;
  final px = (side * scale).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);
  painter.paint(canvas, const Size.square(side));
  final picture = recorder.endRecording();
  final bytes = (await tester.runAsync(() async {
    final image = await picture.toImage(px, px);
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    image.dispose();
    return data!;
  }))!;
  picture.dispose();
  var best = -1;
  var at = 0;
  for (var i = 0; i < bytes.lengthInBytes; i += 4) {
    final a = bytes.getUint8(i + 3);
    if (a > best) {
      best = a;
      at = i;
    }
  }
  return (
    colour: Color.fromARGB(
      255,
      bytes.getUint8(at),
      bytes.getUint8(at + 1),
      bytes.getUint8(at + 2),
    ),
    alpha: best / 255,
  );
}

Matcher _near(Color target) => predicate<Color>(
  (c) =>
      ((c.r - target.r) * 255).abs() <= 6 &&
      ((c.g - target.g) * 255).abs() <= 6 &&
      ((c.b - target.b) * 255).abs() <= 6,
  'within 6/255 of $target',
);

/// The strongest pixel of today's light (#8DB2F2 at 0.85, blurred),
/// measured with this same reading on dbb18aa before design 30.
const _todayAlpha = 0.698;

void main() {
  testWidgets('design 30: sheet down, the radar light is the button\'s blue; '
      'sheet up, the button\'s red; back down, blue again', (tester) async {
    final session = await pumpHome(tester, language: 'fr');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 40);

    // Sheet down: the blue ON button, its light the same blue.
    expect(_disc(tester), HomeGoLook.blue);
    expect(_key('home-go-light'), findsOneWidget);
    final down = await _light(tester);
    expect(down.colour, _near(HomeGoLook.blue));
    // Today's opacity, unchanged (measured on today's light, dbb18aa).
    expect(down.alpha, closeTo(_todayAlpha, 0.04));

    // Sheet up: the red STOP button, its light the same red (design 26).
    await open(tester);
    expect(_disc(tester), HomeGoLook.stopRed);
    expect(_key('home-go-light'), findsOneWidget);
    final up = await _light(tester);
    expect(up.colour, _near(HomeGoLook.stopRed));
    // Only the colour: the same opacity both ways.
    expect(up.alpha, closeTo(down.alpha, 0.04));

    // Sheet down again: blue again.
    panel(tester).close();
    await frames(tester, 20);
    expect(_disc(tester), HomeGoLook.blue);
    expect((await _light(tester)).colour, _near(HomeGoLook.blue));
    await close(tester);
  });

  test('design 30: today\'s animation is untouched (size, speed, opacity)', () {
    expect(HomeGoLook.turn, const Duration(milliseconds: 3600));
    expect(HomeGoLightPainter.stroke, 3.2);
    expect(HomeGoLightPainter.tail, closeTo(3.14159265 * 0.55, 1e-6));
    expect(HomeGoLook.size, 76.9);
  });
}
