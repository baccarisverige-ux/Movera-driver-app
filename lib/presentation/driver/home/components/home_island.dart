import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';

/// Sizes, colours and texts at the top of Home (owner 2026-12-23, new look
/// 26 Dec): a white island between two round buttons. The trip's black island keeps
/// its own look (DigitalIslandShell).
abstract final class HomeIslandLook {
  /// The island and Home's four round buttons are equally high (owner 26
  /// Dec: 39.3, was 35; icons and words 12 % larger with it).
  static const double height = 39.3;
  static const double _grown = 1.1 * 1.12;

  /// The island at rest.
  static const double width = 155 * 1.12;

  /// A message: at least this wide where the phone has the room.
  static const double messageWidth = 250;

  /// The buttons from the screen's sides, and the least room to the island.
  static const double side = 16;
  static const double room = 8;

  /// Touch area, taller and wider than what is painted.
  static const double touch = 48;
  static const double slop = (touch - height) / 2;

  /// The island takes touches this much above it (over 44 in all).
  static const double above = 12;

  /// The island's top edge under the phone's own status bar.
  static const double underStatusBar = 14;

  /// Free space inside the island's two round ends.
  static const double ends = 12 * 1.12;

  static const double icon = 19 * _grown;
  static const double gap = 7 * 1.12;

  static const Color ink = Color(0xFF0D1118);
  static const Color icons = Color(0xFF14181F);
  static const Color grey = Color(0xFF5D646C);
  static const Color green = Color(0xFF15803D);
  static const Color blue = Color(0xFF1D5FD6);

  /// T18: the round buttons' and the island's thin edge, and the menu and
  /// search icons' ink (the rider app's #35383F).
  static const Color edge = Color(0xFFE4E6EB);
  static const Color topIcons = Color(0xFF35383F);

  /// Dark mode G3, THE ONE-LINE SETTING. DECIDED (owner, TestFlight 123,
  /// 30 Dec: "All island must same color and also icons in home page"):
  /// true = every island face, the offer pills and Home's round buttons
  /// turn dark with the app, in the one fill [MoveraTokens.islandFill];
  /// false = their white face on the night map (the old look). "LAST TRIP"
  /// follows it. By day nothing changes either way.
  static bool darkWithApp = true;

  /// Whether the island is drawn dark here.
  static bool nightOf(BuildContext context) =>
      darkWithApp && Theme.of(context).brightness == Brightness.dark;

  /// The island's colours by night: MoveraTokens.dark (PROPOSAL: the app's
  /// dark card, line and texts; island* = hues lifted); by day as today.
  static Color faceOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.islandFill : MoveraTokens.light.islandFill;

  /// The offer ring (radar offers, an Exclusive): 2 px by day as today; by
  /// night the owner's option B, a thin 1.5 px brand-blue edge.
  static const double ringDay = 2;
  static const double ringNight = 1.5;
  static double ringOf(BuildContext c) => nightOf(c) ? ringNight : ringDay;

  /// An offer pill's icon: its own colour by day; by night light blue
  /// (option B; 6.1:1 on the fill).
  static Color offerIconOf(BuildContext c, Color day) =>
      nightOf(c) ? MoveraTokens.dark.islandBlue : day;
  static Color edgeOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.line : edge;
  static Color inkOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.text : ink;
  static Color iconsOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.text : icons;
  static Color greyOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.textSecond : grey;
  static Color topIconsOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.textSoft : topIcons;
  static Color blueOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.islandBlue : blue;
  static Color greenOf(BuildContext c) =>
      nightOf(c) ? MoveraTokens.dark.islandGreen : green;

  /// [day] as today, or [night] when the island is drawn dark.
  static Color pick(BuildContext c, Color day, Color night) =>
      nightOf(c) ? night : day;
  static TextStyle _ink(BuildContext c, TextStyle s) =>
      nightOf(c) ? s.copyWith(color: inkOf(c)) : s;
  static TextStyle _grey(BuildContext c, TextStyle s) =>
      nightOf(c) ? s.copyWith(color: greyOf(c)) : s;
  static TextStyle wordsOf(BuildContext c) => _ink(c, words);
  static TextStyle quietOf(BuildContext c) => _grey(c, quiet);
  static TextStyle hiddenOf(BuildContext c) => _ink(c, hidden);
  static TextStyle amountOf(BuildContext c) => _ink(c, amount);
  static TextStyle labelOf(BuildContext c) => _grey(c, label);

  static const TextStyle words = TextStyle(
    color: ink,
    fontSize: 13.5 * _grown,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );
  static const TextStyle quiet = TextStyle(
    color: grey,
    fontSize: 13 * _grown,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// The hidden total, "•••• kr".
  static const TextStyle hidden = TextStyle(
    color: ink,
    fontSize: 13.5 * _grown,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
  );
  static const TextStyle amount = TextStyle(
    color: ink,
    fontSize: 14 * _grown,
    height: 1.15,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle label = TextStyle(
    color: grey,
    fontSize: 8 * _grown,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
  );

  /// The widest the island gets: the buttons stay free on both sides.
  static double widest(double screen) =>
      math.max(0, screen - 2 * (side + height + room));

  /// Large system text grows the words as far as the island's height goes.
  static TextScaler scaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);

  /// Width of [span] on one line, in the app's font.
  static double widthOf(BuildContext context, TextSpan span) {
    final painter = TextPainter(
      text: TextSpan(
        style: Theme.of(context).textTheme.bodyMedium,
        children: [span],
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  /// In the middle, and smaller rather than cut off.
  static Widget fit(Widget child, {Key? key}) => Center(
    key: key,
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  );

  /// The owner's icon of a message.
  static String pictureOf(IslandMessage message) => message.icon != null
      ? AppAssets.islandBolt
      : switch (message.tone) {
          IslandTone.success => AppAssets.islandGood,
          IslandTone.info => AppAssets.islandInfo,
          IslandTone.warning => AppAssets.islandLook,
          IslandTone.alert => AppAssets.islandProblem,
        };
}

/// One of the owner's round message icons.
class HomeIslandPicture extends StatelessWidget {
  const HomeIslandPicture(this.asset, {super.key});

  final String asset;

  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    width: HomeIslandLook.icon,
    height: HomeIslandLook.icon,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

/// The white surface of the island and of Home's round buttons.
class HomeTopSurface extends StatelessWidget {
  const HomeTopSurface({super.key, required this.child, this.ring, this.fill});

  final Widget child;

  /// New Year designs 11, 12 and 18: a reversed red or green island.
  final Color? fill;

  /// A 2 px ring while Radar offers are up.
  final Color? ring;

  static const _radius = BorderRadius.all(
    Radius.circular(HomeIslandLook.height / 2),
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: _radius,
      color: fill ?? HomeIslandLook.faceOf(context),
      // T18 (APPROVED-driver-home.png): a thin light grey edge.
      border: Border.fromBorderSide(
        BorderSide(color: HomeIslandLook.edgeOf(context), width: .5),
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1F1E1E1E),
          offset: Offset(0, 0.6),
          blurRadius: 1,
        ),
        BoxShadow(
          color: Color(0x211E1E1E),
          offset: Offset(0, 3),
          blurRadius: 7,
        ),
      ],
    ),
    child: CustomPaint(
      foregroundPainter: switch (ring) {
        final ring? => IslandRingPainter(ring, HomeIslandLook.ringOf(context)),
        null => null,
      },
      child: ClipRRect(borderRadius: _radius, child: child),
    ),
  );
}

/// The blue ring while offers are up.
class IslandRingPainter extends CustomPainter {
  const IslandRingPainter(this.ring, [this.width = HomeIslandLook.ringDay]);

  final Color ring;

  /// The line's width (TestFlight 123: 1.5 by night, 2 by day).
  final double width;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    ).deflate(width / 2),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = ring,
  );

  @override
  bool shouldRepaint(IslandRingPainter oldDelegate) =>
      oldDelegate.ring != ring || oldDelegate.width != width;
}

/// The island in the middle. Only its width changes, with a soft glide. It
/// takes touches a little above it too; the map below it keeps its own.
class HomeIslandShell extends StatelessWidget {
  const HomeIslandShell({
    super.key,
    required this.width,
    required this.offers,
    this.exclusive = false,
    required this.touch,
    required this.child,
    this.fill,
  });

  /// New Year designs 11, 12 and 18: the island red or green.
  final Color? fill;

  final double width;

  /// Radar offers are up on Home: a blue ring (owner 24 Dec).
  final bool offers;

  /// An Exclusive offer is up: the same ring.
  final bool exclusive;

  static const Color offerRing = Color(0xFF058CFF);

  /// Makes the whole island take touches.
  final Widget Function(Widget island) touch;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 680),
    curve: Curves.easeOutCubic,
    width: width,
    height: HomeIslandLook.above + HomeIslandLook.height,
    child: Material(
      type: MaterialType.transparency,
      child: touch(
        Padding(
          padding: const EdgeInsets.only(top: HomeIslandLook.above),
          child: HomeTopSurface(
            key: const ValueKey<String>('home-island'),
            ring: offers || exclusive ? offerRing : null,
            fill: fill,
            child: SizedBox.expand(child: child),
          ),
        ),
      ),
    ),
  );
}

/// One of Home's four round buttons: [HomeIslandLook.height] across, with a
/// 48 x 48 touch area; at the top it ends where the widest island begins.
class HomeTopButton extends StatelessWidget {
  const HomeTopButton({
    super.key,
    this.tapKey,
    required this.onTap,
    required this.child,
  });

  final Key? tapKey;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      key: tapKey,
      onTap: onTap,
      // The button is painted over any ink: none is asked for.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      child: SizedBox.square(
        dimension: HomeIslandLook.touch,
        child: Padding(
          padding: const EdgeInsets.all(HomeIslandLook.slop),
          child: HomeTopSurface(child: Center(child: child)),
        ),
      ),
    ),
  );
}

/// T18 (APPROVED-driver-home.png): two thin lines with round ends, the
/// lower one shorter (rider style).
class HomeMenuIcon extends StatelessWidget {
  const HomeMenuIcon({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey<String>('home-menu-icon'),
    size: const Size.square(18 * HomeIslandLook._grown),
    painter: _MenuPainter(HomeIslandLook.topIconsOf(context)),
  );
}

class _MenuPainter extends CustomPainter {
  const _MenuPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = colour
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    // Drawn on 18 pt, scaled to the icon's size.
    canvas.scale(size.width / 18);
    canvas.drawLine(const Offset(2.6, 6.6), const Offset(15.4, 6.6), line);
    canvas.drawLine(const Offset(2.6, 11.4), const Offset(11.6, 11.4), line);
  }

  @override
  bool shouldRepaint(_MenuPainter oldDelegate) => oldDelegate.colour != colour;
}

/// T18 (APPROVED-driver-home.png): a thin magnifier, the menu's ink.
class HomeSearchIcon extends StatelessWidget {
  const HomeSearchIcon({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey<String>('home-search-icon'),
    size: const Size.square(18 * HomeIslandLook._grown),
    painter: _SearchPainter(HomeIslandLook.topIconsOf(context)),
  );
}

class _SearchPainter extends CustomPainter {
  const _SearchPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.scale(size.width / 18);
    canvas.drawCircle(const Offset(8.2, 8.2), 5.6, line);
    canvas.drawLine(const Offset(12.4, 12.4), const Offset(15.6, 15.6), line);
  }

  @override
  bool shouldRepaint(_SearchPainter oldDelegate) =>
      oldDelegate.colour != colour;
}

/// Changes the island's words with a short, soft fade. Every face is laid
/// out at its island's final [width], so nothing moves while it glides.
class HomeFaceSwitcher extends StatelessWidget {
  const HomeFaceSwitcher({super.key, required this.width, required this.child});

  final double width;

  /// Give each face its own key; a new key plays the change.
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 380),
    // The old words are gone before the new ones show.
    reverseDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140),
    switchInCurve: const Interval(0.37, 1, curve: Curves.easeOut),
    child: OverflowBox(
      key: ValueKey<Key?>(child.key),
      minWidth: 0,
      maxWidth: math.max(0, width - 2 * HomeIslandLook.ends),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: child,
      ),
    ),
  );
}

/// A message on the island: the owner's icon and a few words, centred; a
/// small arrow when tapping does something.
class HomeMessageFace extends StatefulWidget {
  const HomeMessageFace({
    super.key,
    required this.title,
    required this.picture,
    required this.islandWidth,
    this.tappable = false,
  });

  final String title;
  final String picture;

  /// The island's final width.
  final double islandWidth;

  /// Shows a small arrow: tapping the island acts on the message.
  final bool tappable;

  static const double _arrow = 18 * HomeIslandLook._grown;

  static double _around(bool tappable) =>
      HomeIslandLook.icon + HomeIslandLook.gap + (tappable ? _arrow : 0);

  /// Width the face needs: icon, gap, words and arrow.
  static double widthFor(
    BuildContext context,
    String title, {
    bool tappable = false,
  }) =>
      _around(tappable) +
      HomeIslandLook.widthOf(
        context,
        TextSpan(text: title, style: HomeIslandLook.wordsOf(context)),
      );

  @override
  State<HomeMessageFace> createState() => _HomeMessageFaceState();
}

class _HomeMessageFaceState extends State<HomeMessageFace>
    with SingleTickerProviderStateMixin {
  /// The words are written in from left to right while the island resizes.
  late final AnimationController _write = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _write.value = 1;
    } else if (_write.value == 0 && !_write.isAnimating) {
      _write.forward();
    }
  }

  @override
  void dispose() {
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
  Widget build(BuildContext context) => Center(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HomeIslandPicture(widget.picture),
        const SizedBox(width: HomeIslandLook.gap),
        Flexible(
          child: _written(
            _MessageWords(
              widget.title,
              room:
                  widget.islandWidth -
                  2 * HomeIslandLook.ends -
                  HomeMessageFace._around(widget.tappable),
            ),
          ),
        ),
        if (widget.tappable)
          Icon(
            Icons.chevron_right_rounded,
            size: HomeMessageFace._arrow,
            color: HomeIslandLook.greyOf(context),
          ),
      ],
    ),
  );
}

/// The words of a message, always whole: one line at the normal size, then
/// a little smaller, then two lines, at the largest size that fits [room].
class _MessageWords extends StatelessWidget {
  const _MessageWords(this.text, {required this.room});

  final String text;
  final double room;

  /// One line never gets smaller than this while two lines can do better.
  static const double _oneLine = 12 * 1.1;
  static const double _twoLines = 12 * HomeIslandLook._grown;
  static const double _smallest = 7;

  (int, TextStyle) _fit(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    bool fits(TextStyle style, int lines) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: Directionality.of(context),
        maxLines: lines,
      )..layout(maxWidth: math.max(0, room));
      final ok =
          !painter.didExceedMaxLines &&
          painter.height <= HomeIslandLook.height - 2;
      painter.dispose();
      return ok;
    }

    final words = HomeIslandLook.wordsOf(context);
    final normal = MediaQuery.textScalerOf(context).scale(words.fontSize!);
    for (var size = normal; size >= _oneLine; size -= 0.5) {
      final style = words.copyWith(fontSize: size);
      if (fits(style, 1)) return (1, style);
    }
    var two = words.copyWith(fontSize: _twoLines, height: 1.15);
    for (var size = _twoLines; size >= _smallest; size -= 0.5) {
      two = two.copyWith(fontSize: size);
      if (fits(two, 2)) break;
    }
    return (2, two);
  }

  @override
  Widget build(BuildContext context) {
    final (lines, style) = _fit(context);
    return Tooltip(
      message: text,
      child: Text(
        text,
        textAlign: TextAlign.center,
        // The size already follows the system's text size.
        textScaler: TextScaler.noScaling,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}
