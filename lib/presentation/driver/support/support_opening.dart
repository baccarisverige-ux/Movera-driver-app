import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';

/// How a conversation with support begins (owner 2026-12-25, the approved
/// film driver-support-3.mp4; the rider app has the same). Its times are the
/// film's, in seconds.

/// A clock that counts seconds from 0 to [end]. It keeps its pace when the
/// phone asks for less motion: the order stays, only the movement goes.
AnimationController supportClock(TickerProvider vsync, double end) =>
    AnimationController(
      vsync: vsync,
      upperBound: end,
      duration: Duration(milliseconds: (end * 1000).round()),
      animationBehavior: AnimationBehavior.preserve,
    );

double _part(double x) => x.clamp(0.0, 1.0);

/// Fast first, then slow.
double supportEase(double x) => 1 - math.pow(1 - _part(x), 3).toDouble();

/// Slow, fast, slow.
double supportGlide(double x) {
  final p = _part(x);
  return p * p * (3 - 2 * p);
}

/// A little too far, then back.
double supportSpring(double x) {
  final left = _part(x) - 1;
  return 1 + 2.2 * left * left * left + 1.2 * left * left;
}

/// Comes up at [at]. Without a [clock] it is simply there.
class SupportPop extends StatelessWidget {
  const SupportPop({
    super.key,
    required this.clock,
    required this.at,
    required this.child,
    this.length = .45,
    this.origin = Alignment.topLeft,
    this.scales = true,
  });

  final Animation<double>? clock;
  final double at;
  final double length;
  final Alignment origin;
  final bool scales;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final time = clock;
    if (time == null) return child;
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: time,
      child: child,
      builder: (context, child) {
        final x = (time.value - at) / length;
        return IgnorePointer(
          ignoring: x <= 0,
          child: Opacity(
            opacity: still ? (x > 0 ? 1 : 0) : _part(x * 2.5),
            child: Transform.translate(
              offset: Offset(0, still ? 0 : (1 - supportEase(x)) * 11),
              child: Transform.scale(
                scale: still || !scales ? 1 : .88 + .12 * supportSpring(x),
                alignment: origin,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Movera's side: three dots for a moment ([dotsAt] to [bubbleAt]), then the
/// bubble. The place is taken from the start, so nothing moves when it comes.
class SupportMoveraRow extends StatelessWidget {
  const SupportMoveraRow({
    super.key,
    required this.text,
    this.time,
    this.clock,
    this.dotsAt,
    this.bubbleAt = 0,
  });

  final String text;
  final String? time;

  /// Null: everything is there.
  final Animation<double>? clock;
  final double? dotsAt;
  final double bubbleAt;

  @override
  Widget build(BuildContext context) {
    final clock = this.clock;
    final from = dotsAt;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SupportPop(
          clock: clock,
          at: bubbleAt,
          child: Semantics(
            container: true,
            liveRegion: clock != null,
            child: SupportBubble(text: text, mine: false, time: time),
          ),
        ),
        if (clock != null && from != null)
          AnimatedBuilder(
            animation: clock,
            builder: (context, _) =>
                clock.value < from || clock.value >= bubbleAt + .12
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 11.3),
                    child: SupportDots(clock: clock, end: bubbleAt),
                  ),
          ),
      ],
    );
  }
}

/// What comes under it pushes the page up gently, not at once; with less
/// motion at once.
class SupportGrows extends StatelessWidget {
  const SupportGrows({super.key, required this.child, this.clock});

  final Widget child;

  /// Also what is there from the start comes up, on this clock.
  final Animation<double>? clock;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final grows = AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: child,
    );
    final clock = this.clock;
    if (clock == null) return grows;
    return AnimatedBuilder(
      animation: clock,
      child: grows,
      builder: (context, child) => Align(
        alignment: Alignment.topCenter,
        heightFactor: supportEase(clock.value / .4),
        child: child,
      ),
    );
  }
}

/// Three dots: Movera writes. They fade at [end].
class SupportDots extends StatelessWidget {
  const SupportDots({
    super.key,
    required this.clock,
    this.end = double.infinity,
  });

  final Animation<double> clock;
  final double end;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: clock,
        builder: (context, _) => Opacity(
          opacity: still ? 1 : 1 - _part((clock.value - end) / .12),
          child: Container(
            key: const ValueKey('support-typing'),
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 15.3),
            decoration: BoxDecoration(
              color: SupportColours.of(context).bubble,
              borderRadius: SupportBubble.corners(mine: false),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 5.3),
                  _dot(context, still ? 0 : math.max(0, _wave(i))),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _wave(int i) => math.sin(clock.value * 7 - i * .8);

  Widget _dot(BuildContext context, double up) => Transform.translate(
    offset: Offset(0, -3 * up),
    child: Opacity(
      opacity: .5 + .5 * up,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: SupportColours.of(context).typingDot,
          shape: BoxShape.circle,
        ),
        child: const SizedBox.square(dimension: 7.3),
      ),
    ),
  );
}

/// What stands above the messages of a conversation that began on another
/// page: the page goes on, and nothing the driver saw goes away. The server
/// does not have it, so a chat opened later is without it.
class SupportOpening {
  const SupportOpening({required this.top, required this.day});

  /// In place of the conversation's own card.
  final Widget top;

  /// The day over it.
  final DateTime day;
}

/// The conversation takes the place of the page it began on without a
/// movement; back from it moves as every page.
class SupportGoesOnRoute<T> extends MaterialPageRoute<T> {
  SupportGoesOnRoute({required super.builder});

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => super.transitionDuration;
}
