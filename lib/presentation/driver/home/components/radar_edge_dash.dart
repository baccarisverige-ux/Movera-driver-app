import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/movera_radar_orb.dart';

/// The hollow round the radar (owner 26 Dec): a real circle of this radius
/// round the radar's own middle, joined to the straight edge by corners of
/// [_joint].
const double _hollowRadius = 60;
const double _joint = 11.3;

/// Top edge of the radar sheet from left to right, with the hollow going
/// [notchDepth] down: the one shape of the sheet ([RadarSheetClipper]), its
/// line and its moving light. The closed sheet's hollow is 58 deep (the
/// radar's middle stands 2 pt over the edge); as the sheet opens, the
/// circle rises out of it until the edge is straight. [outset]: the same
/// edge this far outside the sheet.
Path radarSheetTopEdge(
  Size size, {
  required double notchDepth,
  double cornerRadius = 0,
  bool includeCorners = false,
  double outset = 0,
}) {
  final top = -outset;
  final path = Path();
  final radius = cornerRadius.clamp(0.0, size.width / 2).toDouble();
  if (includeCorners && radius > 0) {
    path
      ..moveTo(0, radius)
      ..quadraticBezierTo(0, top, radius, top);
  } else {
    path.moveTo(radius, top);
  }
  if (notchDepth > 0) {
    final middle = Offset(size.width / 2, notchDepth - _hollowRadius);
    final down = _joint - middle.dy;
    const reach = _hollowRadius + _joint;
    final out = math.sqrt(math.max(0, reach * reach - down * down));
    // Where the joint meets the circle, on the line between their middles.
    final hollow = _hollowRadius - outset;
    final touch = middle + Offset(out, down) * (hollow / reach);
    path
      ..lineTo(middle.dx - out, top)
      ..arcToPoint(
        Offset(2 * middle.dx - touch.dx, touch.dy),
        radius: Radius.circular(_joint + outset),
      )
      ..arcToPoint(touch, radius: Radius.circular(hollow), clockwise: false)
      ..arcToPoint(
        Offset(middle.dx + out, top),
        radius: Radius.circular(_joint + outset),
      );
  }
  path.lineTo(size.width - radius, top);
  if (includeCorners && radius > 0) {
    path.quadraticBezierTo(size.width, top, size.width, radius);
  }
  return path;
}

/// The sheet's one thin light line, just outside its edge ([edgeLine]
/// wide), and a soft shadow upwards.
class RadarSheetOutline extends StatelessWidget {
  final double notchDepth;

  /// Null: the mode's [MoveraTokens.sheetEdge].
  final Color? color;

  const RadarSheetOutline({super.key, this.notchDepth = 58, this.color});

  /// The line's width.
  static const double edgeLine = .8;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RadarSheetOutlinePainter(
      notchDepth: notchDepth,
      color: color ?? MoveraTokens.of(context).sheetEdge,
    ),
    child: const SizedBox.expand(),
  );
}

class _RadarSheetOutlinePainter extends CustomPainter {
  final double notchDepth;
  final Color color;

  const _RadarSheetOutlinePainter({
    required this.notchDepth,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    // Past the screen's sides, so the shadow does not end at them.
    final sheet = radarSheetTopEdge(size, notchDepth: notchDepth)
      ..lineTo(size.width + 40, 0)
      ..lineTo(size.width + 40, size.height)
      ..lineTo(-40, size.height)
      ..lineTo(-40, 0)
      ..close();
    canvas
      ..save()
      // On the map only, never on the sheet itself.
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Rect.fromLTRB(0, -40, size.width, size.height))
          ..addPath(sheet, Offset.zero),
      )
      ..drawPath(
        sheet.shift(const Offset(0, -8 / 3)),
        Paint()
          ..color = const Color(0x1A1E2636)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16 / 3),
      )
      ..restore()
      ..drawPath(
        radarSheetTopEdge(
          size,
          notchDepth: notchDepth,
          outset: RadarSheetOutline.edgeLine / 2,
        ),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = RadarSheetOutline.edgeLine,
      );
  }

  @override
  bool shouldRepaint(covariant _RadarSheetOutlinePainter oldDelegate) =>
      oldDelegate.notchDepth != notchDepth || oldDelegate.color != color;
}

/// Radar live on the sheet edge: the whole top edge turns
/// [color], and a soft white light glides along it, left to right, on a loop.
/// Visible only when the caller mounts it (Trip radar ON).
class RadarEdgeDash extends StatefulWidget {
  final double notchDepth;
  final Color color;
  final Duration duration;

  const RadarEdgeDash({
    super.key,
    this.notchDepth = 58,
    this.color = MoveraRadarOrb.offerAccent,
    this.duration = const Duration(milliseconds: 2600),
  });

  @override
  State<RadarEdgeDash> createState() => _RadarEdgeDashState();
}

class _RadarEdgeDashState extends State<RadarEdgeDash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          painter: _RadarEdgeSweepPainter(
            progress: _controller.value,
            notchDepth: widget.notchDepth,
            color: widget.color,
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}

class _RadarEdgeSweepPainter extends CustomPainter {
  final double progress;
  final double notchDepth;
  final Color color;

  const _RadarEdgeSweepPainter({
    required this.progress,
    required this.notchDepth,
    required this.color,
  });

  /// Length of the light, in logical pixels along the edge.
  static const double _lightLength = 160;
  static const int _segments = 20;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    // The sheet's own thin line, a touch greyer, and the light on it.
    final edge = radarSheetTopEdge(
      size,
      notchDepth: notchDepth,
      outset: RadarSheetOutline.edgeLine / 2,
    );
    final metrics = edge.computeMetrics().toList();
    if (metrics.isEmpty) {
      return;
    }
    final metric = metrics.first;
    final total = metric.length;
    if (total <= 0) {
      return;
    }

    canvas.drawPath(
      edge,
      Paint()
        ..color = color.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = RadarSheetOutline.edgeLine,
    );

    // The light enters before the left corner and leaves after the right.
    final head =
        progress.clamp(0.0, 1.0) * (total + _lightLength) - _lightLength / 2;
    const step = _lightLength / _segments;
    final light = Color.lerp(color, Colors.white, 0.75)!;
    for (var i = 0; i < _segments; i++) {
      final from = head - _lightLength / 2 + i * step;
      final to = from + step + 0.6;
      if (to < 0 || from > total) {
        continue;
      }
      // Brightest in the middle of the light, fading to both ends.
      final k = 1 - ((i + 0.5) - _segments / 2).abs() / (_segments / 2);
      canvas.drawPath(
        metric.extractPath(from.clamp(0.0, total), to.clamp(0.0, total)),
        Paint()
          ..color = light.withValues(alpha: k)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 + 0.9 * k
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarEdgeSweepPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.notchDepth != notchDepth ||
        oldDelegate.color != color;
  }
}
