import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Small two-tone stopwatch for driving time (original Movera drawing).
/// The dark part of its dial shows how much of today's limit is used; it
/// rests at a quarter, so the stopwatch keeps its shape before that.
class DrivingTimeGauge extends StatelessWidget {
  const DrivingTimeGauge({
    super.key,
    required this.used,
    this.size = 30,
    this.color = const Color(0xFF465F78),
    this.track = const Color(0xFFA3B4CA),
  });

  static const double rest = 0.25;

  /// 0..1 of the daily limit.
  final double used;
  final double size;
  final Color color;
  final Color track;

  /// The dark part of the dial, 0..1.
  double get dial => math.max(rest, used.clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GaugePainter(dial, color, track),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.dial, this.color, this.track);

  final double dial;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 64 x 64 grid, then scaled.
    canvas.save();
    canvas.scale(size.width / 64);
    const center = Offset(32, 36);
    const radius = 23.0;
    final ink = Paint()..color = color;
    RRect bar(double x, double y, double w, double h) =>
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h),
          const Radius.circular(2.5),
        );
    // Top button with its stem, and the side button.
    canvas.drawRRect(bar(26, 4, 12, 6), ink);
    canvas.drawRect(const Rect.fromLTWH(29.5, 8, 5, 7), ink);
    canvas.save();
    canvas.translate(52, 15);
    canvas.rotate(math.pi / 4);
    canvas.drawRRect(bar(-4, -3, 9, 5.5), ink);
    canvas.restore();
    // The dial, its used part and the ring.
    canvas.drawCircle(center, radius, Paint()..color = track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      dial * 2 * math.pi,
      true,
      ink,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.dial != dial || old.color != color || old.track != track;
}
