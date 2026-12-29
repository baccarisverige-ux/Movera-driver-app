import 'package:movera/constants/appassets.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/core/history/today_earnings.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/widgets/movera_radar_orb.dart';

/// Black glass shell of the Home island, drawn like a small live screen:
/// faint scan lines, a glass highlight on top and a slow light sweep.
class DigitalIslandShell extends StatefulWidget {
  const DigitalIslandShell({
    super.key,
    required this.width,
    required this.height,
    required this.child,
    this.duration = const Duration(milliseconds: 620),
    this.curve = Curves.easeOutBack,
    this.calm = false,
    this.offers = false,
  });

  /// Only the width ever changes; the height stays the same.
  final double width;
  final double height;
  final Widget child;

  /// How the width eases to a new size.
  final Duration duration;
  final Curve curve;

  /// No light sweep, e.g. while the driver is on the road.
  final bool calm;

  /// Radar offers are up on Home: a green ring, the radar's green.
  final bool offers;

  /// The offers ring is 2 px and its glow blurs 14 px on screen (the
  /// island is drawn at 80 %).
  static const double offersRingWidth = 2 / 0.8;
  static const double offersGlowBlur = 14 / 0.8;

  static const Color screen = Color(0xFF060708);

  /// Fine white contour around the whole island. Home and the trip draw
  /// the island at 80 %, so this is 0.5 px on screen.
  static const double contourWidth = 0.5 / 0.8;

  /// Text on the screen glows a little, like lit pixels.
  static const List<Shadow> glow = [
    Shadow(color: Color(0x59FFFFFF), blurRadius: 8),
  ];

  @override
  State<DigitalIslandShell> createState() => _DigitalIslandShellState();
}

class _DigitalIslandShellState extends State<DigitalIslandShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSweep();
  }

  @override
  void didUpdateWidget(DigitalIslandShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.calm != widget.calm) {
      _syncSweep();
    }
  }

  void _syncSweep() {
    if (widget.calm || MediaQuery.disableAnimationsOf(context)) {
      _sweep
        ..stop()
        ..value = 1;
    } else if (!_sweep.isAnimating) {
      // P7-D1: one pass of light, then the island rests (no frame on
      // every vsync while the driver only looks at Home).
      _sweep.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.height / 2);
    const ring = MoveraRadarOrb.offerAccent;
    final strength = widget.offers ? 1.0 : 0.0;
    // The ring and glow sit outside the shell's own easing. Always in the
    // tree, so the shell keeps its state when they come and go.
    return DecoratedBox(
      key: const ValueKey<String>('island-exclusive-glow'),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: strength <= 0
            ? null
            : [
                BoxShadow(
                  color: ring.withValues(alpha: 0.40 * strength),
                  blurRadius: DigitalIslandShell.offersGlowBlur,
                ),
              ],
      ),
      position: DecorationPosition.background,
      child: DecoratedBox(
        key: const ValueKey<String>('island-exclusive-ring'),
        decoration: BoxDecoration(
          borderRadius: radius,
          border: strength <= 0
              ? null
              : Border.all(
                  color: ring.withValues(alpha: strength),
                  width: DigitalIslandShell.offersRingWidth,
                ),
        ),
        position: DecorationPosition.foreground,
        child: _shell(radius),
      ),
    );
  }

  Widget _shell(BorderRadius radius) {
    return AnimatedContainer(
      width: widget.width,
      height: widget.height,
      duration: widget.duration,
      curve: widget.curve,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF111316), DigitalIslandShell.screen],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x47000000),
            blurRadius: 18,
            offset: Offset(0, 7),
          ),
        ],
      ),
      // On top of the screen, so nothing inside covers the contour.
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: Colors.white,
          width: DigitalIslandShell.contourWidth,
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _ScanLinesPainter()),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _sweep,
                  builder: (context, _) =>
                      CustomPaint(painter: _SweepPainter(_sweep.value)),
                ),
              ),
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: widget.child,
              ),
            ),
            // Glass: a soft highlight on the upper half.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: widget.height * 0.5,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x17FFFFFF), Color(0x00FFFFFF)],
                    ),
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

/// Switches island faces like a digital screen: the old face collapses to
/// a bright line, the new one opens from it with a short flicker.
class DigitalFaceSwitcher extends StatefulWidget {
  const DigitalFaceSwitcher({super.key, required this.child});

  /// Give each face its own key; a new key plays the switch.
  final Widget child;

  @override
  State<DigitalFaceSwitcher> createState() => _DigitalFaceSwitcherState();
}

class _DigitalFaceSwitcherState extends State<DigitalFaceSwitcher>
    with SingleTickerProviderStateMixin {
  static const double _split = 0.42;

  late final AnimationController _switch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 440),
    value: 1,
  );
  Widget? _previous;
  late Widget _current = widget.child;

  @override
  void didUpdateWidget(covariant DigitalFaceSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child.key == widget.child.key) {
      _current = widget.child;
      return;
    }
    _previous = _current;
    _current = widget.child;
    if (MediaQuery.disableAnimationsOf(context)) {
      _previous = null;
      _switch.value = 1;
    } else {
      _switch.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _switch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _switch,
      builder: (context, _) {
        final t = _switch.value;
        final previous = _previous;
        final Widget face;
        if (previous != null && t < _split) {
          // Old face squeezes into a line and dims.
          final k = Curves.easeIn.transform(t / _split);
          face = Opacity(
            opacity: 1 - 0.6 * k,
            child: Transform.scale(
              scaleX: 1 + 0.06 * k,
              scaleY: 1 - 0.94 * k,
              child: previous,
            ),
          );
        } else {
          final k = previous == null
              ? 1.0
              : ((t - _split) / (1 - _split)).clamp(0.0, 1.0);
          final open = Curves.easeOutCubic.transform(k);
          // A few quick flickers while the new face powers on.
          final flicker = k < 0.14
              ? 0.35
              : k < 0.24
              ? 0.95
              : k < 0.32
              ? 0.55
              : 1.0;
          face = Opacity(
            opacity: flicker,
            child: Transform.scale(scaleY: 0.06 + 0.94 * open, child: _current),
          );
        }
        // Bright line at the moment of the switch.
        final line = previous == null
            ? 0.0
            : (1 - (t - _split).abs() * 4).clamp(0.0, 1.0);
        return Stack(
          alignment: Alignment.center,
          children: [
            face,
            if (line > 0)
              IgnorePointer(
                child: Container(
                  height: 1.6,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85 * line),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.5 * line),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ScanLinesPainter extends CustomPainter {
  const _ScanLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 1;
    for (var y = 1.0; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScanLinesPainter oldDelegate) => false;
}

class _SweepPainter extends CustomPainter {
  const _SweepPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // The band crosses during the first part of each cycle, then rests.
    final pass = (t / 0.45).clamp(0.0, 1.0);
    if (pass >= 1) {
      return;
    }
    const band = 70.0;
    final x = -band + (size.width + band * 2) * pass;
    final rect = Rect.fromLTWH(x - band / 2, 0, band, size.height);
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.075),
          Colors.white.withValues(alpha: 0),
        ],
        transform: const GradientRotation(math.pi / 14),
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _SweepPainter oldDelegate) => oldDelegate.t != t;
}

/// "Updating" face: the four dots of the hidden total ripple while the
/// last trip's money is still coming in.
class DigitalUpdatingFace extends StatefulWidget {
  const DigitalUpdatingFace({super.key, this.unit, this.light = false});

  /// The money's symbol, e.g. `kr` or `€` ([DigitalIslandParts.unitOf]).
  /// Null: the zone's currency (Job 3 / L12).
  final String? unit;

  /// On Home's white island.
  final bool light;

  @override
  State<DigitalUpdatingFace> createState() => _DigitalUpdatingFaceState();
}

class _DigitalUpdatingFaceState extends State<DigitalUpdatingFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final light = widget.light;
    final face = Column(
      mainAxisSize: light ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          tr.updating,
          style: light ? HomeIslandLook.label : DigitalIslandParts._label,
        ),
        SizedBox(height: light ? 1 : 4),
        AnimatedBuilder(
          animation: _wave,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 4; i++) _dot(i),
              const SizedBox(width: 6),
              Text(
                widget.unit ?? Money.zoneSymbol,
                style: light
                    ? HomeIslandLook.amount
                    : const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        shadows: DigitalIslandShell.glow,
                      ),
              ),
            ],
          ),
        ),
      ],
    );
    return light ? HomeIslandLook.fit(face) : face;
  }

  /// Each dot lifts and brightens in turn, like a signal passing through.
  Widget _dot(int i) {
    final phase = (_wave.value - i * 0.16) % 1.0;
    final lift = math.sin(phase * math.pi * 2).clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(0, (widget.light ? -2.5 : -4) * lift),
      child: Container(
        width: widget.light ? 4.6 : 6,
        height: widget.light ? 4.6 : 6,
        margin: const EdgeInsets.symmetric(horizontal: 2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.light
              ? Color.lerp(HomeIslandLook.grey, HomeIslandLook.blue, lift)
              : Color.lerp(
                  const Color(0xFF7F8A90),
                  const Color(0xFF7FB6FF),
                  lift,
                ),
          boxShadow: widget.light
              ? null
              : [
                  BoxShadow(
                    color: const Color(
                      0xFF3B8BFF,
                    ).withValues(alpha: 0.6 * lift),
                    blurRadius: 6,
                  ),
                ],
        ),
      ),
    );
  }
}

/// Text of a message, shared with [DigitalMessageFace.widthFor].
const TextStyle messageStyle = TextStyle(
  color: Colors.white,
  fontSize: 15,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.1,
  shadows: DigitalIslandShell.glow,
);

/// A message on the island's screen: a lit icon in the message's colour
/// and a few words, centred; a small arrow when tapping does something.
class DigitalMessageFace extends StatefulWidget {
  const DigitalMessageFace({
    super.key,
    required this.title,
    required this.color,
    required this.icon,
    this.pulse = false,
    this.tappable = false,
    this.textRoom,
  });

  final String title;
  final Color color;
  final IconData icon;

  /// Width the words get once the island has its final size (see
  /// [textRoomIn]). Words longer than that go on two lines, a little
  /// smaller when needed, instead of being cut off with "…". Null: one
  /// line, as before.
  final double? textRoom;

  /// A live dot (e.g. "online") breathes instead of showing an icon.
  final bool pulse;

  /// Shows a small arrow: tapping the island acts on the message.
  final bool tappable;

  static const double _lamp = 24;
  static const double _gap = 9;
  static const double _arrow = 18;

  /// Width the face needs in [context]: lamp, gap, text and arrow.
  static double widthFor(
    BuildContext context,
    String title, {
    bool tappable = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: title,
        // The app's text style, as the words get it inside the island
        // (the caller may sit above the Scaffold that provides it).
        style:
            (Theme.of(context).textTheme.bodyMedium ??
                    DefaultTextStyle.of(context).style)
                .merge(messageStyle),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return 2 * (_lamp + _gap) + painter.width;
  }

  /// Room for the words in an island [islandWidth] wide whose sides are
  /// tucked away (14 + 14) inside its border (2).
  static double textRoomIn(double islandWidth) =>
      islandWidth - 14 - 14 - 2 - 2 * (_lamp + _gap);

  @override
  State<DigitalMessageFace> createState() => _DigitalMessageFaceState();
}

class _DigitalMessageFaceState extends State<DigitalMessageFace>
    with TickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// The words are written in from left to right while the island resizes.
  late final AnimationController _write = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (!widget.pulse || still) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
    if (still) {
      _write.value = 1;
    } else if (_write.value == 0 && !_write.isAnimating) {
      _write.forward();
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _write.dispose();
    super.dispose();
  }

  Widget _written(Widget text) => AnimatedBuilder(
    animation: _write,
    child: text,
    builder: (context, child) {
      final v = Curves.easeOutCubic.transform(_write.value);
      if (v >= 1) {
        return child!;
      }
      return ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => LinearGradient(
          colors: const [Colors.white, Colors.white, Color(0x00FFFFFF)],
          stops: [0, v, math.min(1.0, v + 0.14)],
        ).createShader(rect),
        child: child,
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final color = widget.color;
    const lamp = DigitalMessageFace._lamp;
    final Widget light = widget.pulse
        ? AnimatedBuilder(
            animation: _breath,
            builder: (context, _) {
              final t = _breath.value;
              return SizedBox(
                width: lamp,
                height: lamp,
                child: Center(
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.35 + 0.4 * t),
                          blurRadius: 6 + 8 * t,
                          spreadRadius: 1 + 3 * t,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          )
        : Container(
            width: lamp,
            height: lamp,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.55)),
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 8),
              ],
            ),
            child: Icon(widget.icon, size: 14, color: color),
          );
    final face = Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          light,
          const SizedBox(width: DigitalMessageFace._gap),
          Flexible(
            child: _written(
              _TickerLine(
                text: widget.title,
                style: messageStyle,
                room: widget.textRoom,
              ),
            ),
          ),
          SizedBox(
            width: DigitalMessageFace._lamp + DigitalMessageFace._gap,
            child: widget.tappable
                ? const Align(
                    alignment: Alignment.centerRight,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: DigitalMessageFace._arrow,
                      color: Color(0xFF9AA4AA),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
    // While the island morphs it can be narrower than the lamp and arrow
    // for a frame; the face is clipped then instead of overflowing.
    return LayoutBuilder(
      builder: (context, constraints) {
        const least = 2 * (DigitalMessageFace._lamp + DigitalMessageFace._gap);
        if (constraints.maxWidth >= least) {
          return face;
        }
        return ClipRect(
          child: OverflowBox(minWidth: 0, maxWidth: least, child: face),
        );
      },
    );
  }
}

/// Long copy remains accessible without moving the message away from center.
///
/// With [room] (the width the words get in the finished island): words
/// that do not fit on one line go on two, at the largest size that shows
/// them whole, so e.g. "Rider cancelled · +35,00 kr" is never cut off.
class _TickerLine extends StatelessWidget {
  const _TickerLine({required this.text, required this.style, this.room});
  final String text;
  final TextStyle style;
  final double? room;

  /// Two lines stay inside the island's height at these sizes.
  static const double _twoLineHeight = 1.15;
  static const int _smallerSteps = 4;

  /// One line at the normal size when it fits [room]; else two lines at
  /// the first size (normal, then 1 px smaller each step) that shows all
  /// the words.
  (int, TextStyle) _fit(BuildContext context, double room) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    bool fits(TextStyle s, int lines) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: s),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: lines,
      )..layout(maxWidth: room);
      // Whole, and (large system text) not taller than the island.
      final ok =
          !painter.didExceedMaxLines &&
          (lines == 1 || painter.height <= DigitalIslandParts.height);
      painter.dispose();
      return ok;
    }

    if (fits(base, 1)) {
      return (1, style);
    }
    final size = style.fontSize ?? 15;
    var two = style.copyWith(height: _twoLineHeight);
    for (var step = 0; step <= _smallerSteps; step++) {
      two = two.copyWith(fontSize: size - step);
      if (fits(base.merge(two), 2)) {
        break;
      }
    }
    return (2, two);
  }

  @override
  Widget build(BuildContext context) {
    final room = this.room;
    final (lines, fitted) = room == null || room <= 0
        ? (1, style)
        : _fit(context, room);
    return Tooltip(
      message: text,
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: fitted,
      ),
    );
  }
}

/// Island pieces shared by Home and the trip screen, so both islands look
/// and read the same.
class DigitalIslandParts {
  DigitalIslandParts._();

  /// Island height before the 80 % scale both screens draw it at.
  static const double height = 50.4;

  /// Normal width, before the scale.
  static const double width = 244;

  /// A money face with nothing to show yet, e.g. LAST TRIP before the
  /// first trip (driver-u125: it showed a sample figure).
  static const String noAmount = TodayEarnings.unknown;

  /// Reads today's total again; the island calls it as TODAY opens.
  static Future<void> refreshToday() => TodayEarnings.refresh();

  /// TODAY: the trips completed today on this phone (driver-u125: it was
  /// a sample figure).
  static Widget todayFace({bool light = false}) =>
      ValueListenableBuilder<String?>(
        key: const ValueKey<String>('island-today'),
        valueListenable: TodayEarnings.label,
        builder: (context, total, _) => amountFace(
          'island-today-amount',
          tr.todayCaps,
          total ?? TodayEarnings.unknown,
          light: light,
        ),
      );

  /// Menu icon; its arrow points right, the way the menu slides in.
  static Widget menuIcon() => Transform.flip(
    flipX: true,
    child: const Icon(
      Icons.menu_open_rounded,
      size: 24,
      color: Colors.white,
      shadows: DigitalIslandShell.glow,
    ),
  );

  /// The blue arrow, with a small magnifier saying "search".
  static const Widget searchIcon = Stack(
    alignment: Alignment.center,
    children: [
      Icon(
        Icons.navigation_rounded,
        size: 24,
        color: Color(0xFF3B8BFF),
        shadows: [Shadow(color: Color(0x803B8BFF), blurRadius: 10)],
      ),
      Positioned(
        right: 9,
        bottom: 12,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: SizedBox(
            width: 15,
            height: 15,
            child: Icon(Icons.search_rounded, size: 11, color: Colors.black),
          ),
        ),
      ),
    ],
  );

  // Faces shrink to fit rather than overflow on narrow phones.
  static Widget _fit(Widget child) =>
      FittedBox(fit: BoxFit.scaleDown, child: child);

  static const TextStyle _label = TextStyle(
    color: Color(0xFF9AA4AA),
    fontSize: 9.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
  );

  /// The symbol a money label ends with (`kr`, `€`, `DT`), so the island
  /// shows the trip's currency (audit B7: a France driver saw kr). Without
  /// one: the zone's once its config arrived, else today's total's symbol
  /// (Job 3 / L12). P26: a today's total made before the zone config (still
  /// "kr") never wins over the zone; with nothing known it is empty, never
  /// a guessed "kr".
  static String unitOf(String? label) {
    final own = _symbolOf(label);
    if (own != null) return own;
    if (Money.zoneKnown) return Money.zoneSymbol;
    return _symbolOf(TodayEarnings.label.value) ?? '';
  }

  static String? _symbolOf(String? label) {
    final text = label?.trim() ?? '';
    for (final entry in Money.symbols.entries) {
      if (text.endsWith(entry.value) || text.endsWith(entry.key)) {
        return entry.value;
      }
    }
    return null;
  }

  /// The hidden total, "•••• kr" (or "•••• €"): [unit], else the symbol of
  /// [label] (the last trip's fare) or the zone's. P26: it rebuilds when
  /// the zone currency or today's total arrives later.
  static Widget hiddenFace({String? unit, String? label, bool light = false}) =>
      ValueListenableBuilder<String?>(
        key: const ValueKey<String>('island-hidden'),
        valueListenable: Money.zoneCurrencyChanges,
        builder: (context, _, _) => ValueListenableBuilder<String?>(
          valueListenable: TodayEarnings.label,
          builder: (context, _, _) {
            final shown = unit ?? unitOf(label);
            return Center(
              child: _fit(
                Text(
                  shown.isEmpty ? '••••' : '•••• $shown',
                  style: light
                      ? HomeIslandLook.hidden
                      : const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          shadows: DigitalIslandShell.glow,
                        ),
                ),
              ),
            );
          },
        ),
      );

  /// A small label over an amount, e.g. "TODAY" / "183.25 kr".
  ///
  /// Tapping machine fault 3: from text 1.3 the two lines can be taller than
  /// the pill; the face then shrinks as a whole (never grows), so when it
  /// fits it is exactly as before.
  static Widget amountFace(
    String key,
    String label,
    String value, {
    bool light = false,
  }) {
    // The light face (Home) shrinks as a whole by itself.
    if (light) {
      return _labelled(
        key,
        label,
        Text(value, maxLines: 1, style: HomeIslandLook.amount),
        light: true,
      );
    }
    return FittedBox(
      // The face's key on its outermost widget, as before (a switcher between
      // faces reads it).
      key: ValueKey<String>(key),
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: _label),
          const SizedBox(height: 2),
          _fit(
            Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                fontFeatures: [FontFeature.tabularFigures()],
                shadows: DigitalIslandShell.glow,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "SLIDE TO OPEN / Ride history".
  static Widget historyFace({bool light = false}) => _labelled(
    'island-history',
    tr.slideToOpen,
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr.rideHistory,
          style: light
              ? HomeIslandLook.amount
              : const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  shadows: DigitalIslandShell.glow,
                ),
        ),
        const SizedBox(width: 4),
        Icon(
          Icons.keyboard_double_arrow_right_rounded,
          size: light ? 14 : 18,
          color: light ? HomeIslandLook.blue : const Color(0xFF3B8BFF),
        ),
      ],
    ),
    light: light,
  );

  /// Two lines: a small label, and what it is about.
  static Widget _labelled(
    String key,
    String label,
    Widget value, {
    required bool light,
  }) {
    if (light) {
      return HomeIslandLook.fit(
        key: ValueKey<String>(key),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: HomeIslandLook.label),
            value,
          ],
        ),
      );
    }
    return Column(
      key: ValueKey<String>(key),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(label, style: _label),
        const SizedBox(height: 2),
        _fit(value),
      ],
    );
  }

  /// Colour and icon of a message tone.
  static (Color, IconData) toneLook(IslandTone tone) => switch (tone) {
    IslandTone.success => (const Color(0xFF2BD47D), Icons.check_rounded),
    IslandTone.info => (const Color(0xFF4C97FF), Icons.info_outline_rounded),
    IslandTone.warning => (
      const Color(0xFFFFB020),
      Icons.priority_high_rounded,
    ),
    IslandTone.alert => (const Color(0xFFFF5A4E), Icons.close_rounded),
  };
}

// ---------------------------------------------------------------------------
// New Year design (owner 29 Dec 2026, Rules plan/NEW-YEAR-DESIGN.md designs 1
// to 18): the white island's messages and money faces.

/// Sizes and colours of the white island's New Year faces.
abstract final class NoticeLook {
  /// Designs 2 to 18: the icon 19, the words 13.5 semi-bold in the ink.
  static const double icon = 19;
  static const double gap = HomeIslandLook.gap;
  static const TextStyle words = TextStyle(
    color: HomeIslandLook.ink,
    fontSize: 13.5,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// Designs 4, 11, 12 and 17: as today, the icon 23.4 and the words 16.6
  /// bold (semi-bold for design 11), smaller when the island is too narrow.
  static const double keptIcon = HomeIslandLook.icon;
  static TextStyle kept({bool semiBold = false}) => HomeIslandLook.words
      .copyWith(fontWeight: semiBold ? FontWeight.w600 : FontWeight.w700);

  /// The island is 12 % longer than what it holds (designs 2, 6, 18).
  static const double longer = 1.12;

  /// Free room at each end before the 12 %: a fitted island (design 18) and
  /// a text-fit island with dots (designs 2, 3 and 6).
  static const double fittedEnds = 11.16;
  static const double textFitEnds = 19.8;

  /// Designs 2, 3 and 6: the words a little to the left of centre.
  static const double toTheLeft = 5;

  /// Designs 11, 12 and 18: the reversed islands.
  static const Color red = Color(0xFFFF5A4E);
  static const Color green = Color(0xFF17A25B);

  /// Design 6: the radar in the Go button blue.
  static const Color goBlue = Color(0xFF3470DB);

  /// Designs 2 and 6: three dots on the words' bottom line, a little to the
  /// right of the last letter, a little space between them.
  static const double dot = 3.4;
  static const double dotGap = 4;
  static const double dotsLead = 7.4;
  static const double dotsWidth = dotsLead + 3 * dot + 2 * dotGap;

  /// Designs 7, 8 and 13: the small line under the last letter.
  static const double lineWidth = 8;
  static const double lineThick = 2;
  static const double lineBelow = 3.3;

  /// Design 1: the rider cancelled, its icon 7.8 from the island's end.
  static const double cancelledIcon = 21;
  static const double cancelledStart = 7.8;
  static const TextStyle cancelledWords = TextStyle(
    color: HomeIslandLook.ink,
    fontSize: 8,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const Color feeGreen = Color(0xFF22A447);
  static const TextStyle fee = TextStyle(
    color: feeGreen,
    fontSize: 11.6,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// "Accepting…" without its "…": the island draws its own dots.
  static String withoutDots(String text) =>
      text.replaceFirst(RegExp(r'\s*(…|\.\.\.)\s*$'), '');

  /// The words a message shows.
  static String wordsOf(IslandMessage message) =>
      message.look == IslandLook.accepting
      ? withoutDots(message.title)
      : message.title;

  static bool _big(IslandMessage message) =>
      message.look == IslandLook.kept || message.width != null;

  static double _textWidth(BuildContext context, String text, TextStyle s) =>
      HomeIslandLook.widthOf(context, TextSpan(text: text, style: s));

  /// Design 18: icon, gap and words, the island fitted to them.
  static double fitted(BuildContext context, String text, {double? iconSize}) =>
      longer *
      ((iconSize ?? icon) +
          gap +
          _textWidth(context, text, words) +
          2 * fittedEnds);

  /// Designs 2 and 6: text-fit, then 12 % longer; the dots fit inside.
  static double textFit(BuildContext context, String text) =>
      longer *
      (icon +
          gap +
          _textWidth(context, withoutDots(text), words) +
          2 * textFitEnds);

  /// Design 6: the "Finding trips" island.
  static double searchingWidth(BuildContext context, String title) =>
      textFit(context, title);

  /// The island's width for [message] (before the widest it may be).
  static double widthFor(BuildContext context, IslandMessage message) {
    if (_big(message)) {
      return message.width ?? HomeIslandLook.messageWidth;
    }
    switch (message.look) {
      case IslandLook.accepting:
        return textFit(context, message.title);
      case IslandLook.accepted:
        // Design 3: exactly as wide as the accepting island; wider only
        // where its own words would not fit in it (another language).
        return math.max(
          textFit(context, tr.offerAccepting),
          icon +
              gap +
              _textWidth(context, message.title, words) +
              2 * HomeIslandLook.ends,
        );
      case IslandLook.riderCancelled:
        final detail = message.detail;
        if (detail == null) {
          return fitted(context, message.title, iconSize: cancelledIcon);
        }
        final text = math.max(
          _textWidth(context, message.title, cancelledWords),
          _textWidth(context, detail, fee),
        );
        return longer * (cancelledIcon + gap + text + 2 * fittedEnds);
      case IslandLook.fitted:
      case IslandLook.kept:
      case IslandLook.reversedRed:
      case IslandLook.reversedGreen:
        return fitted(context, message.title);
    }
  }

  /// The island's colour behind [message]: red or green when reversed.
  static Color? fillOf(IslandMessage message) => switch (message.look) {
    IslandLook.reversedRed => red,
    IslandLook.reversedGreen => green,
    _ => null,
  };
}

/// The icon of a message on the white island: the owner's round icons,
/// recoloured or reversed where a design says so.
class NoticeIcon extends StatelessWidget {
  const NoticeIcon({super.key, required this.message, required this.size});

  final IslandMessage message;
  final double size;

  /// A white circle with the island's colour inside ([fill]): the owner's
  /// icon whose circle has blue value [circleBlue] turned inside out.
  static ColorFilter reversed(Color fill, int circleBlue) {
    double row(double c) => (255 - c) / (255 - circleBlue);
    List<double> channel(double c) => [0, 0, -row(c), 0, c + 255 * row(c)];
    return ColorFilter.matrix(<double>[
      ...channel(fill.r * 255),
      ...channel(fill.g * 255),
      ...channel(fill.b * 255),
      0, 0, 0, 1, 0, //
    ]);
  }

  /// The owner's blue info icon in [color]: the circle takes the colour, the
  /// white "i" stays white (design 8).
  static ColorFilter recoloured(Color color, {int circleRed = 42}) {
    List<double> channel(double c) {
      final k = (255 - c) / (255 - circleRed);
      return [k, 0, 0, 0, c - circleRed * k];
    }

    return ColorFilter.matrix(<double>[
      ...channel(color.r * 255),
      ...channel(color.g * 255),
      ...channel(color.b * 255),
      0, 0, 0, 1, 0, //
    ]);
  }

  @override
  Widget build(BuildContext context) {
    Widget picture(String asset) => Image.asset(
      asset,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    switch (message.look) {
      case IslandLook.accepted:
        return picture(AppAssets.islandMatched);
      case IslandLook.riderCancelled:
        return picture(AppAssets.islandRiderCancelled);
      case IslandLook.reversedRed:
        return ColorFiltered(
          key: const ValueKey<String>('island-icon-reversed'),
          colorFilter: reversed(NoticeLook.red, 47),
          child: picture(AppAssets.islandProblem),
        );
      case IslandLook.reversedGreen:
        return ColorFiltered(
          key: const ValueKey<String>('island-icon-reversed'),
          colorFilter: reversed(NoticeLook.green, 90),
          child: picture(AppAssets.islandGood),
        );
      case IslandLook.fitted:
      case IslandLook.accepting:
      case IslandLook.kept:
        final color = message.iconColor;
        final asset = HomeIslandLook.pictureOf(message);
        if (color == null) return picture(asset);
        return ColorFiltered(
          key: const ValueKey<String>('island-icon-recoloured'),
          colorFilter: recoloured(Color(color)),
          child: picture(asset),
        );
    }
  }
}

/// A message on the white island in the New Year design: the icon and a
/// few words, centred; dots, a small line or a second line where the design
/// has them.
class IslandNoticeFace extends StatefulWidget {
  const IslandNoticeFace({super.key, required this.message});

  final IslandMessage message;

  @override
  State<IslandNoticeFace> createState() => _IslandNoticeFaceState();
}

class _IslandNoticeFaceState extends State<IslandNoticeFace>
    with SingleTickerProviderStateMixin {
  /// Design 2: the dots jump one after the other until the answer comes.
  late final AnimationController _jump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  bool get _dots => widget.message.look == IslandLook.accepting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_dots || MediaQuery.disableAnimationsOf(context)) {
      _jump.stop();
    } else if (!_jump.isAnimating) {
      _jump.repeat();
    }
  }

  @override
  void dispose() {
    _jump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    if (message.look == IslandLook.riderCancelled && message.detail != null) {
      return _cancelled(message);
    }
    final big = NoticeLook._big(message);
    final reversed = NoticeLook.fillOf(message) != null;
    var style = big
        ? NoticeLook.kept(semiBold: message.semiBold)
        : NoticeLook.words;
    if (reversed) style = style.copyWith(color: Colors.white);
    final size = big
        ? NoticeLook.keptIcon
        : message.look == IslandLook.riderCancelled
        ? NoticeLook.cancelledIcon
        : NoticeLook.icon;
    final line = message.underline;
    if (big) {
      // Designs 4, 11, 12 and 17 (as today): the icon keeps its size, only
      // the words get smaller when the island is too narrow for them.
      return Semantics(
        label: message.title,
        excludeSemantics: true,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NoticeIcon(message: message, size: size),
              const SizedBox(width: NoticeLook.gap),
              Flexible(
                child: IslandWords(
                  NoticeLook.wordsOf(message),
                  style: style,
                  underline: line == null ? null : Color(line),
                  oneLineMin: 9,
                ),
              ),
            ],
          ),
        ),
      );
    }
    Widget row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NoticeIcon(message: message, size: size),
        const SizedBox(width: NoticeLook.gap),
        Flexible(
          child: IslandWords(
            NoticeLook.wordsOf(message),
            style: style,
            underline: line == null ? null : Color(line),
            dots: _dots ? _jump : null,
          ),
        ),
      ],
    );
    if (message.look == IslandLook.accepting ||
        message.look == IslandLook.accepted) {
      row = Transform.translate(
        offset: const Offset(-NoticeLook.toTheLeft, 0),
        child: row,
      );
    }
    return Semantics(
      label: message.title,
      excludeSemantics: true,
      child: Center(child: row),
    );
  }

  /// Design 1 view 4: the red icon, "Rider cancelled" and the fee in green.
  Widget _cancelled(IslandMessage message) {
    final detail = message.detail!;
    // island-approved-4-white-fr.png: the icon close to the left end, the
    // words after it, the free room on the right.
    return Semantics(
      label: '${message.title} $detail',
      excludeSemantics: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Transform.translate(
          offset: const Offset(
            NoticeLook.cancelledStart - HomeIslandLook.ends,
            0,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                NoticeIcon(message: message, size: NoticeLook.cancelledIcon),
                const SizedBox(width: NoticeLook.gap),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.title,
                      maxLines: 1,
                      style: NoticeLook.cancelledWords,
                    ),
                    const SizedBox(height: 2),
                    IslandMoney(
                      detail,
                      key: const ValueKey<String>('island-cancel-fee'),
                      style: NoticeLook.fee,
                      unitStyle: NoticeLook.fee.copyWith(fontSize: 8),
                      unitDrop: 3.2,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One line of an island's words; with [underline] a small line under the
/// last letter (designs 7, 8, 13), with [dots] three dots that jump on the
/// words' bottom line (designs 2, 6).
class IslandWords extends StatelessWidget {
  const IslandWords(
    this.text, {
    super.key,
    required this.style,
    this.underline,
    this.dots,
    this.oneLineMin = _oneLine,
  });

  final String text;
  final TextStyle style;
  final Color? underline;

  /// The smallest one line before two lines (designs 11 and 12 keep one
  /// small line, as in island-hold-red-fr.png).
  final double oneLineMin;

  /// The dots' loop, 0 to 1; null: no dots.
  final Animation<double>? dots;

  /// One line never gets smaller than this while two lines can do better
  /// (as before the New Year design: always whole, never cut off).
  static const double _oneLine = 12;
  static const double _twoLines = 12 * 1.1;
  static const double _smallest = 7;

  /// One line at the normal size (the system's text size included) when it
  /// fits [room]; then a little smaller; then two lines at the largest size
  /// that fits the island.
  (int, TextStyle) _fit(BuildContext context, double room) {
    final base = DefaultTextStyle.of(context).style;
    final normal = MediaQuery.textScalerOf(
      context,
    ).scale(style.fontSize ?? NoticeLook.words.fontSize!);
    if (!room.isFinite) return (1, style.copyWith(fontSize: normal));
    bool fits(TextStyle s, int lines) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(s)),
        textDirection: Directionality.of(context),
        maxLines: lines,
      )..layout(maxWidth: math.max(0, room));
      final ok =
          !painter.didExceedMaxLines &&
          painter.height <= HomeIslandLook.height - 2;
      painter.dispose();
      return ok;
    }

    for (var size = normal; size >= oneLineMin; size -= 0.5) {
      final one = style.copyWith(fontSize: size);
      if (fits(one, 1)) return (1, one);
    }
    var two = style.copyWith(fontSize: _twoLines, height: 1.15);
    for (var size = _twoLines; size >= _smallest; size -= 0.5) {
      two = two.copyWith(fontSize: size);
      if (fits(two, 2)) break;
    }
    return (2, two);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final dots = this.dots;
      final room =
          constraints.maxWidth - (dots == null ? 0 : NoticeLook.dotsWidth);
      final (lines, fitted) = _fit(context, room);
      final words = Text(
        text,
        key: const ValueKey<String>('island-words'),
        maxLines: lines,
        softWrap: lines > 1,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        // The size already follows the system's text size.
        textScaler: TextScaler.noScaling,
        style: fitted,
      );
      final line = underline;
      if (lines > 1 || (line == null && dots == null)) return words;
      return CustomPaint(
        key: ValueKey<String>(dots != null ? 'island-dots' : 'island-line'),
        foregroundPainter: _WordsMarksPainter(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(fitted),
          scaler: TextScaler.noScaling,
          direction: Directionality.of(context),
          underline: line,
          dots: dots,
          still: MediaQuery.disableAnimationsOf(context),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            right: dots == null ? 0 : NoticeLook.dotsWidth,
          ),
          child: words,
        ),
      );
    },
  );
}

class _WordsMarksPainter extends CustomPainter {
  _WordsMarksPainter({
    required this.text,
    required this.style,
    required this.scaler,
    required this.direction,
    this.underline,
    this.dots,
    this.still = false,
  }) : super(repaint: dots);

  final String text;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;
  final Color? underline;
  final Animation<double>? dots;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final line = underline;
    if (line != null && text.isNotEmpty) {
      final chars = text.characters;
      final start = text.length - chars.last.length;
      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: text.length),
      );
      if (boxes.isNotEmpty) {
        final box = boxes.last;
        final middle = (box.left + box.right) / 2;
        final top = baseline + NoticeLook.lineBelow - NoticeLook.lineThick / 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              middle - NoticeLook.lineWidth / 2,
              top,
              NoticeLook.lineWidth,
              NoticeLook.lineThick,
            ),
            const Radius.circular(NoticeLook.lineThick / 2),
          ),
          Paint()..color = line,
        );
      }
    }
    final loop = dots;
    if (loop != null) {
      final paint = Paint()..color = style.color ?? HomeIslandLook.ink;
      const r = NoticeLook.dot / 2;
      for (var i = 0; i < 3; i++) {
        final x =
            painter.width +
            NoticeLook.dotsLead +
            r +
            i * (NoticeLook.dot + NoticeLook.dotGap);
        canvas.drawCircle(
          Offset(x, baseline - r - lift(still ? 0 : loop.value, i)),
          r,
          paint,
        );
      }
    }
    painter.dispose();
  }

  /// How high dot [i] jumps at [t] of the loop: one after the other, then a
  /// short rest.
  static double lift(double t, int i) {
    final phase = (t - i * 0.16) % 1.0;
    if (phase >= 0.36) return 0;
    return 3 * math.sin(phase / 0.36 * math.pi);
  }

  @override
  bool shouldRepaint(_WordsMarksPainter old) =>
      old.text != text ||
      old.style != style ||
      old.underline != underline ||
      old.dots != dots ||
      old.still != still ||
      old.scaler != scaler;
}

/// Design 6: the searching radar, a shiny dot with one circle around it in
/// the Go button blue; the dot grows and shrinks very slightly and a thin
/// circle comes out of it, grows and fades, softly.
class IslandRadarIcon extends StatefulWidget {
  const IslandRadarIcon({super.key, this.size = NoticeLook.icon});

  final double size;

  @override
  State<IslandRadarIcon> createState() => _IslandRadarIconState();
}

class _IslandRadarIconState extends State<IslandRadarIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey<String>('island-finding-lamp'),
    size: Size.square(widget.size),
    painter: _RadarIconPainter(_pulse),
  );
}

class _RadarIconPainter extends CustomPainter {
  _RadarIconPainter(this.pulse) : super(repaint: pulse);

  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final t = pulse.value;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    const blue = NoticeLook.goBlue;
    // The soft circle: from the edge, 30 % larger, fading out.
    final wave = Curves.easeOut.transform(t);
    canvas.drawCircle(
      c,
      r * (1 + 0.3 * wave),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = blue.withValues(alpha: 0.32 * (1 - wave)),
    );
    // The icon (icon-searching-radar-blue-approved.png): a blue disc, a
    // white ring, a blue dot that breathes very slightly.
    canvas.drawCircle(c, r, Paint()..color = blue);
    canvas.drawCircle(c, r * 0.645, Paint()..color = Colors.white);
    final breath = 1 + 0.04 * math.sin(t * 2 * math.pi);
    canvas.drawCircle(c, r * 0.496 * breath, Paint()..color = blue);
  }

  @override
  bool shouldRepaint(_RadarIconPainter old) => old.pulse != pulse;
}

/// An amount with its currency raised after it ("100,06 €"): design 1.
/// [underlined]: a short green line under the currency, level with the
/// amount's bottom.
class IslandMoney extends StatelessWidget {
  const IslandMoney(
    this.label, {
    super.key,
    required this.style,
    required this.unitStyle,
    this.underlined = false,
    this.unitDrop = 0,
  });

  final String label;
  final TextStyle style;
  final TextStyle unitStyle;
  final bool underlined;

  /// How far the raised currency sits under the amount's top.
  final double unitDrop;

  /// Design 1: the green line under the currency.
  static const Color line = Color(0xFF22A447);
  static const double lineThick = 1.4;

  /// "100,06 €" → ("100,06", "€"); "+45 kr" → ("+45", "kr"); a label with
  /// no known symbol keeps all its words.
  static (String, String) split(String label) {
    final text = label.trim();
    for (final entry in Money.symbols.entries) {
      for (final symbol in {entry.value, entry.key}) {
        if (symbol.isNotEmpty && text.endsWith(symbol)) {
          return (
            text.substring(0, text.length - symbol.length).trimRight(),
            entry.value,
          );
        }
      }
    }
    return (text, '');
  }

  @override
  Widget build(BuildContext context) {
    final (amount, unit) = split(label);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(amount, maxLines: 1, softWrap: false, style: style),
        if (unit.isNotEmpty) ...[
          SizedBox(width: (style.fontSize ?? 14) * 0.25),
          Padding(
            padding: EdgeInsets.only(top: unitDrop),
            child: IslandUnit(unit, style: unitStyle, underlined: underlined),
          ),
        ],
      ],
    );
  }
}

/// The raised currency of an island amount, with its green line (design 1).
class IslandUnit extends StatelessWidget {
  const IslandUnit(
    this.unit, {
    super.key,
    required this.style,
    this.underlined = false,
    this.lineTop,
  });

  final String unit;
  final TextStyle style;
  final bool underlined;

  /// Where the line sits under the top of the currency.
  final double? lineTop;

  @override
  Widget build(BuildContext context) {
    final text = Text(unit, maxLines: 1, softWrap: false, style: style);
    if (!underlined) return text;
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          text,
          SizedBox(height: lineTop ?? 0),
          Container(
            key: const ValueKey<String>('island-unit-line'),
            height: IslandMoney.lineThick,
            decoration: BoxDecoration(
              color: IslandMoney.line,
              borderRadius: BorderRadius.circular(IslandMoney.lineThick / 2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Design 1 (owner 29 Dec 2026): the island's money faces. A small grey
/// label ("LAST TRIP", "TODAY"), the big amount with its raised currency
/// and a green line under it, or "•••• €" when hidden; the eye button on the
/// right says whether the money shows.
class IslandMoneyFace extends StatelessWidget {
  const IslandMoneyFace({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.islandWidth,
    this.hidden = false,
  });

  final String label;

  /// The amount ("100,06 €"); ignored while [hidden].
  final String value;

  /// The currency shown after the hidden dots.
  final String unit;
  final double islandWidth;
  final bool hidden;

  /// Design 1 (island-approved-4-white-fr.png, 39.3 high).
  static const double width = 152;
  static const double start = 16.7;
  static const double eye = 28.3;
  static const double eyeEnd = 5.5;
  static const Color eyeFill = Color(0xFFF3F4F6);
  static const Color eyeInk = Color(0xFF5A5C64);
  static const double labelTop = 8;
  static const double amountTop = 16;
  static const TextStyle labelStyle = TextStyle(
    color: Color(0xFF8F9197),
    fontSize: 6.6,
    height: 1,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.75,
  );
  static const TextStyle amountStyle = TextStyle(
    color: Color(0xFF111111),
    fontSize: 17.5,
    height: 1,
    fontWeight: FontWeight.w700,
    letterSpacing: -1,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle unitStyle = TextStyle(
    color: Color(0xFF6E7178),
    fontSize: 11.5,
    height: 1,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const double hiddenDot = 5.5;
  static const double hiddenPitch = 9.4;

  /// What the face says, read out by a screen reader: "•••• €" while
  /// hidden, else the amount ("100,06 €").
  String get spoken => hidden ? (unit.isEmpty ? '••••' : '•••• $unit') : value;

  @override
  Widget build(BuildContext context) {
    final Widget money;
    if (hidden) {
      money = Row(
        key: const ValueKey<String>('island-money-hidden'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 4; i++)
            Padding(
              padding: EdgeInsets.only(
                right: i < 3 ? hiddenPitch - hiddenDot : 0,
                bottom: 3.6,
              ),
              child: Container(
                width: hiddenDot,
                height: hiddenDot,
                decoration: const BoxDecoration(
                  color: Color(0xFF111111),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          if (unit.isNotEmpty) ...[
            const SizedBox(width: 6.5),
            IslandUnit(unit, style: unitStyle, underlined: true, lineTop: 1.5),
          ],
        ],
      );
    } else {
      final (amount, own) = IslandMoney.split(value);
      money = Row(
        key: const ValueKey<String>('island-money-amount'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(amount, maxLines: 1, softWrap: false, style: amountStyle),
          if (own.isNotEmpty) ...[
            const SizedBox(width: 4.8),
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: IslandUnit(
                own,
                style: unitStyle,
                underlined: true,
                lineTop: 2.4,
              ),
            ),
          ],
        ],
      );
    }
    return Semantics(
      label: '$label $spoken',
      excludeSemantics: true,
      child: _laidOut(money),
    );
  }

  Widget _laidOut(Widget money) {
    return OverflowBox(
      minWidth: islandWidth,
      maxWidth: islandWidth,
      minHeight: HomeIslandLook.height,
      maxHeight: HomeIslandLook.height,
      child: SizedBox(
        width: islandWidth,
        height: HomeIslandLook.height,
        child: Stack(
          children: [
            Positioned(
              left: start,
              top: labelTop,
              right: eye + eyeEnd + 4,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: labelStyle,
              ),
            ),
            Positioned(
              left: start,
              top: amountTop,
              right: eye + eyeEnd + 4,
              child: Align(
                alignment: Alignment.topLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: money,
                ),
              ),
            ),
            Positioned(
              right: eyeEnd,
              top: (HomeIslandLook.height - eye) / 2,
              child: Container(
                key: const ValueKey<String>('island-eye'),
                width: eye,
                height: eye,
                decoration: const BoxDecoration(
                  color: eyeFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 14.5,
                  color: eyeInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
