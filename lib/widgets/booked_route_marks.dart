import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/widgets/route_mark_pins.dart';

/// v0.18.179 (owner 2026-11-28, Bokade resor): the black and white pickup
/// and drop-off marks of a booked ride, the same on its map and beside its
/// addresses. Pickup: a white disc with an ink ring and an ink dot.
/// Drop-off: an ink rounded square with a white inner square. A stop is an
/// ink diamond with a white centre. No green, blue or red.
abstract final class BookedRouteMarks {
  static const Color ink = Color(0xFF12201C);

  /// Draws the mark of [kind] centred on [center], [size] wide.
  static void paintMark(
    Canvas canvas,
    Offset center,
    RouteMarkKind kind, {
    double size = 18,
  }) {
    final inkPaint = Paint()..color = ink;
    final white = Paint()..color = Colors.white;
    switch (kind) {
      case RouteMarkKind.pickup:
        final r = size / 2;
        canvas.drawCircle(center, r, white);
        canvas.drawCircle(
          center,
          r - size * 0.09,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = size * 0.16,
        );
        canvas.drawCircle(center, size * 0.17, inkPaint);
      case RouteMarkKind.dropoff:
        final outer = Rect.fromCenter(
          center: center,
          width: size * 0.92,
          height: size * 0.92,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(outer, Radius.circular(size * 0.24)),
          inkPaint,
        );
        final inner = Rect.fromCenter(
          center: center,
          width: size * 0.36,
          height: size * 0.36,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(inner, Radius.circular(size * 0.06)),
          white,
        );
      case RouteMarkKind.stop:
        final h = size * 0.46;
        Path diamond(double half) => Path()
          ..moveTo(center.dx, center.dy - half)
          ..lineTo(center.dx + half, center.dy)
          ..lineTo(center.dx, center.dy + half)
          ..lineTo(center.dx - half, center.dy)
          ..close();
        canvas.drawPath(diamond(h), inkPaint);
        canvas.drawPath(diamond(h * 0.4), white);
    }
  }

  /// Map pin: an ink drop with the kind's white glyph, the tip on the
  /// point. Anchor with [pinAnchor].
  static const Size pinSize = Size(30, 40);
  static const Offset pinAnchor = Offset(0.5, 0.97);

  static void paintPin(Canvas canvas, Size size, RouteMarkKind kind) {
    final cx = size.width / 2;
    const r = 13.0;
    final cy = r + 1.5;
    final tip = Offset(cx, size.height - 1.5);
    Path drop(double grow) => Path()
      ..moveTo(tip.dx, tip.dy + grow)
      ..cubicTo(
        cx - 5 - grow,
        cy + r * 0.95,
        cx - r - grow,
        cy + r * 0.45,
        cx - r - grow,
        cy,
      )
      ..arcToPoint(Offset(cx + r + grow, cy), radius: Radius.circular(r + grow))
      ..cubicTo(
        cx + r + grow,
        cy + r * 0.45,
        cx + 5 + grow,
        cy + r * 0.95,
        tip.dx,
        tip.dy + grow,
      )
      ..close();
    canvas.drawPath(
      drop(0).shift(const Offset(0, 1)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.3)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 2),
    );
    canvas.drawPath(drop(1.5), Paint()..color = Colors.white);
    canvas.drawPath(drop(0), Paint()..color = ink);
    final c = Offset(cx, cy);
    final white = Paint()..color = Colors.white;
    switch (kind) {
      case RouteMarkKind.pickup:
        canvas.drawCircle(c, 6.5, white);
        canvas.drawCircle(c, 3, Paint()..color = ink);
      case RouteMarkKind.dropoff:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: 11, height: 11),
            const Radius.circular(2.5),
          ),
          white,
        );
      case RouteMarkKind.stop:
        const h = 5.0;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - h)
            ..lineTo(c.dx + h, c.dy)
            ..lineTo(c.dx, c.dy + h)
            ..lineTo(c.dx - h, c.dy)
            ..close(),
          white,
        );
    }
  }

  static final Map<RouteMarkKind, BitmapDescriptor> _pins = {};

  /// The map pin of [kind] as a marker icon (painted once).
  static Future<BitmapDescriptor> pin(RouteMarkKind kind) async {
    final kept = _pins[kind];
    if (kept != null) return kept;
    const ratio = 3.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    paintPin(canvas, pinSize, kind);
    final image = await recorder.endRecording().toImage(
      (pinSize.width * ratio).ceil(),
      (pinSize.height * ratio).ceil(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return BitmapDescriptor.defaultMarker;
    final bitmap = RouteMarkPins.bitmapOf(data.buffer.asUint8List(), pinSize);
    _pins[kind] = bitmap;
    return bitmap;
  }
}

/// One black and white booked-ride mark as a widget (beside an address).
class BookedRouteMarkIcon extends StatelessWidget {
  const BookedRouteMarkIcon(this.kind, {super.key, this.size = 18});

  final RouteMarkKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _BookedMarkPainter(kind, size)),
  );
}

class _BookedMarkPainter extends CustomPainter {
  const _BookedMarkPainter(this.kind, this.size);

  final RouteMarkKind kind;
  final double size;

  @override
  void paint(Canvas canvas, Size s) => BookedRouteMarks.paintMark(
    canvas,
    s.center(Offset.zero),
    kind,
    size: size,
  );

  @override
  bool shouldRepaint(covariant _BookedMarkPainter old) =>
      old.kind != kind || old.size != size;
}
