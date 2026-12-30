import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/offer_badges.dart';
import 'package:movera/widgets/offer_sheet_parts.dart';

/// A booked ride on an offer (owner 24 Dec, wbook3): "Booked ride · 10:35"
/// on dark grey and, when known, when that is ("In 2 h") on red.
class BookedRideBadges extends StatefulWidget {
  const BookedRideBadges({
    super.key,
    required this.time,
    required this.when,
    required this.keyOf,
    this.before = const [],
    this.small = false,
  });

  /// Badges that stand first in the same row ([small]: [RideBadge]s).
  final List<Widget> before;

  /// As on the booked ride pop-up (owner 24 Dec, wres9): lower badges.
  final bool small;

  /// "10:35"; null says only "Reservation".
  final String? time;

  /// `ReservationWhen`'s words now: "In 2 h", "Tomorrow 10:35"; null for
  /// none. Asked again as time goes, so the badge stays true.
  final String? Function() when;

  /// 'booked' and 'when' to a key's text.
  final String Function(String part) keyOf;

  static const Color red = Color(0xFFE5342B);

  @override
  State<BookedRideBadges> createState() => _BookedRideBadgesState();
}

class _BookedRideBadgesState extends State<BookedRideBadges> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: widget.small ? 14 / 3 : 8,
    runSpacing: 6,
    children: [
      ...widget.before,
      // Owner 2026-11-03: a booked ride always shows its badge.
      RideBadge(
        OfferBadge.reservation(widget.time).label,
        key: ValueKey<String>(widget.keyOf('booked')),
        color: MoveraTokens.of(context).offerText,
        small: widget.small,
        icon: 'assets/icons/solar/bold/calendar.svg',
      ),
      if (widget.when() case final says?)
        Semantics(
          label: tr.pickupWhenLabel(says),
          excludeSemantics: true,
          child: RideBadge(
            says,
            key: ValueKey<String>(widget.keyOf('when')),
            color: BookedRideBadges.red,
            small: widget.small,
          ),
        ),
    ],
  );
}

/// White bold words on [color].
class RideBadge extends StatelessWidget {
  const RideBadge(
    this.label, {
    super.key,
    required this.color,
    this.icon,
    this.small = false,
  });

  final String label;
  final Color color;
  final String? icon;
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: small ? 20 : 24),
    padding: small
        ? const EdgeInsets.symmetric(horizontal: 20 / 3, vertical: 2 / 3)
        : const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(small ? 14 / 3 : 7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final icon?) ...[
          SvgPicture.asset(
            icon,
            width: small ? 38 / 3 : 46 / 3,
            height: small ? 38 / 3 : 46 / 3,
            excludeFromSemantics: true,
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          ),
          SizedBox(width: small ? 14 / 3 : 6),
        ],
        Flexible(
          child: KeepWordsText(
            label,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: small
                ? const TextStyle(
                    color: Colors.white,
                    fontSize: 37 / 3,
                    height: 56 / 37,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -.17,
                  )
                : OfferLook.labelOf(context).copyWith(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}
