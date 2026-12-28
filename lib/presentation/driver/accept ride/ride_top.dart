import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/core/island/trip_island_controller.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/presentation/driver/accept%20ride/island_icons.dart';
import 'package:movera/presentation/driver/accept%20ride/island_waiting_motion.dart';
import 'package:movera/presentation/driver/accept%20ride/navigation_instruction_banner.dart';

/// Owner 2026-12-23 (decision 318), only on the driver's ride: the top of
/// the screen is one straight black part, with the road in it. A message
/// opens a small dark grey space under it.
abstract final class RideTop {
  static const black = Color(0xFF000000);
  static const grey = Color(0xFF3A3E45);

  /// The black under the status bar (157 in all on a 402 x 874 phone).
  static const blackHeight = 97.0;

  /// The grey space with one line of text.
  static const greyHeight = 40.0;

  /// Where the black ends.
  static double blackBottom(BuildContext context) =>
      MediaQuery.paddingOf(context).top + blackHeight;

  static const _shadow = [
    BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3)),
  ];
}

/// The pictures of the ride top. Each is one file in this folder: a new
/// drawing replaces its file, nothing else.
abstract final class RideTopIcons {
  static const folder = 'assets/icons/ride_top';

  /// Arriving at (and standing at) the point: a picture of its own for the
  /// pickup, a stop and the drop-off.
  static String arrived(ArrivalPointKind? point) => switch (point) {
    ArrivalPointKind.stop => 'arrived_stop',
    ArrivalPointKind.destination => 'arrived_dropoff',
    ArrivalPointKind.pickup || null => 'arrived_pickup',
  };

  static String onTheWay(ArrivalPointKind? point) => switch (point) {
    ArrivalPointKind.stop => 'to_stop',
    ArrivalPointKind.destination => 'to_dropoff',
    ArrivalPointKind.pickup || null => 'to_pickup',
  };

  static String fault(String text) {
    if (text == NavigationRouteStatus.updating.text ||
        text == NavigationRouteStatus.recalculating.text) {
      return 'rerouting';
    }
    if (text == NavigationRouteStatus.unavailableRetry.text ||
        text == NavigationRouteStatus.unavailableCheckLocation.text) {
      return 'warning';
    }
    return TripIslandController.isLocationFault(text) ||
            text == tr.stopLocationUnavailable
        ? 'no_location'
        : 'warning';
  }

  static String news(TripNews news) => switch (news) {
    TripNews.tooEarly => 'too_early',
    TripNews.waiting => 'waiting',
    TripNews.paidWaiting => 'paid_waiting',
    TripNews.waitingAtStop => 'waiting_stop',
    TripNews.noShow => 'no_show',
    TripNews.tripStarted => 'trip_started',
    TripNews.arrivalTime => 'arrival_time',
    TripNews.traffic => 'traffic',
    TripNews.toll => 'toll',
    TripNews.nextStop => 'to_stop',
    TripNews.pickupLeft => 'pickup_left',
    TripNews.pickupRight => 'pickup_right',
    TripNews.bags => 'bags',
    TripNews.done => 'ok',
    TripNews.locationBack => 'location_back',
    TripNews.pickupMoved => 'pickup_moved',
    TripNews.routeAccepted => 'route_accepted',
    TripNews.routeChanged => 'route_changed',
    TripNews.routeRefused => 'route_refused',
    TripNews.unanswered => 'warning',
    TripNews.cash => 'cash',
    TripNews.paid => 'card_paid',
    TripNews.nextTrip => 'next_trip',
  };

  /// The next maneuver; null where only the road goes on ([onTheWay]).
  static String? maneuver(NavigationBannerSymbol symbol) => switch (symbol) {
    NavigationBannerSymbol.left => 'turn_left',
    NavigationBannerSymbol.right => 'turn_right',
    NavigationBannerSymbol.slightLeft => 'slight_left',
    NavigationBannerSymbol.slightRight => 'slight_right',
    NavigationBannerSymbol.sharpLeft => 'sharp_left',
    NavigationBannerSymbol.sharpRight => 'sharp_right',
    NavigationBannerSymbol.straight ||
    NavigationBannerSymbol.depart => 'straight',
    NavigationBannerSymbol.uTurn ||
    NavigationBannerSymbol.uTurnLeft => 'u_turn_left',
    NavigationBannerSymbol.uTurnRight => 'u_turn_right',
    NavigationBannerSymbol.keepLeft ||
    NavigationBannerSymbol.forkLeft => 'keep_left',
    NavigationBannerSymbol.keepRight ||
    NavigationBannerSymbol.forkRight => 'keep_right',
    NavigationBannerSymbol.exitLeft ||
    NavigationBannerSymbol.onRampLeft => 'exit_left',
    NavigationBannerSymbol.exit ||
    NavigationBannerSymbol.exitRight ||
    NavigationBannerSymbol.onRampRight => 'exit_right',
    NavigationBannerSymbol.merge ||
    NavigationBannerSymbol.mergeLeft ||
    NavigationBannerSymbol.mergeRight => 'merge',
    NavigationBannerSymbol.toll => 'toll',
    NavigationBannerSymbol.tunnel => 'tunnel',
    NavigationBannerSymbol.roundabout ||
    NavigationBannerSymbol.roundaboutUTurn ||
    NavigationBannerSymbol.roundaboutClockwise => 'roundabout_straight',
    NavigationBannerSymbol.arrive ||
    NavigationBannerSymbol.arriveLeft ||
    NavigationBannerSymbol.arriveRight => null,
  };

  /// The roundabout with its real exit; mirrored where it is driven
  /// clockwise (countries that drive on the left).
  static (String, {bool mirrored}) roundabout(
    NavigationBanner banner,
    String? exit,
  ) {
    final clockwise =
        banner.symbol == NavigationBannerSymbol.roundaboutClockwise;
    var degrees =
        banner.symbol == NavigationBannerSymbol.roundaboutUTurn &&
            banner.exitAngleDegrees == null
        ? 250.0
        : RoundaboutCuePainter.degreesFor(
            exitAngle: banner.exitAngleDegrees,
            exitNumber: exit,
          );
    if (clockwise) degrees = (180 - degrees) % 360;
    final name = switch (degrees) {
      < 22.5 || >= 300 => 'right',
      < 67.5 => 'slight_right',
      < 112.5 => 'straight',
      < 157.5 => 'slight_left',
      < 225 => 'left',
      _ => 'u_turn',
    };
    return ('roundabout_$name', mirrored: clockwise);
  }

  static Widget image(String name, double size, {bool mirrored = false}) =>
      Transform.flip(
        flipX: mirrored,
        child: Image.asset(
          '$folder/$name.png',
          key: ValueKey<String>('ride-top-icon-$name'),
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
      );
}

/// Lines and letter size that keep [text] whole in [room]: as large as
/// possible, never drawn under 40 % of its normal size.
(int, double) _whole(
  BuildContext context,
  String text,
  TextStyle style,
  Size room, {
  required TextScaler scaler,
  int maxLines = 2,
}) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: scaler,
    textAlign: TextAlign.center,
    locale: Localizations.maybeLocaleOf(context),
  );
  final own = DefaultTextStyle.of(context).style.merge(style);
  final full = style.fontSize!;
  final least = full * .4 / math.max(1, scaler.scale(full) / full);
  try {
    for (var size = full; size >= least; size -= full * .02) {
      for (var lines = 1; lines <= maxLines; lines++) {
        painter
          ..maxLines = lines
          ..text = TextSpan(
            text: text,
            style: own.copyWith(fontSize: size),
          )
          ..layout(maxWidth: math.max(0, room.width));
        if (!painter.didExceedMaxLines &&
            painter.height <= room.height &&
            painter.minIntrinsicWidth <= room.width) {
          return (lines, size);
        }
      }
    }
    return (1, least);
  } finally {
    painter.dispose();
  }
}

/// The black part. It is only looked at: a touch does nothing, and does
/// not reach the map under it.
class RideTopBlack extends StatelessWidget {
  const RideTopBlack({super.key, required this.child});

  /// The road ([RideTopRoad]) or the ride check's pill.
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    child: Container(
      key: const ValueKey<String>('ride-top-black'),
      width: double.infinity,
      height: RideTop.blackBottom(context),
      decoration: const BoxDecoration(
        color: RideTop.black,
        boxShadow: RideTop._shadow,
      ),
      child: child,
    ),
  );
}

/// The road in the black part: a picture, and big white words in the
/// middle with a small line above and under them.
class RideTopRoad extends StatelessWidget {
  const RideTopRoad({
    super.key,
    required this.icon,
    this.above = '',
    required this.title,
    this.under = '',
    this.shields = const <RoadShield>[],
    this.cue = '',
    this.progress,
  });

  final Widget icon;
  final String above, title, under;
  final List<RoadShield> shields;

  /// Only read out: what the picture says, and the way left ("8 min") with
  /// its percent.
  final String cue;
  final (String, String)? progress;

  static const _titleStyle = TextStyle(
    color: Colors.white,
    fontWeight: FontWeight.w700,
    height: 1.23,
    letterSpacing: -.4,
  );
  static const _aboveStyle = TextStyle(
    color: Color(0xFFC3C9D0),
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 19 / 15,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const _underStyle = TextStyle(
    color: Color(0xFF9AA1AA),
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 18 / 13.5,
    letterSpacing: 0,
  );

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    value: progress?.$2,
    label: [
      if (cue.isNotEmpty && !title.contains(cue)) cue,
      if (above.isNotEmpty) above,
      title,
      for (final shield in shields) shield.label,
      if (under.isNotEmpty) under,
      if (progress case (final left, _)) ...[left, tr.routeProgress],
    ].join(', '),
    excludeSemantics: true,
    child: Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 22, end: 12),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 8),
              Expanded(child: LayoutBuilder(builder: _words)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _words(BuildContext context, BoxConstraints box) {
    final scaler = MediaQuery.textScalerOf(context);
    // The black keeps its height: the small lines grow up to 1.3, the big
    // one takes the room that is left.
    final small = scaler.clamp(maxScaleFactor: 1.3);
    Widget line(String text, TextStyle style, {Key? key}) {
      final (_, size) = _whole(
        context,
        text,
        style,
        Size(box.maxWidth, double.infinity),
        scaler: small,
        maxLines: 1,
      );
      return Text(
        text,
        key: key,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        textScaler: small,
        // A very long line is cut at its end, still well readable.
        style: style.copyWith(fontSize: math.max(size, style.fontSize! * .8)),
      );
    }

    final hasUnder = under.isNotEmpty || shields.isNotEmpty;
    final room =
        box.maxHeight -
        6 -
        (above.isEmpty ? 0 : small.scale(15) * 19 / 15) -
        (hasUnder ? small.scale(13.5) * 18 / 13.5 : 0);
    final style = _titleStyle.copyWith(
      fontSize: switch (title.length) {
        > 24 => 18,
        > 17 => 22,
        _ => 26,
      },
    );
    final (lines, size) = _whole(
      context,
      title,
      style,
      Size(box.maxWidth, room),
      scaler: scaler,
      maxLines: 3,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (above.isNotEmpty)
          line(
            above,
            _aboveStyle,
            key: const ValueKey<String>('ride-top-above'),
          ),
        Text(
          title,
          key: const ValueKey<String>('ride-top-title'),
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: style.copyWith(fontSize: size),
        ),
        if (shields.isNotEmpty)
          Text.rich(
            TextSpan(
              children: [
                for (final shield in shields)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: RoadShieldChip(shield),
                  ),
                TextSpan(text: under),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            textScaler: small,
            style: _underStyle,
          )
        else if (under.isNotEmpty)
          line(
            under,
            _underStyle,
            key: const ValueKey<String>('ride-top-under'),
          ),
      ],
    );
  }
}

/// What the grey space says.
@immutable
class RideTopMessage {
  const RideTopMessage(this.text, this.news, {this.waiting = false})
    : clock = null,
      lanes = const [],
      laneModifier = '';

  /// The waiting clock.
  const RideTopMessage.clock(this.text, String this.clock, this.news)
    : waiting = true,
      lanes = const [],
      laneModifier = '';

  const RideTopMessage.lanes(this.lanes, this.laneModifier)
    : text = '',
      waiting = false,
      clock = null,
      news = TripNews.done;

  final String text;

  /// Said while waiting: the clock, or who is waited for.
  final bool waiting;
  final String? clock;
  final TripNews news;
  final List<RouteLane> lanes;
  final String laneModifier;

  String get _identity => lanes.isNotEmpty
      ? 'lanes'
      : clock != null
      ? 'clock-${news.name}'
      : '${news.name}-$text';
}

/// The grey space under the black. [onClock]: a touch on the waiting clock.
class RideTopGrey extends StatelessWidget {
  const RideTopGrey({super.key, required this.message, required this.onClock});

  final RideTopMessage message;
  final VoidCallback onClock;

  static const _text = TextStyle(
    color: Colors.white,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final reduced = MediaQuery.disableAnimationsOf(context);
      final scaler = MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: 1.5);
      final m = message;
      var height = RideTop.greyHeight;
      Widget content;
      if (m.lanes.isNotEmpty) {
        content = Semantics(
          label: RouteLane.hint(m.lanes),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: LaneGuidanceRow(lanes: m.lanes, modifier: m.laneModifier),
          ),
        );
      } else if (m.clock case final clock?) {
        content = Semantics(
          button: true,
          label: '${m.text}, $clock',
          onTap: onClock,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey<String>('island-waiting-timer'),
            behavior: HitTestBehavior.opaque,
            onTap: onClock,
            child: SizedBox.expand(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: scaler),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _icon(m.news),
                      const SizedBox(width: 9),
                      Text(m.text, style: _text),
                      const SizedBox(width: 9),
                      IslandRollingClock(
                        text: clock,
                        style: _text.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      } else {
        final width = box.maxWidth - 24 - 34;
        final large = scaler.scale(10) > 10;
        final (lines, size) = _whole(
          context,
          m.text,
          _text,
          Size(width, scaler.scale(18) * (large ? 3 : 2) + .5),
          scaler: scaler,
          maxLines: large ? 3 : 2,
        );
        if (lines > 1 || large) {
          height = math.max(height, scaler.scale(size) * 1.2 * lines + 16);
        }
        content = Semantics(
          key: m.waiting ? const ValueKey<String>('island-waiting-name') : null,
          // The waiting line comes back all the time: not read out again.
          liveRegion: !m.waiting,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _icon(m.news),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  m.text,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textScaler: scaler,
                  style: _text.copyWith(fontSize: size),
                ),
              ),
            ],
          ),
        );
      }
      return Listener(
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          key: const ValueKey<String>('ride-top-grey'),
          duration: reduced ? Duration.zero : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          height: height,
          clipBehavior: Clip.hardEdge,
          decoration: const BoxDecoration(color: RideTop.grey),
          child: AnimatedSwitcher(
            duration: reduced
                ? Duration.zero
                : const Duration(milliseconds: 250),
            // One after the other: the old words are gone before the new
            // ones come, so two texts are never readable at once.
            switchInCurve: const Interval(.5, 1),
            switchOutCurve: const Interval(.5, 1),
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [
                for (final old in previous)
                  IgnorePointer(child: ExcludeSemantics(child: old)),
                ?current,
              ],
            ),
            child: Padding(
              key: ValueKey<String>('ride-top-message-${m._identity}'),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(child: content),
            ),
          ),
        ),
      );
    },
  );

  static Widget _icon(TripNews news) =>
      RideTopIcons.image(RideTopIcons.news(news), 25);
}
