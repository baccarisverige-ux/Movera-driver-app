import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/led_count_badge.dart';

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
  const style = TextStyle(
    color: Color(0xFF5F6B72),
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );
  final badge = requests == null ? null : LedCountBadge(count: requests);
  if (!isLargeText(context)) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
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
    padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
    child: LabelBesideOrUnder(
      label: title,
      labelStyle: style,
      besideWidth: badge == null
          ? 8
          : 8 +
                27 +
                textWidth(context, '00', null) +
                textWidth(context, badge.label, const TextStyle(fontSize: 9.5)),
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
