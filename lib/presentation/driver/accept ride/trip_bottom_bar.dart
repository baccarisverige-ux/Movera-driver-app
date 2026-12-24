import 'dart:math' as math;

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/presentation/driver/accept%20ride/going_offline_banner.dart';

/// The trip sheet's header: what to do next and where, plus Ride
/// preferences. Waiting clocks belong exclusively to the island.
class TripBottomBar extends StatelessWidget {
  const TripBottomBar({
    super.key,
    required this.instruction,
    required this.address,
    required this.onPreferences,
    required this.onTap,
    this.bookedTime,
    this.closedSheet = false,
  });

  /// L-TRIP-BAR-ADDRESS: the bar of the closed trip sheet, whose room is
  /// fixed (MoveraSheetMetrics.activeCollapsedHeight). Where large text
  /// does not fit that room, the bar's text is drawn just small enough to
  /// fit, so the address is never under the edge. Elsewhere the bar grows.
  final bool closedSheet;

  /// Owner 2026-11-03: a booked ride shows "Booked ride · 07:40" on the
  /// accepted trip too; null for any other trip.
  final String? bookedTime;

  /// The next step, e.g. "Pick up Angelica".
  final String instruction;

  /// Where that step happens.
  final String address;
  final VoidCallback onPreferences;

  /// Lifts the sheet (or lowers it from full details).
  final VoidCallback onTap;

  static const _ink = Color(0xFF303A3F);
  static const _muted = Color(0xFF7D898F);

  static const _instructionStyle = TextStyle(
    color: _ink,
    fontSize: 18,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
  );
  static const _addressStyle = TextStyle(
    color: _muted,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  /// L-DRIVER-LARGE-TEXT: 76 high as before; only when large text needs
  /// more room, as high as its two lines, instead of running over.
  static double _height(
    BuildContext context,
    String a,
    String b, [
    TextScaler? scaler,
  ]) => math.max(76, _lines(context, a, b, scaler));

  /// The two lines and the gap between them.
  static double _lines(
    BuildContext context,
    String a,
    String b, [
    TextScaler? textScaler,
  ]) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = textScaler ?? MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double line(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    return line(a, _instructionStyle) + 3 + line(b, _addressStyle);
  }

  /// The largest text size, at most the phone's, at which both lines fit
  /// the closed sheet's 76; null when they fit as they are.
  static double? _closedScale(BuildContext context, String a, String b) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    if (_lines(context, a, b) <= 76) return null;
    var fit = scale;
    while (fit > 1.0 && _lines(context, a, b, TextScaler.linear(fit)) > 76) {
      fit -= 0.01;
    }
    return fit < 1.0 ? 1.0 : fit;
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _header(context),
      // v0.18.37 §61: "Going offline after this trip" + Undo, full width
      // under the header so the header text is never cut.
      const GoingOfflineBanner(),
    ],
  );

  Widget _header(BuildContext context) {
    final held = closedSheet
        ? _closedScale(context, instruction, address)
        : null;
    final header = _headerRow(context, held);
    return held == null
        ? header
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: held,
            child: header,
          );
  }

  /// The booked badge's largest width (with its 4 px): all of the row
  /// beside the paddings (20 + 8) and the settings button (48 + 8) but the
  /// [_addressKeeps] the next address keeps (release session: half the row
  /// shrank the badge at 360 and 320 px).
  static double _badgeMax(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return math.max(0, width - 20 - 8 - 48 - 8 - _addressKeeps);
  }

  /// The room the next address always keeps beside the booked badge.
  static const double _addressKeeps = 80;

  Widget _headerRow(BuildContext context, double? held) => SizedBox(
    height: held != null ? 76 : _height(context, instruction, address),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: tr.tripDetails,
            child: InkWell(
              key: const ValueKey('trip-bar-details'),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      instruction,
                      key: const ValueKey('trip-bar-instruction'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _instructionStyle,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      address,
                      key: const ValueKey('trip-bar-next-address'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _addressStyle,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Tapping machine fault 4: at large text the badge was wider than
        // the room left. It keeps its own width as long as the address
        // keeps 80 px, and shrinks past that (never grows, never cut); the
        // text keeps all the rest.
        if (bookedTime case final time?)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: _badgeMax(context)),
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: OfferBadge.reservation(
                  time,
                  key: const ValueKey<String>('trip-bar-booked'),
                ),
              ),
            ),
          ),
        Tooltip(
          // G5: the driver's trip settings (navigation app, car types).
          message: tr.tripSettings,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPreferences,
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: SvgPicture.asset(
                    AppAssets.navMenuBranch,
                    width: 22,
                    height: 22,
                    colorFilter: const ColorFilter.mode(_ink, BlendMode.srcIn),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
    ),
  );
}
