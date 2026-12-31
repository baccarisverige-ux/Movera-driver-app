import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/home/components/home_bar_icons.dart';
import 'package:movera/presentation/driver/home/components/radar_edge_dash.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/widgets/movera_radar_orb.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// Collapsed / expanded bottom-sheet navigation chrome for driver home.
class DriverSheetNav {
  DriverSheetNav._();

  /// The white ring behind the radar over the open sheet.
  static const double radarRing = 101;

  /// The bottom bar's icons (owner 26 Dec), his own drawings.
  static const double dockIcon = 32.2;

  static Widget _dockPicture(String asset) => Image.asset(
    asset,
    width: dockIcon,
    height: dockIcon,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );

  /// T18 (owner approved 27 Dec, APPROVED-driver-home.png): a flat white
  /// bar, no curve. Left the two arrows (Ride preferences), right the
  /// keypad (the quick pages); the blue button stands half over its middle
  /// in its own layer. The route, card, chat and calendar icons left the
  /// bar; their pages stay where they were.
  static Widget collapsedDock({
    required BuildContext context,
    required GlobalKey<ScaffoldState> scaffoldKey,
    required bool hasScheduledRideOffers,
    required AnimationController goOnlinePulseController,
    required VoidCallback onOpenScheduledRides,
    required VoidCallback onOpenQuickPages,
    // Once the open sheet sits above the dock: a soft shadow over its edge.
    double openOpacity = 0,
  }) {
    final open = openOpacity.clamp(0.0, 1.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ColoredBox(
          key: const ValueKey<String>('home-flat-bar'),
          color: MoveraTokens.of(context).surfaceRaised,
          child: Stack(
            children: [
              _barAction(
                key: 'home-bar-preferences',
                left: true,
                tooltip: tr.ridePreferences,
                onTap: () => _openRidePreferences(context),
                child: const HomeArrowsIcon(),
              ),
              _barAction(
                key: 'home-bar-quick-pages',
                left: false,
                // The Menu's rows; read out, not a second "Menu" tooltip
                // beside the top Menu button.
                tooltip: tr.menu,
                showTooltip: false,
                onTap: onOpenQuickPages,
                child: const HomeKeypadIcon(),
              ),
            ],
          ),
        ),
        if (open > 0)
          Positioned(
            left: 0,
            right: 0,
            top: -15,
            height: 15,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey<String>('dock-open-shadow'),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0x00283750),
                      const Color(0xFF283750).withValues(alpha: 0.13 * open),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// One of the bar's two icons: its middle [HomeBarLook.side] from the
  /// screen's side and 38 pt under the bar's top edge; a 48 pt touch.
  static Widget _barAction({
    required String key,
    required bool left,
    required String tooltip,
    bool showTooltip = true,
    required VoidCallback onTap,
    required Widget child,
  }) {
    const touch = 48.0;
    final button = Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey<String>(key),
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Center(child: child),
      ),
    );
    return Positioned(
      left: left ? HomeBarLook.side - touch / 2 : null,
      right: left ? null : HomeBarLook.side - touch / 2,
      top: 38 - touch / 2,
      width: touch,
      height: touch,
      child: showTooltip
          ? Tooltip(message: tooltip, child: button)
          : Semantics(button: true, label: tooltip, child: button),
    );
  }

  static Widget sheetQuickActionsBar({
    required BuildContext context,
    required GlobalKey<ScaffoldState> scaffoldKey,
    required bool hasScheduledRideOffers,
    required AnimationController goOnlinePulseController,
    required VoidCallback onOpenScheduledRides,
  }) {
    return Container(
      height: MediaQuery.paddingOf(context).bottom + 66,
      padding: EdgeInsets.fromLTRB(
        18,
        4,
        18,
        MediaQuery.paddingOf(context).bottom + 5,
      ),
      decoration: BoxDecoration(color: MoveraTokens.of(context).surfaceRaised),
      child: Row(
        children: [
          _sheetQuickAction(
            asset: AppAssets.navMenuBranch,
            tooltip: tr.ridePreferences,
            onTap: () => _openRidePreferences(context),
          ),
          _sheetQuickAction(
            asset: AppAssets.navCreditCard,
            tooltip: tr.wallet,
            onTap: () {
              pushSingle(
                context,
                MaterialPageRoute(builder: (_) => walletScreen()),
              );
            },
          ),
          _sheetQuickAction(
            asset: AppAssets.navMessagesSquare,
            tooltip: tr.inbox,
            onTap: () {
              pushSingle(
                context,
                MaterialPageRoute(builder: (_) => supportScreen()),
              );
            },
          ),
          AnimatedBuilder(
            animation: goOnlinePulseController,
            builder: (context, child) {
              return _sheetQuickAction(
                customIcon: _ScheduledRideIcon(
                  pulse: goOnlinePulseController.value,
                  animateClock: hasScheduledRideOffers,
                ),
                tooltip: tr.scheduled,
                onTap: onOpenScheduledRides,
                pulse: goOnlinePulseController.value,
                animateAlertIndicator: false,
              );
            },
          ),
        ],
      ),
    );
  }

  /// The sheet's edge towards the map, over [collapsedDock] in every state:
  /// one thin light line with a soft shadow upwards, and the light that
  /// moves along it while online. Its own layer, as the sheet's box cuts
  /// off what stands above it.
  static Widget sheetEdge({
    required bool isOnline,
    required double notchDepth,
    required double opacity,
  }) => IgnorePointer(
    child: Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          RadarSheetOutline(notchDepth: notchDepth),
          if (isOnline)
            // R15: grey with or without offers.
            RadarEdgeDash(
              notchDepth: notchDepth,
              color: MoveraRadarOrb.offerAccent,
            ),
        ],
      ),
    ),
  );

  static void _openRidePreferences(BuildContext context) {
    pushSingle(
      context,
      MaterialPageRoute<void>(builder: (_) => const Preferences()),
    );
  }

  static Widget _sheetQuickAction({
    String? asset,
    Widget? customIcon,
    required String tooltip,
    required VoidCallback onTap,
    bool hasAlert = false,
    double pulse = 0,
    bool animateAlertIndicator = true,
  }) {
    final alertStrength = hasAlert
        ? (animateAlertIndicator ? (0.55 + (pulse * 0.45)) : 1.0)
        : 0.0;
    return Expanded(
      child: Builder(
        builder: (context) {
          final k = MoveraTokens.of(context);
          final iconColor = hasAlert ? k.alertIcon : k.iconStrong;
          return Tooltip(
            message: tooltip,
            child: Center(
              child: Material(
                color: customIcon != null
                    ? Colors.transparent
                    : hasAlert
                    ? k.alertPill
                    : k.pill,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  splashColor: const Color(0xFF2FBE7B).withValues(alpha: 0.12),
                  child: SizedBox(
                    height: 43,
                    width: 43,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        customIcon ??
                            SvgPicture.asset(
                              asset!,
                              width: 22,
                              height: 22,
                              colorFilter: ColorFilter.mode(
                                iconColor,
                                BlendMode.srcIn,
                              ),
                            ),
                        if (hasAlert)
                          Positioned(
                            top: 5,
                            right: 5,
                            child: Opacity(
                              opacity: alertStrength,
                              child: Container(
                                height: 7,
                                width: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF2FBE7B),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ScheduledRideIcon extends StatelessWidget {
  const _ScheduledRideIcon({required this.pulse, required this.animateClock});

  final double pulse;
  final bool animateClock;

  @override
  Widget build(BuildContext context) {
    final motionAllowed = !MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = animateClock && motionAllowed;
    final rawPhase = pulse <= 0.5 ? pulse * 2 : (1 - pulse) * 2;
    final phase = Curves.easeInOutCubic.transform(
      rawPhase.clamp(0.0, 1.0).toDouble(),
    );
    // New reservations: the whole calendar breathes gently. Still when
    // there is nothing new or the platform asks for reduced motion.
    final scale = shouldAnimate ? 1 + (0.045 * phase) : 1.0;

    return SizedBox(
      width: DriverSheetNav.dockIcon + 3,
      height: DriverSheetNav.dockIcon + 3,
      child: Transform.scale(
        scale: scale,
        child: Stack(
          alignment: Alignment.center,
          children: [
            DriverSheetNav._dockPicture(AppAssets.homeDockCalendar),
            // New reservations: the green dot.
            if (animateClock)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  key: const ValueKey<String>('dock-scheduled-alert'),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFF04D361),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: MoveraTokens.of(context).surfaceRaised,
                      width: 1.5,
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

/// Public copy of the radar sheet clipper so nav chrome can share the path.
class RadarSheetClipper extends CustomClipper<Path> {
  final double notchDepth;

  /// The top corners; straight on Home (owner 26 Dec).
  final double cornerRadius;

  const RadarSheetClipper({required this.notchDepth, this.cornerRadius = 0});

  @override
  Path getClip(Size size) {
    final radius = cornerRadius.clamp(0.0, size.width / 2).toDouble();
    return radarSheetTopEdge(
        size,
        notchDepth: notchDepth,
        cornerRadius: radius,
        includeCorners: true,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..lineTo(0, radius)
      ..close();
  }

  @override
  bool shouldReclip(covariant RadarSheetClipper oldClipper) {
    return oldClipper.notchDepth != notchDepth ||
        oldClipper.cornerRadius != cornerRadius;
  }
}
