import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/offer_badges.dart';

/// Colours of the Exclusive sheet, as in the approved picture (24 Dec).
abstract final class ExclusiveLook {
  static const ink = Color(0xFF1B1C20);
  static const text = Color(0xFF55585F);

  /// A touch darker than drawn (#73777F reads 4.4:1 on white, under 4.5).
  static const quiet = Color(0xFF6F737B);
  static const dark = Color(0xFF54575D);
  static const pale = Color(0xFFF6F7FA);
  static const accept = Color(0xFF0099FF);
  static const acceptLight = Color(0xFF55BCFF);
  static const ring = Color(0xFF058CFF);
  static const ringTrack = Color(0xFFD9DEE7);

  static const label = TextStyle(
    color: dark,
    fontSize: 43 / 3,
    height: 1.24,
    fontWeight: FontWeight.w700,
    letterSpacing: -.2,
  );
}

/// The time an Exclusive offer has left: [share] 1 → 0 and the seconds,
/// read again each time [ticks] moves.
@immutable
class ExclusiveClock {
  const ExclusiveClock(Animation<double> this.ticks, {required this.seconds})
    : _share = 1;

  /// A clock that stands still.
  ExclusiveClock.still(int seconds, {double share = 1})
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

class ExclusiveHandle extends StatelessWidget {
  const ExclusiveHandle({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Color(0xFFCBCDD3),
      borderRadius: BorderRadius.all(Radius.circular(3)),
    ),
    child: SizedBox(width: 30, height: 13 / 3),
  );
}

/// The small × at the top right: skips the offer. Drawn 21 pt across, its
/// touch area is 48 pt.
class ExclusiveSkipButton extends StatelessWidget {
  const ExclusiveSkipButton({super.key, required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: tr.skipExclusiveOffer,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      key: const ValueKey<String>('direct-offer-dismiss'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: 64 / 3,
            height: 64 / 3,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F2F7),
              shape: BoxShape.circle,
            ),
            child: CustomPaint(
              painter: _CrossPainter(
                onTap == null ? const Color(0xFFB4B8BF) : ExclusiveLook.quiet,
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
class ExclusiveTag extends StatelessWidget {
  const ExclusiveTag.dark(this.label, {super.key, this.textKey})
    : icon = null,
      _dark = true;

  /// [badge]'s words and icon in the quiet style.
  ExclusiveTag.of(OfferBadge badge, {super.key})
    : label = badge.label,
      icon = badge.icon,
      textKey = null,
      _dark = false;

  final String label;
  final String? icon;
  final Key? textKey;
  final bool _dark;

  @override
  Widget build(BuildContext context) {
    final color = _dark ? Colors.white : ExclusiveLook.dark;
    return Container(
      constraints: const BoxConstraints(minHeight: 64 / 3),
      padding: const EdgeInsets.symmetric(horizontal: 16 / 3, vertical: 1.5),
      decoration: BoxDecoration(
        color: _dark ? ExclusiveLook.dark : ExclusiveLook.pale,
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
              style: ExclusiveLook.label.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon and a few quiet words: the rating, "Cash".
class ExclusiveFact extends StatelessWidget {
  const ExclusiveFact({super.key, required this.icon, required this.text});

  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SvgPicture.asset(icon, width: 20, height: 20, excludeFromSemantics: true),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: ExclusiveLook.quiet,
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
class ExclusiveLabel extends StatelessWidget {
  const ExclusiveLabel({super.key, required this.icon, required this.child});

  final Widget icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 24),
    padding: const EdgeInsets.fromLTRB(5, 2, 7, 2),
    decoration: BoxDecoration(
      color: ExclusiveLook.pale,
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
class ExclusiveTimer extends StatelessWidget {
  const ExclusiveTimer({super.key, required this.clock});

  final ExclusiveClock clock;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock.ticks ?? kAlwaysDismissedAnimation,
    builder: (context, _) => ExclusiveLabel(
      key: const ValueKey<String>('exclusive-timer'),
      icon: CustomPaint(
        key: const ValueKey<String>('exclusive-timer-ring'),
        size: const Size.square(44 / 3),
        painter: ExclusiveRingPainter(clock.share),
      ),
      child: Text(
        clock.label,
        key: const ValueKey<String>('exclusive-timer-text'),
        maxLines: 1,
        style: ExclusiveLook.label.copyWith(
          // The label keeps its width while it counts.
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

class ExclusiveRingPainter extends CustomPainter {
  const ExclusiveRingPainter(this.timeLeft);

  /// 1 full, 0 empty.
  final double timeLeft;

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
    canvas.drawArc(
      box,
      0,
      2 * math.pi,
      false,
      line..color = ExclusiveLook.ringTrack,
    );
    final left = timeLeft.clamp(0.0, 1.0);
    if (left <= 0) return;
    canvas.drawArc(
      box,
      -math.pi / 2,
      2 * math.pi * left,
      false,
      line..color = ExclusiveLook.ring,
    );
  }

  @override
  bool shouldRepaint(ExclusiveRingPainter oldDelegate) =>
      oldDelegate.timeLeft != timeLeft;
}

/// The whole blue bar is Accept, down through the phone's bottom edge. It
/// breathes softly while it can be tapped; still with reduced motion.
class ExclusiveAcceptBar extends StatefulWidget {
  const ExclusiveAcceptBar({
    super.key,
    required this.claiming,
    required this.onTap,
  });

  final bool claiming;
  final VoidCallback? onTap;

  /// The word stands in the middle of this much, at normal text size.
  static const double wordHeight = 72;

  /// 88 with the iPhone's 34 pt bottom edge.
  static double heightOf(BuildContext context) =>
      wordHeight + math.max(0, MediaQuery.paddingOf(context).bottom - 18);

  @override
  State<ExclusiveAcceptBar> createState() => _ExclusiveAcceptBarState();
}

class _ExclusiveAcceptBarState extends State<ExclusiveAcceptBar>
    with SingleTickerProviderStateMixin {
  /// To the light blue and back in 1.2 s.
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ExclusiveAcceptBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final breathe =
        widget.onTap != null && !MediaQuery.disableAnimationsOf(context);
    if (breathe == _breath.isAnimating) return;
    if (breathe) {
      _breath.repeat(reverse: true);
    } else {
      _breath
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.claiming
        ? tr.offerAccepting
        : driverText(DriverTexts.offerAccept);
    return KeyedSubtree(
      key: const ValueKey<String>('home-radar-exclusive'),
      child: Semantics(
        button: true,
        enabled: widget.onTap != null,
        liveRegion: widget.claiming,
        label: title,
        excludeSemantics: true,
        onTap: widget.onTap,
        child: GestureDetector(
          key: const ValueKey<String>('exclusive-radar-touch-target'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: _breath,
            builder: (context, child) => ColoredBox(
              key: const ValueKey<String>('exclusive-accept-bar'),
              color: Color.lerp(
                ExclusiveLook.accept,
                ExclusiveLook.acceptLight,
                Curves.easeInOut.transform(_breath.value),
              )!,
              child: child,
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                bottom:
                    ExclusiveAcceptBar.heightOf(context) -
                    ExclusiveAcceptBar.wordHeight,
              ),
              child: SizedBox(
                height: ExclusiveAcceptBar.wordHeight,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 64 / 3,
                        height: 1.24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.3,
                      ),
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
