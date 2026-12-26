import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/support_choices.dart';
import 'package:movera/presentation/driver/support/support_opening.dart';

/// The AI's part of a support chat (owner 2026-12-25, pictures chat-2-3 and
/// chat-2-4, movement support-ai-5.mp4; contract 0.18.323). Shown only while
/// the server says that the AI has the conversation.

/// Seconds that go on for as long as it is shown; 0 with less motion.
class _Seconds extends StatefulWidget {
  const _Seconds({required this.builder});

  final Widget Function(Animation<double> seconds) builder;

  @override
  State<_Seconds> createState() => _SecondsState();
}

class _SecondsState extends State<_Seconds>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = supportClock(this, 60);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock
        ..stop()
        ..value = 0;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_clock);
}

/// The robot and three dots: the AI writes.
class SupportAiWrites extends StatelessWidget {
  const SupportAiWrites({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 11.3),
    child: Row(
      children: [
        const SupportRobot(size: 41.3, moves: true),
        const SizedBox(width: 8),
        _Seconds(builder: (seconds) => SupportDots(clock: seconds)),
      ],
    ),
  );
}

/// Yes and No under the server's question; null: his answer is on its way.
class SupportYesNo extends StatelessWidget {
  const SupportYesNo({super.key, required this.onAnswer});

  final void Function(bool yes)? onAnswer;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 7.7),
    child: Wrap(
      spacing: 7.3,
      children: [
        for (final (yes, name, label) in [
          (true, 'live-ticket-answer-yes', tr.supportYes),
          (false, 'live-ticket-answer-no', tr.supportNo),
        ])
          SupportChoice(
            key: ValueKey<String>(name),
            label: label,
            onTap: onAnswer == null ? null : (_) => onAnswer!(yes),
          ),
      ],
    ),
  );
}

/// The AI's round picture, a drawn robot. [moves]: it looks around while it
/// writes.
class SupportRobot extends StatelessWidget {
  const SupportRobot({super.key, required this.size, this.moves = false});

  final double size;
  final bool moves;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: ClipOval(
        child: moves
            ? _Seconds(
                builder: (seconds) => CustomPaint(
                  size: Size.square(size),
                  painter: _Robot(seconds),
                ),
              )
            : CustomPaint(size: Size.square(size), painter: const _Robot(null)),
      ),
    ),
  );
}

/// The drawing of the picture, 120 wide.
class _Robot extends CustomPainter {
  const _Robot(this.seconds) : super(repaint: seconds);

  /// Null, or 0 with less motion: it stands still.
  final Animation<double>? seconds;

  static const _blue = Color(0xFF048BFF);
  static const _metal = Color(0xFF9FB1C6);

  static Paint _down(Rect box, Color from, Color to) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [from, to],
    ).createShader(box);

  static RRect _box(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  static Paint _white(Rect box) =>
      _down(box, Colors.white, const Color(0xFFDCE5F0));

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds?.value ?? 0;
    final moves = t > 0;
    canvas.scale(size.width / 120);
    const all = Rect.fromLTWH(0, 0, 120, 120);
    canvas.drawRect(
      all,
      _down(all, const Color(0xFFCFE7FF), const Color(0xFF8FC6FF)),
    );
    // The body, with Movera's pin.
    final body = Path()
      ..moveTo(24, 122)
      ..cubicTo(24, 100, 39, 89, 60, 89)
      ..cubicTo(81, 89, 96, 100, 96, 122)
      ..close();
    canvas
      ..drawPath(body, _white(body.getBounds()))
      ..drawPath(
        Path()
          ..moveTo(60, 114)
          ..cubicTo(56, 110, 51.5, 105.7, 51.5, 101)
          ..arcToPoint(
            const Offset(68.5, 101),
            radius: const Radius.circular(8.5),
          )
          ..cubicTo(68.5, 105.7, 64, 110, 60, 114)
          ..close(),
        Paint()..color = _blue,
      )
      ..drawCircle(const Offset(60, 101), 3.3, Paint()..color = Colors.white)
      ..drawRRect(_box(51, 80, 18, 13, 4), Paint()..color = _metal);

    // The head nods and turns.
    canvas.save();
    if (moves) {
      const middle = Offset(60, 48);
      canvas
        ..translate(middle.dx, middle.dy - 2.2 * math.sin(t * 4).abs())
        ..rotate(4 * math.sin(t * 2.6) * math.pi / 180)
        ..translate(-middle.dx, -middle.dy);
    }
    const head = Rect.fromLTWH(26, 29, 68, 56);
    const glass = Rect.fromLTWH(34, 39, 52, 35);
    canvas
      ..drawLine(
        const Offset(60, 30),
        const Offset(60, 19),
        Paint()
          ..color = _metal
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(
        const Offset(60, 16),
        5 * (moves ? 1 + .35 * math.sin(t * 8) : 1),
        Paint()..color = _blue,
      )
      ..drawRRect(_box(19, 45, 13, 24, 6.5), Paint()..color = _blue)
      ..drawRRect(_box(88, 45, 13, 24, 6.5), Paint()..color = _blue)
      ..drawRRect(
        RRect.fromRectAndRadius(head, const Radius.circular(25)),
        _white(head),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(glass, const Radius.circular(16.5)),
        _down(glass, const Color(0xFF232A36), const Color(0xFF0C1017)),
      );
    // The eyes look left and right, and blink.
    final aside = moves ? 3.5 * math.sin(t * 3.2) : 0.0;
    final open = moves && t % 2.4 > 2.26 ? .12 : 1.0;
    for (final x in const [45.5, 66.5]) {
      canvas.drawRRect(
        _box(x + aside, 56 - 7 * open, 8, 14 * open, 4 * open),
        Paint()..color = const Color(0xFF6CC4FF),
      );
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(41, 44)
          ..cubicTo(45, 41, 50, 40.7, 55, 40.7),
        Paint()
          ..color = const Color(0x38FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Robot old) => old.seconds != seconds;
}
