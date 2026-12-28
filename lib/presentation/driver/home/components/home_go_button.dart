import 'dart:math' as math;

import 'package:flutter/material.dart';

/// T18 (owner approved 27 Dec, APPROVED-driver-home.png): Home's radar is a
/// blue round button half over the flat white bar. Offline it says "Go";
/// online "ON" with a slow soft light turning around its edge; online with
/// the sheet up "OFF" and a small white stop hand. Sizes are the approved
/// picture's px / 3.069.
abstract final class HomeGoLook {
  static const Color blue = Color(0xFF3573D5);

  /// The thin inner ring (approved picture: #DEE2E8).
  static const Color ring = Color(0xFFDEE2E8);

  static const double size = 76.9;
  static const double ringSize = 59.3;
  static const double ringStroke = 0.7;

  /// The button's middle is this far under the bar's top edge.
  static const double belowBarTop = 14;

  /// One turn of the light around the edge.
  static const Duration turn = Duration(milliseconds: 3600);

  /// The thin ring fills once in this time, then stays full until online
  /// (driver-on-off-soft.mp4). Going offline it empties back in the same
  /// time.
  static const Duration charge = Duration(milliseconds: 1600);
}

/// What the button shows.
sealed class HomeGoFace {
  const HomeGoFace();
}

/// One big word ("Go").
final class HomeGoWord extends HomeGoFace {
  const HomeGoWord(this.word);
  final String word;
}

/// One small, letter-spaced word ("ON", or a short status word).
final class HomeGoStatus extends HomeGoFace {
  const HomeGoStatus(this.word, {this.hand = false});
  final String word;

  /// The small white stop hand under the word ("OFF", sheet up).
  final bool hand;
}

/// Going online (owner approved, driver-on-off-soft.mp4): the face is
/// blank and a thin, clean white ring fills clockwise around it like
/// charging, while today's go-online call runs. No glow, no flash.
final class HomeGoCharge extends HomeGoFace {
  const HomeGoCharge();
}

class HomeGoButton extends StatefulWidget {
  const HomeGoButton({
    super.key,
    required this.face,
    required this.light,
    this.online,
    this.semanticsLabel,
  });

  final HomeGoFace face;

  /// The soft light turning around the edge (online).
  final bool light;

  /// The driver's own online state, when it differs from [light] (Home
  /// covered by another screen pauses the light, he stays online). Only a
  /// real going offline empties the ring. Null: the same as [light].
  final bool? online;

  bool get _online => online ?? light;
  final String? semanticsLabel;

  @override
  State<HomeGoButton> createState() => _HomeGoButtonState();
}

class _HomeGoButtonState extends State<HomeGoButton>
    with TickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: HomeGoLook.turn,
  );

  /// Going online: the thin ring, 0 empty to 1 full.
  late final AnimationController _charge = AnimationController(
    vsync: this,
    duration: HomeGoLook.charge,
  )..addStatusListener(_settled);

  /// Going offline: the thin ring empties back, 1 full to 0.
  late final AnimationController _empty = AnimationController(
    vsync: this,
    duration: HomeGoLook.charge,
  )..addStatusListener(_settled);

  /// No motion asked for, or Home is covered by another screen (its
  /// tickers are off): the ring is not played, the end shows at once.
  bool get _still =>
      MediaQuery.disableAnimationsOf(context) ||
      !TickerMode.valuesOf(context).enabled;

  /// The ring fills: going online, or online already while it ends its
  /// one turn (then "ON" and the light).
  bool get _filling => widget.face is HomeGoCharge || _charge.isAnimating;

  bool get _emptying => _empty.isAnimating;

  void _settled(AnimationStatus status) {
    if (!mounted || status.isAnimating) return;
    setState(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void initState() {
    super.initState();
    if (widget.face is HomeGoCharge) _charge.forward(from: 0);
  }

  @override
  void didUpdateWidget(HomeGoButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final was = oldWidget.face is HomeGoCharge;
    final now = widget.face is HomeGoCharge;
    if (!was && now) {
      _empty.value = 0;
      if (_still) {
        _charge.value = 1;
      } else {
        _charge.forward(from: 0);
      }
    } else if (was && !now && !widget.light) {
      // It failed or he stopped: "Go" at once, today's message tells why.
      _charge.value = 0;
    }
    // Back to the light (Home seen again): no ring left over.
    if (widget.light) _empty.value = 0;
    // Online, the ring ends its turn first, then "ON" (see _filling).
    if (oldWidget._online && !widget._online && !now) {
      // Offline (OFF, sheet up): the light stops, the ring empties back,
      // then "Go".
      _charge.value = 0;
      if (_still) {
        _empty.value = 0;
      } else {
        _empty.reverse(from: 1);
      }
    }
    _sync();
  }

  void _sync() {
    final move = widget.light && !_filling && !_emptying && !_still;
    if (move && !_turn.isAnimating) {
      _turn.repeat();
    } else if (!move && _turn.isAnimating) {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _charge.dispose();
    _empty.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_charge, _empty]),
      builder: (context, _) => _button(context),
    );
  }

  Widget _button(BuildContext context) {
    final filling = _filling;
    final emptying = !filling && _emptying;
    final face = filling || emptying ? const HomeGoCharge() : widget.face;
    final inside = switch (face) {
      HomeGoWord(:final word) => Text(
        word,
        key: const ValueKey<String>('home-go-word'),
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 25,
          fontWeight: FontWeight.w500,
          height: 1,
          letterSpacing: -0.3,
        ),
      ),
      HomeGoStatus(:final word, :final hand) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            word,
            key: const ValueKey<String>('home-go-status'),
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              height: 1,
              letterSpacing: 1.4,
            ),
          ),
          if (hand) ...[
            const SizedBox(height: 3),
            const Icon(
              Icons.back_hand,
              key: ValueKey<String>('home-go-hand'),
              color: Colors.white,
              size: 11,
            ),
          ],
        ],
      ),
      HomeGoCharge() => const SizedBox.shrink(
        key: ValueKey<String>('home-go-blank'),
      ),
    };
    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      excludeSemantics: widget.semanticsLabel != null,
      child: SizedBox.square(
        key: const ValueKey<String>('home-go-button'),
        dimension: HomeGoLook.size,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            DecoratedBox(
              key: const ValueKey<String>('home-go-blue'),
              decoration: const BoxDecoration(
                color: HomeGoLook.blue,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x38142033),
                    offset: Offset(0, 5),
                    blurRadius: 13,
                  ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
            const IgnorePointer(
              child: SizedBox.square(
                dimension: HomeGoLook.ringSize,
                child: DecoratedBox(
                  key: ValueKey<String>('home-go-ring'),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.fromBorderSide(
                      BorderSide(
                        color: HomeGoLook.ring,
                        width: HomeGoLook.ringStroke,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (filling)
              IgnorePointer(
                child: CustomPaint(
                  key: const ValueKey<String>('home-go-charge'),
                  size: const Size.square(HomeGoLook.size),
                  painter: HomeGoChargePainter(
                    filled: _still ? 1 : _charge.value,
                  ),
                ),
              ),
            if (emptying)
              IgnorePointer(
                child: CustomPaint(
                  key: const ValueKey<String>('home-go-empty'),
                  size: const Size.square(HomeGoLook.size),
                  painter: HomeGoChargePainter(filled: _empty.value),
                ),
              ),
            if (widget.light && !filling)
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _turn,
                  builder: (context, _) => CustomPaint(
                    key: const ValueKey<String>('home-go-light'),
                    size: const Size.square(HomeGoLook.size),
                    painter: HomeGoLightPainter(turn: _turn.value),
                  ),
                ),
              ),
            inside,
          ],
        ),
      ),
    );
  }
}

/// The light around the edge: a thin soft arc that fades behind its lead,
/// today's radar sweep made lighter.
class HomeGoLightPainter extends CustomPainter {
  const HomeGoLightPainter({required this.turn});

  /// The lead, as a fraction of a turn from twelve o'clock.
  final double turn;

  static const double tail = math.pi * 0.55;
  static const double stroke = 3.2;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // Just outside the blue edge, as on the approved picture.
    final radius = size.shortestSide / 2 + stroke / 2 - 0.4;
    final lead = -math.pi / 2 + (turn % 1) * 2 * math.pi;
    final rect = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(lead - tail);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2)
      ..shader = SweepGradient(
        endAngle: tail,
        colors: [
          const Color(0xFF8DB2F2).withValues(alpha: 0),
          const Color(0xFF8DB2F2).withValues(alpha: 0.85),
        ],
      ).createShader(rect);
    canvas.drawArc(rect, 0, tail, false, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(HomeGoLightPainter old) => old.turn != turn;
}

/// The charge: a thin, clean, soft white line between the inner ring and
/// the edge, filled clockwise from twelve o'clock (no glow).
class HomeGoChargePainter extends CustomPainter {
  const HomeGoChargePainter({required this.filled});

  /// 0 empty, 1 full.
  final double filled;

  static const double stroke = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    final f = filled.clamp(0.0, 1.0);
    if (f <= 0) return;
    final center = size.center(Offset.zero);
    final radius = (HomeGoLook.ringSize / 2 + size.shortestSide / 2) / 2 + .3;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      f * 2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .82),
    );
  }

  @override
  bool shouldRepaint(HomeGoChargePainter old) => old.filled != filled;
}
