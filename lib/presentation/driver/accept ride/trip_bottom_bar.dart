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
  });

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
  static double _height(BuildContext context, String a, String b) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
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

    return math.max(
      76,
      line(a, _instructionStyle) + 3 + line(b, _addressStyle),
    );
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

  Widget _header(BuildContext context) => SizedBox(
    height: _height(context, instruction, address),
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
        if (bookedTime case final time?)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: OfferBadge.reservation(
              time,
              key: const ValueKey<String>('trip-bar-booked'),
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
