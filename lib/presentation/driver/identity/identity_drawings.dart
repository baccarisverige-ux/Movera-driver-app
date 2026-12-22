import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Job 33 (approved 2026-12-22): the thin-line drawings of the identity
/// check, one style, own work. All on a 350 x 380 canvas; a photo with the
/// same crop (35:38) takes the place of each one (`identity_pictures.dart`).
class IdentityDrawing extends StatelessWidget {
  const IdentityDrawing(this.page, {super.key});

  /// 0 to 3: the story. 4: "done". 5: "we will check it for you" (picture 3
  /// without its tick).
  final int page;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _Drawing(page), size: Size.infinite);
}

const _ink = Color(0xFF12201C);
const _ground = Color(0xFFF6F7F5);
const _shade = Color(0xFFE6EAE7);
const _shade2 = Color(0xFFD6DCD8);

class _Drawing extends CustomPainter {
  _Drawing(this.page);
  final int page;

  static Paint _line([double width = 1.3, Color color = _ink]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static Paint _fill(Color color) => Paint()..color = color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(_ground, BlendMode.src);
    // Like BoxFit.cover for a photo.
    final scale = math.max(size.width / 350, size.height / 380);
    canvas
      ..translate(
        (size.width - 350 * scale) / 2,
        (size.height - 380 * scale) / 2,
      )
      ..scale(scale);
    switch (page) {
      case 0:
        _verify(canvas);
      case 1:
        _ready(canvas);
      case 2:
        _turn(canvas);
      case 3 || 5:
        _check(canvas);
      default:
        _done(canvas);
    }
  }

  /// A calm portrait. [look] -1 to 1 turns the face to a side.
  void _person(
    Canvas canvas,
    Offset at,
    double scale, {
    double look = 0,
    bool body = true,
  }) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale);
    final line = _line(1.3 / scale);
    final x = look * 11; // the features move with the turn
    if (body) {
      final shirt = Path()
        ..moveTo(-17, 72)
        ..cubicTo(-34, 86, -82, 84, -96, 150)
        ..lineTo(96, 150)
        ..cubicTo(82, 84, 34, 86, 17, 72)
        ..quadraticBezierTo(0, 96, -17, 72)
        ..close();
      canvas
        ..drawPath(shirt, _fill(_shade2))
        ..drawPath(
          Path()
            ..moveTo(-96, 150)
            ..cubicTo(-82, 84, -34, 86, -17, 72)
            ..quadraticBezierTo(0, 96, 17, 72)
            ..cubicTo(34, 86, 82, 84, 96, 150),
          line,
        );
      final neck = Path()
        ..moveTo(-16, 40)
        ..lineTo(-17, 72)
        ..quadraticBezierTo(0, 96, 17, 72)
        ..lineTo(16, 40)
        ..close();
      canvas
        ..drawPath(neck, _fill(Colors.white))
        ..drawLine(const Offset(-16, 48), const Offset(-17, 72), line)
        ..drawLine(const Offset(16, 48), const Offset(17, 72), line);
    }
    // Ears: the one turned away hides.
    for (final side in const [-1.0, 1.0]) {
      if (look * side > 0.4) continue;
      final ear = Path()
        ..moveTo(side * 39, -6)
        ..cubicTo(side * 49, -12, side * 50, 12, side * 37, 16);
      canvas
        ..drawPath(ear, _fill(Colors.white))
        ..drawPath(ear, line);
    }
    final face = Path()
      ..moveTo(-40, -20)
      ..cubicTo(-41, 22, -25, 50, x * 0.5, 56)
      ..cubicTo(25, 50, 41, 22, 40, -20)
      ..cubicTo(38, -60, -38, -60, -40, -20)
      ..close();
    canvas
      ..drawPath(face, _fill(Colors.white))
      ..drawPath(face, line);
    final hair = Path()
      ..moveTo(-41, -8)
      ..cubicTo(-53, -56, -26, -80, 4, -78)
      ..cubicTo(38, -78, 52, -50, 41, -8)
      ..cubicTo(40, -26, 34, -35, math.min(22 + x, 27), -43)
      ..cubicTo(6 + x, -28, -34, -34, -41, -8)
      ..close();
    canvas
      ..drawPath(hair, _fill(_shade2))
      ..drawPath(hair, line);
    void stroke(
      double x0,
      double y0,
      double cx,
      double cy,
      double x1,
      double y1,
    ) => canvas.drawPath(
      Path()
        ..moveTo(x0 + x, y0)
        ..quadraticBezierTo(cx + x, cy, x1 + x, y1),
      line,
    );
    stroke(-25, -9, -18, -13, -10, -10); // brows
    stroke(25, -9, 18, -13, 10, -10);
    stroke(-23, 1, -17, -4, -11, 1); // eyes
    stroke(23, 1, 17, -4, 11, 1);
    canvas
      ..drawCircle(Offset(-17 + x, 0.5), 1.7, _fill(_ink))
      ..drawCircle(Offset(17 + x, 0.5), 1.7, _fill(_ink));
    stroke(look * 4, 2, -5 + look * 8, 18, 3 + look * 3, 18); // nose
    stroke(-11, 32, 0, 39, 11, 32); // mouth
    canvas.restore();
  }

  void _ring(
    Canvas canvas,
    Offset at,
    double inner,
    double outer, {
    int lines = 72,
    double strongFrom = 2,
    double strongTo = 1,
  }) {
    for (var i = 0; i < lines; i++) {
      final part = i / lines;
      final strong = part >= strongFrom && part <= strongTo;
      final way = Offset(
        math.sin(part * 2 * math.pi),
        -math.cos(part * 2 * math.pi),
      );
      canvas.drawLine(
        at + way * inner,
        at + way * (strong ? outer + 6 : outer),
        _line(strong ? 1.8 : 1),
      );
    }
  }

  void _round(Canvas canvas, Offset at, double r, void Function() inside) {
    final circle = Rect.fromCircle(center: at, radius: r);
    canvas
      ..save()
      ..clipPath(Path()..addOval(circle))
      ..drawOval(circle, _fill(Colors.white));
    inside();
    canvas
      ..restore()
      ..drawOval(circle, _line());
  }

  /// 1: the phone, and the face in its ring.
  void _verify(Canvas canvas) {
    canvas.drawCircle(const Offset(175, 196), 142, _fill(_shade));
    final phone = RRect.fromRectAndRadius(
      const Rect.fromLTWH(88, 34, 174, 326),
      const Radius.circular(30),
    );
    canvas
      ..drawRRect(phone, _fill(Colors.white))
      ..drawRRect(phone, _line(1.5))
      ..drawRRect(phone.deflate(7), _line(0.8))
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(175, 54), width: 44, height: 11),
          const Radius.circular(6),
        ),
        _fill(_ink),
      );
    const c = Offset(175, 176);
    _round(canvas, c, 57, () => _person(canvas, c + const Offset(0, -2), 0.62));
    _ring(canvas, c, 62, 69);
    canvas
      ..drawLine(const Offset(140, 272), const Offset(210, 272), _line())
      ..drawLine(
        const Offset(152, 285),
        const Offset(198, 285),
        _line(1, const Color(0xFF9AA39F)),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(112, 312, 126, 26),
          const Radius.circular(9),
        ),
        _fill(_ink),
      );
  }

  /// 2: light from the window; glasses and cap on the table.
  void _ready(Canvas canvas) {
    const window = Rect.fromLTWH(48, 36, 254, 232);
    canvas
      ..drawRect(window, _fill(_shade))
      ..drawRect(window, _line())
      ..drawLine(const Offset(48, 118), const Offset(302, 118), _line(0.9))
      ..drawLine(const Offset(232, 36), const Offset(232, 268), _line(0.9));
    const sun = Offset(267, 78);
    canvas
      ..drawCircle(sun, 15, _fill(Colors.white))
      ..drawCircle(sun, 15, _line());
    for (var i = 0; i < 12; i++) {
      final way = Offset(math.cos(i * math.pi / 6), math.sin(i * math.pi / 6));
      canvas.drawLine(sun + way * 20, sun + way * 26, _line(1.1));
    }
    _person(canvas, const Offset(150, 164), 1.12);
    const table = Rect.fromLTWH(0, 302, 350, 78);
    canvas
      ..drawRect(table, _fill(const Color(0xFFEDF0EE)))
      ..drawLine(const Offset(0, 302), const Offset(350, 302), _line());
    // Sunglasses.
    for (final x in const [70.0, 118.0]) {
      final lens = RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset(x, 336), width: 36, height: 26),
        topLeft: const Radius.circular(7),
        topRight: const Radius.circular(7),
        bottomLeft: const Radius.circular(14),
        bottomRight: const Radius.circular(14),
      );
      canvas.drawRRect(lens, _fill(_ink));
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(88, 330)
          ..quadraticBezierTo(94, 325, 100, 330),
        _line(1.6),
      )
      ..drawPath(
        Path()
          ..moveTo(52, 329)
          ..lineTo(40, 322)
          ..moveTo(136, 329)
          ..lineTo(148, 322),
        _line(1.6),
      );
    // The cap.
    final cap = Path()
      ..moveTo(212, 346)
      ..cubicTo(210, 304, 276, 304, 276, 346)
      ..close();
    final peak = Path()
      ..moveTo(262, 346)
      ..cubicTo(284, 340, 308, 344, 316, 353)
      ..cubicTo(296, 354, 274, 354, 262, 346)
      ..close();
    canvas
      ..drawPath(cap, _fill(_shade2))
      ..drawPath(cap, _line())
      ..drawPath(peak, _fill(_ink))
      ..drawPath(peak, _line())
      ..drawPath(
        Path()
          ..moveTo(244, 314)
          ..quadraticBezierTo(238, 330, 240, 346),
        _line(0.9),
      )
      ..drawCircle(const Offset(244, 313), 2.2, _fill(_ink));
  }

  /// 3: the head turns, and its side of the ring answers.
  void _turn(Canvas canvas) {
    const c = Offset(175, 190);
    _round(canvas, c, 118, () {
      canvas.drawColor(_shade, BlendMode.srcIn);
      canvas.drawRect(Rect.fromCircle(center: c, radius: 118), _fill(_shade));
      _person(canvas, c + const Offset(4, 2), 1.2, look: 1);
    });
    _ring(canvas, c, 127, 138, lines: 96, strongFrom: 0.125, strongTo: 0.375);
    void arrow(Offset tip, Offset way) {
      final side = Offset(-way.dy, way.dx);
      canvas.drawPath(
        Path()
          ..moveTo((tip - way * 6 + side * 7).dx, (tip - way * 6 + side * 7).dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(
            (tip - way * 6 - side * 7).dx,
            (tip - way * 6 - side * 7).dy,
          ),
        _line(1.6),
      );
    }

    arrow(const Offset(338, 190), const Offset(1, 0));
    arrow(const Offset(12, 190), const Offset(-1, 0));
    arrow(const Offset(175, 27), const Offset(0, -1));
    arrow(const Offset(175, 353), const Offset(0, 1));
  }

  /// 4: the scan beside the ID and the profile photo.
  void _check(Canvas canvas) {
    canvas.drawCircle(const Offset(175, 190), 142, _fill(_shade));
    const scan = Offset(175, 252);
    canvas.drawPath(
      Path()
        ..moveTo(108, 152)
        ..quadraticBezierTo(108, 176, 118, 192)
        ..moveTo(256, 160)
        ..quadraticBezierTo(252, 178, 234, 193),
      _line(1),
    );
    // The ID card.
    canvas
      ..save()
      ..translate(108, 100)
      ..rotate(-0.09);
    final card = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 158, height: 100),
      const Radius.circular(12),
    );
    canvas
      ..drawRRect(card, _fill(Colors.white))
      ..drawRRect(card, _line());
    final photo = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-66, -34, 52, 66),
      const Radius.circular(6),
    );
    canvas
      ..save()
      ..clipRRect(photo)
      ..drawRRect(photo, _fill(_shade));
    _person(canvas, const Offset(-40, -2), 0.42);
    canvas
      ..restore()
      ..drawRRect(photo, _line(1));
    for (final (y, w) in const [
      (-26.0, 62.0),
      (-10.0, 48.0),
      (6.0, 56.0),
      (22.0, 34.0),
    ]) {
      canvas.drawLine(
        Offset(0, y),
        Offset(w, y),
        _line(y == -26 ? 1.6 : 1, y == -26 ? _ink : const Color(0xFF9AA39F)),
      );
    }
    canvas.restore();
    // The profile photo.
    const profile = Offset(262, 112);
    _round(canvas, profile, 46, () {
      canvas.drawCircle(profile, 46, _fill(_shade));
      _person(canvas, profile + const Offset(0, 2), 0.5);
    });
    // The scan.
    _round(canvas, scan, 62, () => _person(canvas, scan, 0.68));
    _ring(canvas, scan, 68, 76);
    if (page == 3) _tick(canvas, const Offset(226, 306), 17);
  }

  void _tick(Canvas canvas, Offset at, double r) => canvas
    ..drawCircle(at, r + 3, _fill(_ground))
    ..drawCircle(at, r, _fill(_ink))
    ..drawPath(
      Path()
        ..moveTo(at.dx - r * 0.42, at.dy + r * 0.04)
        ..lineTo(at.dx - r * 0.1, at.dy + r * 0.36)
        ..lineTo(at.dx + r * 0.46, at.dy - r * 0.32),
      _line(1.8, Colors.white),
    );

  /// 5: the road ahead.
  void _done(Canvas canvas) {
    const sun = Offset(175, 176);
    canvas
      ..drawCircle(sun, 104, _fill(_shade))
      ..drawCircle(sun, 104, _line(1));
    _ring(canvas, sun, 113, 121, lines: 96);
    canvas.drawRect(const Rect.fromLTWH(0, 262, 350, 118), _fill(_ground));
    // The town.
    final town = Path()
      ..moveTo(0, 262)
      ..lineTo(28, 262)
      ..lineTo(28, 206)
      ..lineTo(62, 206)
      ..lineTo(62, 232)
      ..lineTo(88, 232)
      ..lineTo(88, 176)
      ..lineTo(100, 164)
      ..lineTo(112, 176)
      ..lineTo(112, 262)
      ..moveTo(236, 262)
      ..lineTo(236, 192)
      ..lineTo(268, 192)
      ..lineTo(268, 222)
      ..lineTo(292, 222)
      ..lineTo(292, 182)
      ..lineTo(322, 182)
      ..lineTo(322, 262)
      ..lineTo(350, 262);
    canvas
      ..drawPath(town, _fill(Colors.white))
      ..drawPath(town, _line(1));
    for (final (x, y) in const [
      (38.0, 218.0), (50.0, 218.0), (38.0, 234.0), (50.0, 234.0), //
      (100.0, 188.0), (100.0, 204.0), (247.0, 206.0), (258.0, 206.0),
      (247.0, 222.0), (302.0, 196.0), (312.0, 196.0), (302.0, 212.0),
      (312.0, 212.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 6), _line(1));
    }
    canvas
      ..drawRect(
        const Rect.fromLTWH(0, 300, 350, 80),
        _fill(const Color(0xFFEDF0EE)),
      )
      ..drawLine(const Offset(0, 300), const Offset(350, 300), _line());
    for (var x = 14.0; x < 350; x += 46) {
      canvas.drawLine(Offset(x, 338), Offset(x + 22, 338), _line(1.2));
    }
    // The car.
    canvas
      ..save()
      ..translate(175, 300);
    final car = Path()
      ..moveTo(-112, -14)
      ..cubicTo(-116, -34, -108, -42, -84, -46)
      ..cubicTo(-62, -50, -54, -76, -28, -80)
      ..cubicTo(-6, -83, 22, -83, 38, -76)
      ..cubicTo(54, -69, 60, -56, 72, -48)
      ..cubicTo(98, -45, 114, -38, 114, -20)
      ..lineTo(112, -12)
      ..lineTo(-108, -12)
      ..close();
    final glass = Path()
      ..moveTo(-54, -48)
      ..cubicTo(-46, -62, -40, -71, -26, -73)
      ..lineTo(2, -75)
      ..lineTo(2, -48)
      ..close()
      ..moveTo(9, -48)
      ..lineTo(9, -75)
      ..cubicTo(30, -75, 40, -68, 54, -48)
      ..close();
    canvas
      ..drawPath(car, _fill(Colors.white))
      ..drawPath(car, _line(1.5))
      ..drawPath(glass, _fill(_shade2))
      ..drawPath(glass, _line(1))
      ..drawLine(const Offset(5.5, -48), const Offset(4, -16), _line(0.9))
      ..drawLine(const Offset(-18, -38), const Offset(-8, -38), _line(1.4))
      ..drawLine(const Offset(24, -38), const Offset(34, -38), _line(1.4))
      ..drawLine(const Offset(-110, -32), const Offset(-98, -34), _line(1.8))
      ..drawLine(const Offset(111, -33), const Offset(100, -36), _line(1.8))
      // The taxi sign.
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-10, -92, 26, 10),
          const Radius.circular(3),
        ),
        _fill(_ink),
      );
    for (final x in const [-66.0, 68.0]) {
      canvas
        ..drawCircle(Offset(x, -12), 21, _fill(_ground))
        ..drawCircle(Offset(x, -12), 17, _fill(_ink))
        ..drawCircle(Offset(x, -12), 9, _fill(Colors.white))
        ..drawCircle(Offset(x, -12), 2, _fill(_ink));
    }
    canvas.restore();
    _tick(canvas, const Offset(175, 122), 22);
  }

  @override
  bool shouldRepaint(covariant _Drawing old) => old.page != page;
}
