import 'package:flutter/material.dart';

/// The two-tone pictures of the driver's cancel reasons (decision 319,
/// plan/pictures/driver-trip-sheet/cancel4.cjs in the Rules repo): the same
/// lines on a 24 x 24 field, drawn sharp at every size.
enum CancelIcon {
  person,
  personCross,
  personAlert,
  chatCross,
  shield,
  car,
  dots,
  wrench,
  flag,
  clock,
  pin,
  carAlert,
}

/// [icon] in its light circle.
class CancelReasonIcon extends StatelessWidget {
  const CancelReasonIcon(
    this.icon, {
    super.key,
    required this.circle,
    required this.size,
  });

  final CancelIcon icon;
  final double circle, size;

  @override
  Widget build(BuildContext context) => Container(
    width: circle,
    height: circle,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: _CancelIconPainter._ground,
    ),
    child: CustomPaint(
      size: Size.square(size),
      painter: _CancelIconPainter(icon),
    ),
  );
}

class _CancelIconPainter extends CustomPainter {
  const _CancelIconPainter(this.icon);

  final CancelIcon icon;

  static const _dark = Color(0xFF465F78);
  static const _light = Color(0xFFA3B4CA);
  static const _face = Color(0xFFD5DEEA);
  static const _white = Color(0xFFFFFFFF);
  static const _ground = Color(0xFFEFF0F5);

  @override
  bool shouldRepaint(_CancelIconPainter old) => old.icon != icon;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    void fill(Path path, Color color) =>
        canvas.drawPath(path, Paint()..color = color);
    void line(Path path, Color color, double width) => canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    Path circle(double x, double y, double r) =>
        Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    switch (icon) {
      case CancelIcon.person:
        fill(circle(12, 8, 4.1), _dark);
        fill(
          Path()
            ..moveTo(4.5, 20.5)
            ..cubicTo(4.5, 16, 7.7, 13.6, 12, 13.6)
            ..cubicTo(16.3, 13.6, 19.5, 16, 19.5, 20.5)
            ..close(),
          _light,
        );
      case CancelIcon.personCross:
        fill(circle(11, 8, 4.1), _dark);
        fill(
          Path()
            ..moveTo(3.5, 20.5)
            ..cubicTo(3.5, 16, 6.7, 13.6, 11, 13.6)
            ..cubicTo(15.3, 13.6, 18.5, 16, 18.5, 20.5)
            ..close(),
          _light,
        );
        line(
          Path()
            ..moveTo(17.5, 3)
            ..lineTo(21.5, 7)
            ..moveTo(21.5, 3)
            ..lineTo(17.5, 7),
          _dark,
          1.9,
        );
      case CancelIcon.personAlert:
        fill(circle(11, 8, 4.1), _dark);
        fill(
          Path()
            ..moveTo(3.5, 20.5)
            ..cubicTo(3.5, 16, 6.7, 13.6, 11, 13.6)
            ..cubicTo(15.3, 13.6, 18.5, 16, 18.5, 20.5)
            ..close(),
          _light,
        );
        line(
          Path()
            ..moveTo(20, 3)
            ..lineTo(20, 7.2)
            ..moveTo(20, 9.9)
            ..lineTo(20, 10),
          _dark,
          2.1,
        );
      case CancelIcon.chatCross:
        fill(
          Path()
            ..moveTo(5.5, 3.5)
            ..lineTo(18.5, 3.5)
            ..arcToPoint(
              const Offset(21, 6),
              radius: const Radius.circular(2.5),
              clockwise: true,
            )
            ..lineTo(21, 15)
            ..arcToPoint(
              const Offset(18.5, 17.5),
              radius: const Radius.circular(2.5),
              clockwise: true,
            )
            ..lineTo(12, 17.5)
            ..lineTo(7.5, 21.5)
            ..lineTo(7.5, 17.5)
            ..lineTo(5.5, 17.5)
            ..arcToPoint(
              const Offset(3, 15),
              radius: const Radius.circular(2.5),
              clockwise: true,
            )
            ..lineTo(3, 6)
            ..arcToPoint(
              const Offset(5.5, 3.5),
              radius: const Radius.circular(2.5),
              clockwise: true,
            )
            ..close(),
          _dark,
        );
        line(
          Path()
            ..moveTo(9.5, 8)
            ..lineTo(14.5, 13)
            ..moveTo(14.5, 8)
            ..lineTo(9.5, 13),
          _white,
          2,
        );
      case CancelIcon.shield:
        fill(
          Path()
            ..moveTo(12, 2.3)
            ..lineTo(20, 5)
            ..lineTo(20, 11.3)
            ..cubicTo(20, 16.3, 16.7, 19.9, 12, 21.7)
            ..cubicTo(7.3, 19.9, 4, 16.3, 4, 11.3)
            ..lineTo(4, 5)
            ..close(),
          _dark,
        );
        fill(
          Path()
            ..moveTo(12, 2.3)
            ..lineTo(20, 5)
            ..lineTo(20, 11.3)
            ..cubicTo(20, 16.3, 16.7, 19.9, 12, 21.7)
            ..close(),
          _light,
        );
        line(
          Path()
            ..moveTo(12, 7.5)
            ..lineTo(12, 13)
            ..moveTo(12, 16.3)
            ..lineTo(12, 16.4),
          _white,
          2.3,
        );
      case CancelIcon.car:
        fill(
          Path()
            ..moveTo(3, 11.5)
            ..lineTo(5.1, 6.5)
            ..cubicTo(5.5, 5.4, 6.3, 4.9, 7.5, 4.9)
            ..lineTo(16.5, 4.9)
            ..cubicTo(17.7, 4.9, 18.5, 5.4, 18.9, 6.5)
            ..lineTo(21, 11.5)
            ..lineTo(21, 19)
            ..arcToPoint(
              const Offset(19.7, 20.3),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..lineTo(18.5, 20.3)
            ..arcToPoint(
              const Offset(17.2, 19),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..lineTo(17.2, 18)
            ..lineTo(6.8, 18)
            ..lineTo(6.8, 19)
            ..arcToPoint(
              const Offset(5.5, 20.3),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..lineTo(4.3, 20.3)
            ..arcToPoint(
              const Offset(3, 19),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..close(),
          _dark,
        );
        fill(
          Path()
            ..moveTo(6, 10.6)
            ..lineTo(7.3, 7.3)
            ..lineTo(16.7, 7.3)
            ..lineTo(18, 10.6)
            ..close(),
          _light,
        );
        fill(circle(7, 14.2, 1.3), _white);
        fill(circle(17, 14.2, 1.3), _white);
      case CancelIcon.dots:
        fill(circle(5.5, 12, 1.9), _dark);
        fill(circle(12, 12, 1.9), _dark);
        fill(circle(18.5, 12, 1.9), _dark);
      case CancelIcon.wrench:
        fill(
          Path()
            ..moveTo(21, 7.2)
            ..arcToPoint(
              const Offset(13.7, 12.2),
              radius: const Radius.circular(5.4),
              clockwise: true,
            )
            ..lineTo(6.8, 19.4)
            ..arcToPoint(
              const Offset(3.5, 16.2),
              radius: const Radius.circular(2.3),
              clockwise: true,
            )
            ..lineTo(10.8, 9.4)
            ..arcToPoint(
              const Offset(17, 3.1),
              radius: const Radius.circular(5.4),
              clockwise: true,
            )
            ..lineTo(13.9, 6.3)
            ..lineTo(14.5, 9.5)
            ..lineTo(17.8, 10.1)
            ..close(),
          _dark,
        );
      case CancelIcon.flag:
        line(
          Path()
            ..moveTo(5, 3)
            ..lineTo(5, 21.5),
          _dark,
          2.2,
        );
        fill(
          Path()
            ..moveTo(6, 3.7)
            ..cubicTo(10, 1.9, 13, 5.2, 19.5, 3.7)
            ..lineTo(17, 8.6)
            ..lineTo(19.5, 13.6)
            ..cubicTo(13, 15.2, 10, 12, 6, 13.7)
            ..close(),
          _light,
        );
      case CancelIcon.clock:
        fill(circle(12, 12, 8.7), _face);
        line(circle(12, 12, 8.7), _dark, 2.1);
        line(
          Path()
            ..moveTo(12, 7.2)
            ..lineTo(12, 12)
            ..lineTo(15.2, 14),
          _dark,
          2.1,
        );
      case CancelIcon.pin:
        fill(
          Path()
            ..moveTo(12, 2.3)
            ..arcToPoint(
              const Offset(18.9, 9.2),
              radius: const Radius.circular(6.9),
              clockwise: true,
            )
            ..cubicTo(18.9, 13.1, 15.2, 16.4, 12, 21.7)
            ..cubicTo(8.8, 16.4, 5.1, 13.1, 5.1, 9.2)
            ..arcToPoint(
              const Offset(12, 2.3),
              radius: const Radius.circular(6.9),
              clockwise: true,
            )
            ..close(),
          _dark,
        );
        fill(
          Path()
            ..moveTo(12, 2.3)
            ..arcToPoint(
              const Offset(18.9, 9.2),
              radius: const Radius.circular(6.9),
              clockwise: true,
            )
            ..cubicTo(18.9, 13.1, 15.2, 16.4, 12, 21.7)
            ..close(),
          _light,
        );
        fill(circle(12, 9.2, 2.5), _ground);
      case CancelIcon.carAlert:
        fill(
          Path()
            ..moveTo(3, 11.5)
            ..lineTo(5.1, 6.5)
            ..cubicTo(5.5, 5.4, 6.3, 4.9, 7.5, 4.9)
            ..lineTo(16.5, 4.9)
            ..cubicTo(17.7, 4.9, 18.5, 5.4, 18.9, 6.5)
            ..lineTo(21, 11.5)
            ..lineTo(21, 19)
            ..arcToPoint(
              const Offset(19.7, 20.3),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..lineTo(18.5, 20.3)
            ..arcToPoint(
              const Offset(17.2, 19),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..lineTo(17.2, 18)
            ..lineTo(6.8, 18)
            ..lineTo(6.8, 19)
            ..arcToPoint(
              const Offset(5.5, 20.3),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..lineTo(4.3, 20.3)
            ..arcToPoint(
              const Offset(3, 19),
              radius: const Radius.circular(1.3),
              clockwise: true,
            )
            ..close(),
          _dark,
        );
        fill(
          Path()
            ..moveTo(6, 10.6)
            ..lineTo(7.3, 7.3)
            ..lineTo(16.7, 7.3)
            ..lineTo(18, 10.6)
            ..close(),
          _light,
        );
        fill(circle(7, 14.2, 1.3), _white);
        fill(circle(17, 14.2, 1.3), _white);
        fill(
          Path()
            ..moveTo(18, 11.5)
            ..lineTo(23.5, 21)
            ..lineTo(12.5, 21)
            ..close(),
          _dark,
        );
        line(
          Path()
            ..moveTo(18, 11.5)
            ..lineTo(23.5, 21)
            ..lineTo(12.5, 21)
            ..close(),
          _ground,
          1.5,
        );
        line(
          Path()
            ..moveTo(18, 15)
            ..lineTo(18, 17.5)
            ..moveTo(18, 19.3)
            ..lineTo(18, 19.4),
          _white,
          1.5,
        );
    }
  }
}
