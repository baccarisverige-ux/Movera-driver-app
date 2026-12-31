import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// The line above the list of Booked rides: "Available today" (or
/// "Upcoming") and, on Requests, the count badge. Below text 1.6 exactly the
/// line it always was. Job 35 (row L-DETAILS-LABEL-BREAKS): from 1.6 the
/// title keeps its words whole, and the badge goes under it when the title
/// does not fit beside it.
Widget scheduledListTitle(
  BuildContext context, {
  required bool upcoming,
  required bool allToday,
  required int? requests,
}) {
  final title = upcoming
      ? tr.schedUpcoming
      : allToday
      ? tr.schedAvailableToday
      : tr.schedAvailable;
  final style = MoveraPageText.section.copyWith(
    color: MoveraTokens.of(context).label,
  );
  final badge = requests == null ? null : _NewPill(count: requests);
  if (!isLargeText(context)) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.6),
      child: Row(
        children: [
          Expanded(child: Text(title, style: style)),
          const SizedBox(width: 8),
          ?badge,
        ],
      ),
    );
  }
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2.6),
    child: LabelBesideOrUnder(
      label: title,
      labelStyle: style,
      besideWidth: badge == null
          ? 8
          : 8 + 15.6 + textWidth(context, tr.orbNew, _NewPill.style),
      under: Align(
        alignment: AlignmentDirectional.centerStart,
        child: badge ?? const SizedBox.shrink(),
      ),
      beside: Row(
        children: [
          Expanded(child: KeepWordsText(title, style: style)),
          const SizedBox(width: 8),
          ?badge,
        ],
      ),
    ),
  );
}

/// The blue "NEW"; a screen reader also hears how many.
class _NewPill extends StatelessWidget {
  const _NewPill({required this.count});

  final int count;

  static final style = MoveraPageText.style(
    11.1,
    weight: FontWeight.w700,
    color: Colors.white,
    line: 18.2,
  );

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$count ${tr.orbNew.toLowerCase()}',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.8),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).brand,
        borderRadius: BorderRadius.circular(9.1),
      ),
      child: Text(tr.orbNew, style: style),
    ),
  );
}
