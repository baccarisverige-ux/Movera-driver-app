import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/widgets/button_label.dart';
import 'package:movera/widgets/large_text.dart';

// Fix job 5: the booked-next card, shown under the trip cards (re-exported
// so the trip sheet can use it without growing accept_ride.dart, rule 25).
export 'next_booked_ride_card.dart';

/// One point of a [TripCard]: a small mark, a short label ("Pickup · 4 min")
/// and the address under it.
class TripCardPoint {
  const TripCardPoint({
    required this.label,
    required this.address,
    required this.color,
    this.square = false,
  });

  final String label;
  final String address;
  final Color color;

  /// Drop-off is a small square; pickup and stops are dots.
  final bool square;
}

/// The trip sheet's light-grey trip card, the same for the current trip
/// and a secured next trip: title, fare and •••, the trip's points, then
/// "Comfort · Nils" with a Waybill link.
class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.title,
    required this.fare,
    required this.points,
    required this.footer,
    required this.onMore,
    required this.moreKey,
    this.moreTooltip,
    this.onWaybill,
    this.waybillKey,
  });

  final String title;
  final String fare;
  final List<TripCardPoint> points;
  final String footer;
  final VoidCallback onMore;
  final Key moreKey;

  /// "Trip options" by default.
  final String? moreTooltip;

  /// Null hides the Waybill link (no waybill yet).
  final VoidCallback? onWaybill;
  final Key? waybillKey;

  /// The light value of MoveraTokens.tripInk, kept for callers that
  /// still name it. The drop-off mark passes it: [TripCardPoint] reads it
  /// as "the mode's ink".
  static const Color ink = Color(0xFF15191E);
  static const Color pickupGreen = Color(0xFF5FB87D);
  static const Color stopGrey = Color(0xFFB4BBC1);

  @override
  Widget build(BuildContext context) {
    final footerStyle = TextStyle(
      color: MoveraTokens.of(context).tripMuted,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    );
    final waybill = onWaybill == null
        ? null
        : TextButton.icon(
            key: waybillKey,
            onPressed: onWaybill,
            icon: SvgPicture.asset(
              AppAssets.solarDocumentText,
              width: 17,
              height: 17,
              colorFilter: ColorFilter.mode(
                MoveraTokens.of(context).tripInk,
                BlendMode.srcIn,
              ),
            ),
            label: ButtonLabel(
              tr.waybill,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            style: TextButton.styleFrom(
              foregroundColor: MoveraTokens.of(context).tripInk,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            ),
          );
    return Container(
      width: double.infinity,
      // driver-u94: the ••• touch box is 48 x 48; the padding gives back
      // its extra room, so the dots and title stay where they were.
      padding: const EdgeInsets.fromLTRB(16, 4, 2, 6),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).tripFill,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: MoveraTokens.of(context).tripInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                fare,
                style: TextStyle(
                  color: MoveraTokens.of(context).tripInk,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 2),
              Tooltip(
                message: moreTooltip ?? tr.tripOptions,
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: moreKey,
                    onTap: onMore,
                    customBorder: const CircleBorder(),
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: SvgPicture.asset(
                          AppAssets.solarMenuDots,
                          width: 20,
                          height: 20,
                          colorFilter: ColorFilter.mode(
                            MoveraTokens.of(context).tripInk,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < points.length; i++) ...[
            if (i > 0) const SizedBox(height: 9),
            _PointRow(point: points[i]),
          ],
          const SizedBox(height: 4),
          if (isLargeText(context)) ...[
            // Side by side they do not fit a small phone: one below the other.
            Text(footer, style: footerStyle),
            if (waybill != null)
              Align(alignment: Alignment.centerLeft, child: waybill),
          ] else
            Row(
              children: [
                Expanded(
                  child: Text(
                    footer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: footerStyle,
                  ),
                ),
                waybill ?? const SizedBox(height: 40),
              ],
            ),
        ],
      ),
    );
  }
}

class _PointRow extends StatelessWidget {
  const _PointRow({required this.point});

  final TripCardPoint point;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: point.color == TripCard.ink
                  ? MoveraTokens.of(context).tripInk
                  : point.color,
              shape: point.square ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: point.square ? BorderRadius.circular(1.5) : null,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KeepWordsText(
                  point.label,
                  style: TextStyle(
                    color: MoveraTokens.of(context).tripMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 1),
                KeepWordsText(
                  point.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: MoveraTokens.of(context).tripInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A round light-grey button with a Solar icon, for call and chat.
class TripRoundButton extends StatelessWidget {
  const TripRoundButton({
    super.key,
    required this.asset,
    required this.tooltip,
    required this.onTap,
  });

  final String asset;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: MoveraTokens.of(context).tripRound,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: SvgPicture.asset(
                asset,
                width: 22,
                height: 22,
                colorFilter: ColorFilter.mode(
                  MoveraTokens.of(context).tripInk,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
