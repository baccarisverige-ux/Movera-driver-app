import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/identity/identity_texts.dart';

/// The round camera picture in its ring of thin lines. A quarter of the ring
/// turns green from its middle as the head turns that way; one thin arrow
/// shows the way. No direction is written: a screen reader says it.
class IdentityRing extends StatefulWidget {
  const IdentityRing({
    super.key,
    required this.done,
    required this.asked,
    required this.part,
    this.camera,
  });

  /// The turns already made.
  final Set<String> done;

  /// The turn asked for now; null before the first and after the last.
  final String? asked;

  /// How much of [asked] is made, 0 to 1.
  final double part;
  final Widget? camera;

  static const size = 310.0;

  @override
  State<IdentityRing> createState() => _IdentityRingState();
}

class _IdentityRingState extends State<IdentityRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _beat.value = 0;
    } else {
      _beat.repeat();
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The arrow reaches 25 px outside the ring: small phones scale it all.
    final scale = math.min(1.0, MediaQuery.sizeOf(context).width / 372);
    final asked = widget.asked;
    return Semantics(
      liveRegion: true,
      label: asked == null ? null : it(asked),
      child: SizedBox.square(
        dimension: IdentityRing.size * scale,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: ClipOval(
                child: Container(
                  width: 252 * scale,
                  height: 252 * scale,
                  color: AccountStyle.field,
                  child: widget.camera,
                ),
              ),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RingPainter(
                    done: widget.done,
                    asked: asked,
                    part: widget.part,
                    beat: _beat,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.done,
    required this.asked,
    required this.part,
    required this.beat,
  }) : super(repaint: beat);

  final Set<String> done;
  final String? asked;
  final double part;
  final Animation<double> beat;

  static const _lines = 96;

  /// Where each turn sits on the ring, in quarter turns from the top.
  static const _centres = {'up': 0.0, 'right': 1.0, 'down': 2.0, 'left': 3.0};

  static double _away(double at, double centre) {
    final away = (at - centre).abs();
    return math.min(away, 4 - away);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / IdentityRing.size);
    final now = _centres[asked];
    for (var i = 0; i < _lines; i++) {
      final at = i / _lines * 4;
      final green =
          _centres.entries.any(
            (e) => done.contains(e.key) && _away(at, e.value) <= 0.501,
          ) ||
          (now != null && part > 0 && _away(at, now) <= part * 0.5 + 0.001);
      final strong = now != null && _away(at, now) <= 0.501;
      final angle = at * math.pi / 2;
      final way = Offset(math.sin(angle), -math.cos(angle));
      canvas.drawLine(
        way * 136,
        way * (green ? 151 : (strong ? 148 : 146)),
        Paint()
          ..color = green
              ? AccountStyle.green
              : strong
              ? AccountStyle.ink
              : const Color(0xFFBFC7C3)
          ..strokeWidth = green ? 2 : (strong ? 1.8 : 1.4)
          ..strokeCap = StrokeCap.round,
      );
    }
    if (now == null) return;
    canvas
      ..rotate(now * math.pi / 2)
      ..translate(0, -3 * math.sin(beat.value * 2 * math.pi))
      ..drawPath(
        Path()
          ..moveTo(0, -159)
          ..lineTo(0, -179)
          ..moveTo(-7, -172)
          ..lineTo(0, -179)
          ..lineTo(7, -172),
        Paint()
          ..color = AccountStyle.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.asked != asked || old.part != part || old.done.length != done.length;
}
