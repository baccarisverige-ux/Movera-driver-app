import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// T18 (owner approved, APPROVED-driver-home.png): the flat bar's two thin
/// icons, drawn on the picture's sizes (px / 3.069): left two horizontal
/// arrows (Preferences), right a 3 x 3 keypad of small rings (the quick
/// pages).
abstract final class HomeBarLook {
  static const double icon = 20.2;

  /// The bar's height over the phone's own bottom edge.
  static const double height = 72;

  /// The icons' middles from the screen's sides, and over the bar's foot.
  static const double side = 39.4;
}

class HomeArrowsIcon extends StatelessWidget {
  const HomeArrowsIcon({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey<String>('home-bar-arrows-icon'),
    size: const Size.square(HomeBarLook.icon),
    painter: _ArrowsPainter(MoveraTokens.of(context).barIcon),
  );
}

class _ArrowsPainter extends CustomPainter {
  const _ArrowsPainter(this.ink);

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on 20 pt.
    canvas.scale(size.width / 20);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Top: to the right.
    canvas.drawPath(
      Path()
        ..moveTo(1, 6.2)
        ..lineTo(18.6, 6.2)
        ..moveTo(14.2, 1.9)
        ..lineTo(18.6, 6.2)
        ..lineTo(14.2, 10.5),
      line,
    );
    // Bottom: to the left.
    canvas.drawPath(
      Path()
        ..moveTo(19, 13.8)
        ..lineTo(1.4, 13.8)
        ..moveTo(5.8, 9.5)
        ..lineTo(1.4, 13.8)
        ..lineTo(5.8, 18.1),
      line,
    );
  }

  @override
  bool shouldRepaint(_ArrowsPainter oldDelegate) => oldDelegate.ink != ink;
}

class HomeKeypadIcon extends StatelessWidget {
  const HomeKeypadIcon({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey<String>('home-bar-keypad-icon'),
    size: const Size.square(HomeBarLook.icon),
    painter: _KeypadPainter(MoveraTokens.of(context).barIcon),
  );
}

class _KeypadPainter extends CustomPainter {
  const _KeypadPainter(this.ink);

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 20);
    final ring = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final x in const [3.2, 10.0, 16.8]) {
      for (final y in const [3.2, 10.0, 16.8]) {
        canvas.drawCircle(Offset(x, y), 2.3, ring);
      }
    }
  }

  @override
  bool shouldRepaint(_KeypadPainter oldDelegate) => oldDelegate.ink != ink;
}
