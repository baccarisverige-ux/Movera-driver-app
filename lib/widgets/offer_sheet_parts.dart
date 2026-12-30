import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/offer_badges.dart';

/// Colours of the offer sheets, as in the approved pictures (24 Dec).
abstract final class OfferLook {
  // Dark mode G2: the offer sheets draw ink, text, quiet, pale, gone,
  // goneText and ringTrack from MoveraTokens (text, offerText, offerQuiet,
  // offerPale, offerGone, offerQuiet, offerRingTrack); these consts are
  // their light values, for pages not yet on the tokens. The answer bar's
  // blues and green, the ring and the dark tag are the same in both modes.
  static const ink = Color(0xFF1B1C20);
  static const text = Color(0xFF55585F);

  /// A touch darker than drawn (#73777F reads 4.4:1 on white, under 4.5).
  static const quiet = Color(0xFF6F737B);
  static const pale = Color(0xFFF6F7FA);
  static const gone = Color(0xFFF2F3F8);
  static const goneText = Color(0xFF6F737B);
  static const ringTrack = Color(0xFFD9DEE7);

  /// The dark tag's ground (white words on it, both modes); quiet words
  /// are MoveraTokens.offerDark.
  static const dark = Color(0xFF54575D);
  static const accept = Color(0xFF0099FF);
  static const acceptLight = Color(0xFF55BCFF);

  /// [accept] at 45 % over white.
  static const waits = Color(0xFF8CD1FF);
  static const won = Color(0xFF2FAF5C);
  static const ring = Color(0xFF058CFF);

  /// Measures only; [labelOf] draws it in the mode's colour.
  static const label = TextStyle(
    color: dark,
    fontSize: 43 / 3,
    height: 1.24,
    fontWeight: FontWeight.w700,
    letterSpacing: -.2,
  );

  /// [label] in the mode's quiet tag colour.
  static TextStyle labelOf(BuildContext context) =>
      label.copyWith(color: MoveraTokens.of(context).offerDark);
}

/// The time an Exclusive offer has left: [share] 1 → 0 and the seconds,
/// read again each time [ticks] moves.
@immutable
class OfferClock {
  const OfferClock(Animation<double> this.ticks, {required this.seconds})
    : _share = 1;

  /// A clock that stands still.
  OfferClock.still(int seconds, {double share = 1})
    : ticks = null,
      seconds = (() => seconds),
      _share = share;

  final Animation<double>? ticks;
  final int Function() seconds;
  final double _share;

  double get share => ticks?.value ?? _share;

  /// "12 s", never below 0.
  String get label => '${math.max(0, seconds())} s';
}

class OfferHandle extends StatelessWidget {
  const OfferHandle({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).offerHandle,
      borderRadius: BorderRadius.all(Radius.circular(3)),
    ),
    child: SizedBox(width: 30, height: 13 / 3),
  );
}

/// The small × at the top right: skips the offer. Drawn 21 pt across, its
/// touch area is 48 pt.
class OfferCloseButton extends StatelessWidget {
  const OfferCloseButton({
    super.key,
    required this.onTap,
    required this.label,
    required this.touchKey,
    this.down = 24,
  });

  final VoidCallback? onTap;

  /// How far from the top of its touch area the × is drawn.
  final double down;

  /// Its spoken name.
  final String label;
  final Key touchKey;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      key: touchKey,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: Align(
          alignment: Alignment.topCenter,
          child: Container(
            margin: EdgeInsets.only(top: down - 32 / 3),
            width: 64 / 3,
            height: 64 / 3,
            decoration: BoxDecoration(
              color: MoveraTokens.of(context).offerClose,
              shape: BoxShape.circle,
            ),
            child: CustomPaint(
              painter: _CrossPainter(
                onTap == null
                    ? MoveraTokens.of(context).offerCloseOff
                    : MoveraTokens.of(context).offerQuiet,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CrossPainter extends CustomPainter {
  const _CrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on 24 in an icon 34 px of 3 px a point.
    const unit = 34 / 3 / 24;
    final arm = 7 * unit;
    final c = size.center(Offset.zero);
    final line = Paint()
      ..color = color
      ..strokeWidth = 2.1 * unit
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(c + Offset(-arm, -arm), c + Offset(arm, arm), line)
      ..drawLine(c + Offset(arm, -arm), c + Offset(-arm, arm), line);
  }

  @override
  bool shouldRepaint(_CrossPainter oldDelegate) => oldDelegate.color != color;
}

/// A small tag beside the price: the category in white on dark grey, every
/// other badge quiet on pale grey.
class OfferTag extends StatelessWidget {
  const OfferTag.dark(this.label, {super.key, this.textKey})
    : icon = null,
      _dark = true;

  /// [badge]'s words and icon in the quiet style.
  OfferTag.of(OfferBadge badge, {super.key})
    : label = badge.label,
      icon = badge.icon,
      textKey = null,
      _dark = false;

  /// Any other quiet note.
  const OfferTag.quiet(this.label, {super.key, this.icon})
    : textKey = null,
      _dark = false;

  final String label;
  final String? icon;
  final Key? textKey;
  final bool _dark;

  @override
  Widget build(BuildContext context) {
    final color = _dark ? Colors.white : MoveraTokens.of(context).offerDark;
    return Container(
      constraints: const BoxConstraints(minHeight: 64 / 3),
      padding: const EdgeInsets.symmetric(horizontal: 16 / 3, vertical: 1.5),
      decoration: BoxDecoration(
        color: _dark ? OfferLook.dark : MoveraTokens.of(context).offerPale,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            SvgPicture.asset(
              icon,
              width: 13,
              height: 13,
              excludeFromSemantics: true,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              key: textKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OfferLook.label.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon and a few quiet words: the rating, "Cash".
class OfferFact extends StatelessWidget {
  const OfferFact({
    super.key,
    required this.icon,
    required this.text,
    this.textKey,
  });

  final String? icon;
  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (icon case final icon?) ...[
        SvgPicture.asset(
          icon,
          width: 20,
          height: 20,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 4),
      ],
      Flexible(
        child: Text(
          text,
          key: textKey,
          style: TextStyle(
            color: MoveraTokens.of(context).offerQuiet,
            fontSize: 43 / 3,
            height: 1.24,
            letterSpacing: -.2,
          ),
        ),
      ),
    ],
  );
}

/// A pale label: an icon and bold words.
class OfferLabel extends StatelessWidget {
  const OfferLabel({super.key, required this.icon, required this.child});

  final Widget icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 24),
    padding: const EdgeInsets.fromLTRB(5, 2, 7, 2),
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).offerPale,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 16 / 3),
        Flexible(child: child),
      ],
    ),
  );
}

/// The ring that empties, and the seconds left.
class OfferTimer extends StatelessWidget {
  const OfferTimer({super.key, required this.clock});

  final OfferClock clock;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock.ticks ?? kAlwaysDismissedAnimation,
    builder: (context, _) => OfferLabel(
      key: const ValueKey<String>('exclusive-timer'),
      icon: CustomPaint(
        key: const ValueKey<String>('exclusive-timer-ring'),
        size: const Size.square(44 / 3),
        painter: OfferRingPainter(
          clock.share,
          track: MoveraTokens.of(context).offerRingTrack,
        ),
      ),
      child: Text(
        clock.label,
        key: const ValueKey<String>('exclusive-timer-text'),
        maxLines: 1,
        style: OfferLook.labelOf(context).copyWith(
          // The label keeps its width while it counts.
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

class OfferRingPainter extends CustomPainter {
  const OfferRingPainter(this.timeLeft, {required this.track});

  /// 1 full, 0 empty.
  final double timeLeft;

  /// The empty ring (the mode's MoveraTokens.offerRingTrack).
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: 17 / 3,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(box, 0, 2 * math.pi, false, line..color = track);
    final left = timeLeft.clamp(0.0, 1.0);
    if (left <= 0) return;
    canvas.drawArc(
      box,
      -math.pi / 2,
      2 * math.pi * left,
      false,
      line..color = OfferLook.ring,
    );
  }

  @override
  bool shouldRepaint(OfferRingPainter oldDelegate) =>
      oldDelegate.timeLeft != timeLeft || oldDelegate.track != track;
}

/// Where the driver's answer stands, on the bar.
enum OfferAnswer {
  /// The word on blue.
  ready,

  /// Asked: dispatch decides.
  asking,

  /// Won: green with a check.
  won,

  /// The server said the offer is gone: grey.
  gone,
}

/// The whole blue bar is the answer (Accept or Match), down through the
/// phone's bottom edge. It only shows; the claim and its lock are the
/// caller's.
class OfferActionBar extends StatefulWidget {
  const OfferActionBar({
    super.key,
    required this.word,
    required this.askingWord,
    required this.onTap,
    required this.touchKey,
    this.answer = OfferAnswer.ready,
    this.breathes = false,
    this.waits = false,
    this.turns = false,
    this.listed = false,
  });

  /// "Accept" or "Match".
  final String word;

  /// "Accepting…" or "Matching…".
  final String askingWord;
  final VoidCallback? onTap;
  final Key touchKey;
  final OfferAnswer answer;

  /// Softly to the light blue and back while it can be tapped; still with
  /// reduced motion.
  final bool breathes;

  /// Another offer is being asked, or its time is over: pale blue.
  final bool waits;

  /// Asked, the word shrinks into a turning circle; without it (and with
  /// reduced motion) the bar says [askingWord].
  final bool turns;

  /// A row of the Radar list: a lower bar, no phone edge under it.
  final bool listed;

  /// The word stands in the middle of this much.
  static const double wordHeight = 72;
  static const double listedHeight = 169 / 3;

  /// 88 with the iPhone's 34 pt bottom edge.
  static double heightOf(BuildContext context) =>
      wordHeight + math.max(0, MediaQuery.paddingOf(context).bottom - 18);

  @override
  State<OfferActionBar> createState() => _OfferActionBarState();
}

class _OfferActionBarState extends State<OfferActionBar>
    with TickerProviderStateMixin {
  /// To the light blue and back in 1.2 s.
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  /// The circle's turn.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 860),
  );

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(OfferActionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    void run(AnimationController of, bool on, {required bool reverse}) {
      if (on == of.isAnimating) return;
      if (on) {
        of.repeat(reverse: reverse);
      } else {
        of
          ..stop()
          ..value = 0;
      }
    }

    run(
      _breath,
      widget.breathes &&
          widget.onTap != null &&
          widget.answer == OfferAnswer.ready &&
          !_still,
      reverse: true,
    );
    run(
      _turn,
      widget.turns && widget.answer == OfferAnswer.asking && !_still,
      reverse: false,
    );
  }

  @override
  void dispose() {
    _breath.dispose();
    _turn.dispose();
    super.dispose();
  }

  String get _says => switch (widget.answer) {
    OfferAnswer.ready => widget.word,
    OfferAnswer.asking => widget.askingWord,
    OfferAnswer.won => tr.offerMatched,
    OfferAnswer.gone => tr.offerNotAvailable,
  };

  Color get _colour => switch (widget.answer) {
    OfferAnswer.won => OfferLook.won,
    OfferAnswer.gone => MoveraTokens.of(context).offerGone,
    OfferAnswer.ready when widget.waits => OfferLook.waits,
    _ => OfferLook.accept,
  };

  Widget _word(String text, {Color color = Colors.white}) => Text(
    text,
    maxLines: 1,
    style: TextStyle(
      color: color,
      fontSize: 64 / 3,
      height: 1.24,
      fontWeight: FontWeight.w700,
      letterSpacing: -.3,
    ),
  );

  Widget _face() => switch (widget.answer) {
    OfferAnswer.asking when widget.turns && !_still => RotationTransition(
      turns: _turn,
      child: const CustomPaint(
        key: ValueKey<String>('offer-bar-turning'),
        size: Size.square(104 / 3),
        painter: _TurningPainter(),
      ),
    ),
    OfferAnswer.won => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CustomPaint(size: Size.square(22), painter: _CheckPainter()),
        const SizedBox(width: 22 / 3),
        _word(_says),
      ],
    ),
    OfferAnswer.gone => _word(
      _says,
      color: MoveraTokens.of(context).offerQuiet,
    ),
    _ => _word(_says),
  };

  @override
  Widget build(BuildContext context) {
    final edge = widget.listed
        ? 0.0
        : OfferActionBar.heightOf(context) - OfferActionBar.wordHeight;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      liveRegion: widget.answer != OfferAnswer.ready,
      label: _says,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        key: widget.touchKey,
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: _colour),
          duration: _still ? Duration.zero : const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          builder: (context, colour, child) => AnimatedBuilder(
            animation: _breath,
            builder: (context, child) => ColoredBox(
              key: const ValueKey<String>('offer-action-bar'),
              color: Color.lerp(
                colour,
                OfferLook.acceptLight,
                Curves.easeInOut.transform(_breath.value),
              )!,
              child: child,
            ),
            child: child,
          ),
          child: Padding(
            padding: EdgeInsets.only(left: 16, right: 16, bottom: edge),
            child: SizedBox(
              height: widget.listed
                  ? OfferActionBar.listedHeight
                  : OfferActionBar.wordHeight,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedSwitcher(
                    duration: _still
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: .4,
                          end: 1,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey<OfferAnswer>(widget.answer),
                      child: _face(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white circle that turns while dispatch decides.
class _TurningPainter extends CustomPainter {
  const _TurningPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: 40 / 3,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11 / 3
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(
        box,
        0,
        2 * math.pi,
        false,
        line..color = const Color(0x52FFFFFF),
      )
      ..drawArc(box, 0, 100 / 40, false, line..color = Colors.white);
  }

  @override
  bool shouldRepaint(_TurningPainter oldDelegate) => false;
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(4.5 * unit, 12.5 * unit)
        ..lineTo(9.5 * unit, 17.5 * unit)
        ..lineTo(19.5 * unit, 6.5 * unit),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * unit
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) => false;
}
