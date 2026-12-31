import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';

/// What the head of the ride sheet says.
@immutable
class RideSheetHeadline {
  const RideSheetHeadline({
    required this.time,
    required this.way,
    required this.paidInCash,
    required this.name,
  });

  /// The arrival time, or the waiting clock.
  final String time;

  /// "6 min", "2.4 km"; "Waiting time" while waiting.
  final List<String> way;
  final bool paidInCash;

  /// Who is driven: only on the small sheet.
  final String name;
}

/// The white head: the time in the middle, a round button on both sides.
/// [open]: 0 on the small sheet, 1 on the open one.
class RideSheetHead extends StatelessWidget {
  const RideSheetHead({
    super.key,
    required this.open,
    required this.sizes,
    required this.line,
    required this.onTap,
    required this.onSearch,
    required this.onMenu,
    required this.onSettings,
  });

  final double open;
  final RideSheetSizes sizes;
  final RideSheetHeadline line;

  /// Opens the small sheet, lowers the open one.
  final VoidCallback onTap;
  final VoidCallback onSearch, onMenu, onSettings;

  static TextStyle _time(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).rideInk,
    fontSize: 29,
    fontWeight: FontWeight.w700,
    height: 36 / 29,
    letterSpacing: -.3,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static TextStyle _way(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).rideInk,
    fontSize: 18,
    fontWeight: FontWeight.w500,
    height: 25 / 18,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static TextStyle _name(BuildContext context) => TextStyle(
    color: MoveraTokens.of(context).rideInk,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 24 / 18,
    letterSpacing: -.2,
  );

  @override
  Widget build(BuildContext context) {
    final k = sizes.textScale;
    final down = open < .5;
    // The name leaves first: the grey part comes over its place.
    final nameShown = (1 - 2.4 * open).clamp(0.0, 1.0);
    Widget row(double top, double height, Widget child) => Positioned(
      left: 72,
      right: 72,
      top: top,
      height: height,
      child: Center(
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: RideSheetSizes.scalerOf(context)),
      child: SizedBox(
        height: lerpDouble(20 + 84 * k, sizes.head, open),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: 10,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  key: const ValueKey<String>('ride-sheet-grip'),
                  width: 56,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MoveraTokens.of(context).rideGrip,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            row(
              lerpDouble(20, 28, open)!,
              36 * k,
              ExcludeSemantics(
                child: Text(
                  line.time,
                  key: const ValueKey<String>('ride-sheet-time'),
                  style: _time(context),
                ),
              ),
            ),
            row(
              lerpDouble(20 + 34 * k, 27 + 37 * k, open)!,
              25 * k,
              ExcludeSemantics(child: _wayRow(context)),
            ),
            if (nameShown > 0)
              row(
                20 + 60 * k,
                24 * k,
                ExcludeSemantics(
                  child: Opacity(
                    opacity: nameShown,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: Text(
                        line.name,
                        key: const ValueKey<String>('ride-sheet-name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _name(context),
                      ),
                    ),
                  ),
                ),
              ),
            // Over the words, so that a touch on them counts too.
            Positioned.fill(
              left: 72,
              right: 72,
              child: Semantics(
                button: true,
                label: [
                  line.time,
                  ...line.way,
                  if (line.paidInCash) tr.cash else tr.rideSheetPaidInApp,
                  line.name,
                  tr.tripDetails,
                ].join(', '),
                excludeSemantics: true,
                onTap: onTap,
                child: GestureDetector(
                  key: const ValueKey<String>('ride-sheet-head'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                ),
              ),
            ),
            PositionedDirectional(
              start: 16,
              top: 24,
              child: down
                  ? RideRoundButton(
                      key: const ValueKey<String>('ride-sheet-search'),
                      tooltip: tr.destination,
                      onTap: onSearch,
                      child: RideSheet.picture(AppAssets.homeSearch, 21),
                    )
                  : RideRoundButton(
                      key: const ValueKey<String>('ride-sheet-menu'),
                      tooltip: tr.menu,
                      onTap: onMenu,
                      child: RideMenuLines(
                        color: MoveraTokens.of(context).rideIcon,
                      ),
                    ),
            ),
            PositionedDirectional(
              end: 16,
              top: 24,
              child: RideRoundButton(
                key: const ValueKey<String>('ride-sheet-settings'),
                tooltip: tr.tripSettings,
                onTap: onSettings,
                child: SvgPicture.asset(
                  AppAssets.navMenuBranch,
                  width: 22,
                  height: 22,
                  colorFilter: ColorFilter.mode(
                    MoveraTokens.of(context).rideIcon,
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _wayRow(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, part) in line.way.indexed) ...[
        if (i > 0) const _Dot(),
        Text(part, style: _way(context)),
      ],
      const _Dot(),
      SizedBox(
        height: 25,
        child: RideSheet.picture(
          line.paidInCash ? RideSheet.cash : RideSheet.paidInApp,
          25,
        ),
      ),
    ],
  );
}

/// The lower edge of the head, over the content that slides under it: a thin
/// line and a soft shadow. Nothing while the content stands at its top. The
/// white card and the white head are never one shape.
class RideHeadEdge extends StatelessWidget {
  const RideHeadEdge({super.key, required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ListenableBuilder(
      listenable: scroll,
      builder: (context, edge) {
        final under = scroll.hasClients ? scroll.offset : 0.0;
        return Opacity(opacity: (under / 6).clamp(0.0, 1.0), child: edge);
      },
      child: Column(
        key: ValueKey<String>('ride-sheet-head-edge'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 1,
            child: ColoredBox(color: MoveraTokens.of(context).rideEdge),
          ),
          SizedBox(
            height: 12,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.fromRGBO(18, 22, 34, .12),
                    Color.fromRGBO(18, 22, 34, .06),
                    Color.fromRGBO(18, 22, 34, .02),
                    Color.fromRGBO(18, 22, 34, 0),
                  ],
                  stops: [0, .35, .7, 1],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
    width: 5,
    height: 5,
    margin: const EdgeInsets.symmetric(horizontal: 11),
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).rideDot,
      shape: BoxShape.circle,
    ),
  );
}

/// A round light grey button of the sheet, 48 in the head and 52 on the
/// white card.
class RideRoundButton extends StatelessWidget {
  const RideRoundButton({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.size = 48,
    this.color,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final double size;

  /// Null: the mode's MoveraTokens.greyButton.
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      child: Material(
        color: color ?? MoveraTokens.of(context).greyButton,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

/// The three lines of a menu button.
class RideMenuLines extends StatelessWidget {
  const RideMenuLines({super.key, required this.color, this.size = 20});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _MenuLines(color)),
  );
}

class _MenuLines extends CustomPainter {
  const _MenuLines(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 18;
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.9 * k
      ..strokeCap = StrokeCap.round;
    for (final y in const [4.4, 9.0, 13.6]) {
      canvas.drawLine(Offset(2.6 * k, y * k), Offset(15.4 * k, y * k), pen);
    }
  }

  @override
  bool shouldRepaint(_MenuLines old) => old.color != color;
}
