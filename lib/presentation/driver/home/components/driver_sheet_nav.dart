import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/home/components/radar_edge_dash.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/widgets/movera_radar_orb.dart';

/// Collapsed / expanded bottom-sheet navigation chrome for driver home.
class DriverSheetNav {
  DriverSheetNav._();

  /// The white ring behind the radar over the open sheet.
  static const double radarRing = 101;

  static Widget collapsedDock({
    required BuildContext context,
    required GlobalKey<ScaffoldState> scaffoldKey,
    required bool isOnline,
    required bool hasRideOffers,
    required bool hasScheduledRideOffers,
    required AnimationController goOnlinePulseController,
    required VoidCallback onOpenScheduledRides,
    double notchDepth = 58,
    double elevation = 8,
    // Outline and online dash along the notch; they fade as the sheet
    // opens over the dock.
    double edgeOpacity = 1,
    // Once the open sheet sits above the dock: a soft shadow over its edge
    // and the white ring that joins the radar to it.
    double openOpacity = 0,
    // A plain contour in this colour instead of the grey outline and the
    // online dash, e.g. black while a reservation sits on the dock.
    Color? contourColor,
    // Its width.
    double contourWidth = 1,
  }) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final open = openOpacity.clamp(0.0, 1.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        PhysicalShape(
          clipper: RadarSheetClipper(
            notchWidth: 126,
            notchDepth: notchDepth,
            // A straight edge under the open sheet's grey body.
            cornerRadius: 24 * (1 - open),
          ),
          color: Colors.white,
          elevation: elevation,
          shadowColor: const Color(0x3311181C),
          clipBehavior: Clip.antiAlias,
          child: ColoredBox(
            color: Colors.white,
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    10,
                    15,
                    10,
                    safeBottom > 0 ? safeBottom + 4 : 9,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            _dockAction(
                              asset: AppAssets.homeGreyMenu,
                              tooltip: tr.ridePreferences,
                              onTap: () => _openRidePreferences(context),
                            ),
                            _dockAction(
                              asset: AppAssets.homeBoldCard,
                              tooltip: tr.wallet,
                              onTap: () {
                                pushSingle(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => walletScreen(),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 126),
                      Expanded(
                        child: Row(
                          children: [
                            _dockAction(
                              asset: AppAssets.homeBoldChat,
                              tooltip: tr.inbox,
                              onTap: () {
                                pushSingle(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => supportScreen(),
                                  ),
                                );
                              },
                            ),
                            AnimatedBuilder(
                              animation: goOnlinePulseController,
                              builder: (context, child) {
                                return _dockAction(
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
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (open > 0) ...[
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
          Positioned(
            left: 0,
            right: 0,
            // The radar's middle sits 2 pt over the dock's top edge.
            top: -2 - radarRing / 2,
            height: radarRing,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  key: const ValueKey<String>('dock-radar-ring'),
                  width: radarRing,
                  height: radarRing,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: open),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ],
        if (edgeOpacity > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: edgeOpacity.clamp(0.0, 1.0),
                child: RadarSheetOutline(
                  key: contourColor == null
                      ? null
                      : const ValueKey<String>('dock-contour-custom'),
                  notchDepth: notchDepth,
                  color: contourColor ?? const Color(0xFFCDD2D6),
                  strokeWidth: contourColor == null ? 1 : contourWidth,
                ),
              ),
            ),
          ),
        if (isOnline && edgeOpacity > 0 && contourColor == null)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: edgeOpacity.clamp(0.0, 1.0),
                child: RadarEdgeDash(
                  notchWidth: 126,
                  notchDepth: notchDepth,
                  cornerRadius: 24,
                  // R15: grey with or without offers.
                  color: MoveraRadarOrb.offerAccent,
                ),
              ),
            ),
          ),
      ],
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
      decoration: const BoxDecoration(color: Colors.white),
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

  static Widget onlineEdgeDashOverlay({
    required bool isOnline,
    required bool hasRideOffers,
  }) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            const Positioned.fill(child: RadarSheetOutline()),
            if (isOnline)
              Positioned.fill(
                child: RadarEdgeDash(
                  notchWidth: 126,
                  notchDepth: 58,
                  cornerRadius: 24,
                  // R15: grey with or without offers.
                  color: MoveraRadarOrb.offerAccent,
                ),
              ),
          ],
        ),
      ),
    );
  }

  static void _openRidePreferences(BuildContext context) {
    pushSingle(
      context,
      MaterialPageRoute<void>(builder: (_) => const Preferences()),
    );
  }

  static Widget _dockAction({
    String? asset,
    Widget? customIcon,
    required String tooltip,
    required VoidCallback onTap,
    bool hasAlert = false,
    double pulse = 0,
    bool animateAlertIndicator = true,
  }) {
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            splashColor: const Color(0xFF19865C).withValues(alpha: 0.08),
            highlightColor: const Color(0xFF19865C).withValues(alpha: 0.04),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  // Image logos (scheduled rides) sit directly on the sheet;
                  // only line icons get the tinted alert tile.
                  color: hasAlert && customIcon == null
                      ? const Color(0xFFF0F8F4)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    customIcon ??
                        SvgPicture.asset(
                          asset!,
                          width: 28,
                          height: 28,
                          colorFilter: hasAlert
                              ? const ColorFilter.mode(
                                  Color(0xFF19865C),
                                  BlendMode.srcIn,
                                )
                              : null,
                        ),
                    if (hasAlert)
                      Positioned(
                        top: 7,
                        right: 7,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2FBE7B),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2FBE7B).withValues(
                                  alpha: animateAlertIndicator
                                      ? 0.28 + pulse * 0.35
                                      : 0.28,
                                ),
                                blurRadius: animateAlertIndicator ? 6 : 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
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
    final iconColor = hasAlert
        ? const Color(0xFF16895B)
        : const Color(0xFF354047);

    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: Center(
          child: Material(
            color: customIcon != null
                ? Colors.transparent
                : hasAlert
                ? const Color(0xFFE9F7F1)
                : const Color(0xFFF1F3F4),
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
      width: 31,
      height: 31,
      child: Transform.scale(
        scale: scale,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SvgPicture.asset(AppAssets.homeBoldCalendar, width: 28, height: 28),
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
                    border: Border.all(color: Colors.white, width: 1.5),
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
  final double notchWidth;
  final double notchDepth;
  final double cornerRadius;

  const RadarSheetClipper({
    required this.notchWidth,
    required this.notchDepth,
    required this.cornerRadius,
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    final centerX = size.width / 2;
    final notchLeft = centerX - (notchWidth / 2);
    final notchRight = centerX + (notchWidth / 2);
    final radius = cornerRadius.clamp(0.0, size.width / 2).toDouble();

    path.moveTo(radius, 0);
    path.lineTo(notchLeft, 0);
    path.cubicTo(
      notchLeft + 9,
      0,
      centerX - 54,
      notchDepth,
      centerX,
      notchDepth,
    );
    path.cubicTo(centerX + 54, notchDepth, notchRight - 9, 0, notchRight, 0);
    path.lineTo(size.width - radius, 0);
    path.quadraticBezierTo(size.width, 0, size.width, radius);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.lineTo(0, radius);
    path.quadraticBezierTo(0, 0, radius, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant RadarSheetClipper oldClipper) {
    return oldClipper.notchWidth != notchWidth ||
        oldClipper.notchDepth != notchDepth ||
        oldClipper.cornerRadius != cornerRadius;
  }
}
