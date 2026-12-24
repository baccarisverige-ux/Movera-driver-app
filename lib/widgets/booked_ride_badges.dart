import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/widgets/offer_sheet_parts.dart';

/// A booked ride on an offer (owner 24 Dec, wbook3): "Booked ride · 10:35"
/// on dark grey and, when known, when that is ("In 2 h") on red.
class BookedRideBadges extends StatelessWidget {
  const BookedRideBadges({
    super.key,
    required this.time,
    required this.when,
    required this.keyOf,
  });

  /// "10:35"; null says only "Reservation".
  final String? time;

  /// `ReservationWhen.label`: "In 2 h", "Tomorrow 10:35".
  final String? when;

  /// 'booked' and 'when' to a key's text.
  final String Function(String part) keyOf;

  static const Color red = Color(0xFFE5342B);

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      // Owner 2026-11-03: a booked ride always shows its badge.
      _RideBadge(
        OfferBadge.reservation(time).label,
        key: ValueKey<String>(keyOf('booked')),
        color: OfferLook.text,
        icon: 'assets/icons/solar/bold/calendar.svg',
      ),
      if (when case final says?)
        Semantics(
          label: tr.pickupWhenLabel(says),
          excludeSemantics: true,
          child: _RideBadge(
            says,
            key: ValueKey<String>(keyOf('when')),
            color: red,
          ),
        ),
    ],
  );
}

/// White bold words on [color].
class _RideBadge extends StatelessWidget {
  const _RideBadge(this.label, {super.key, required this.color, this.icon});

  final String label;
  final Color color;
  final String? icon;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 24),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final icon?) ...[
          SvgPicture.asset(
            icon,
            width: 46 / 3,
            height: 46 / 3,
            excludeFromSemantics: true,
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: KeepWordsText(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: OfferLook.label.copyWith(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}
