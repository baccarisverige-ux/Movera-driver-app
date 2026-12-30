import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_reason_icons.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/even_text.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

// Owner 2026-12-23 (decision 319, approved cancel-reasons-4.png and
// cancel-popups-4.png): the driver's cancel reasons and the pop-up after a
// reason. Only the look: what each button does comes from the ride.

const _blue = Color(0xFF058CFF);
const _red = Color(0xFFFF4848);

/// The dark over the map and the ride's top behind these sheets.
const cancelBarrier = Color(0xA3000000);

/// The picture of each reason. Before the pickup two of them differ, so
/// that no picture comes twice in one list.
CancelIcon cancelIconOf(String code, {bool toPickup = false}) => switch (code) {
  'rider_no_show' => CancelIcon.personCross,
  'rider_requested_cancel' =>
    toPickup ? CancelIcon.personCross : CancelIcon.chatCross,
  'rider_not_at_pickup' => CancelIcon.person,
  'unsafe_pickup' || 'safety_concern_on_trip' => CancelIcon.shield,
  'vehicle_issue_before_start' => CancelIcon.car,
  'driver_emergency_before_start' =>
    toPickup ? CancelIcon.person : CancelIcon.personAlert,
  'rider_requested_early_end' ||
  'next_trip_rider_requested' => CancelIcon.chatCross,
  'vehicle_issue_on_trip' ||
  'next_trip_vehicle_issue' ||
  'scheduled_vehicle_issue' => CancelIcon.wrench,
  'accident_or_road_emergency' => CancelIcon.carAlert,
  'rider_behavior' ||
  'next_trip_driver_emergency' ||
  'scheduled_personal_emergency' => CancelIcon.personAlert,
  'trip_or_destination_issue' || 'scheduled_trip_details' => CancelIcon.flag,
  'next_trip_current_running_late' ||
  'scheduled_cannot_make_time' => CancelIcon.clock,
  'next_trip_pickup_too_far' => CancelIcon.pin,
  _ => CancelIcon.dots,
};

/// One row of the reasons.
typedef CancelReasonItem = ({
  String code,
  String title,
  String detail,
  CancelIcon icon,

  /// "Doesn't count": only the no-show.
  bool notCounted,
  VoidCallback onTap,
});

/// The cancel sheets and Collect cash: white head, light grey middle, white
/// foot with the buttons: the head and
/// the middle scroll together when the screen is too small for them.
class RideQuestionSheet extends StatelessWidget {
  const RideQuestionSheet({
    super.key,
    this.sheetKey,
    this.scrollKey,
    this.viewKey,
    required this.maxHeight,
    required this.head,
    required this.body,
    required this.buttons,
    this.corner = 14,
  });

  /// [viewKey]: the part that scrolls, as high as it is seen.
  final Key? sheetKey, scrollKey, viewKey;
  final double corner;

  /// Up to the ride's black part.
  final double maxHeight;
  final Widget head, body, buttons;

  @override
  Widget build(BuildContext context) => RideLetters(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Material(
        key: sheetKey,
        color: MoveraTokens.of(context).surfaceRaised,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(corner)),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: MoveraTokens.of(context).rideInk,
            letterSpacing: 0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: ColoredBox(
                  key: viewKey,
                  color: MoveraTokens.of(context).greyButton,
                  child: SingleChildScrollView(
                    key: scrollKey,
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ColoredBox(
                          color: MoveraTokens.of(context).surfaceRaised,
                          child: head,
                        ),
                        body,
                      ],
                    ),
                  ),
                ),
              ),
              Stack(
                clipBehavior: Clip.none,
                fit: StackFit.passthrough,
                children: [
                  const PositionedDirectional(
                    start: 0,
                    end: 0,
                    top: -20,
                    height: 20,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            stops: [0, .2, .48, 1],
                            colors: [
                              Color(0x2A121622),
                              Color(0x18121622),
                              Color(0x0A121622),
                              Color(0x00121622),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  ColoredBox(
                    color: MoveraTokens.of(context).surfaceRaised,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        math.max(
                          16,
                          MediaQuery.viewPaddingOf(context).bottom + 8,
                        ),
                      ),
                      child: buttons,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class RideQuestionGrip extends StatelessWidget {
  const RideQuestionGrip(this.width, this.height, this.color, {super.key});

  final double width, height;
  final Color color;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(height / 2),
      ),
    ),
  );
}

class RideQuestionPill extends StatelessWidget {
  const RideQuestionPill({
    super.key,
    required this.label,
    required this.color,
    this.ink = Colors.white,
    this.fontSize = 16,
    this.weight = FontWeight.w600,
    required this.onTap,
  });

  final String label;
  final Color color, ink;
  final double fontSize;
  final FontWeight weight;

  /// null: seen, but it does not answer now.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      elevation: 0,
      backgroundColor: color,
      foregroundColor: ink,
      disabledBackgroundColor: color.withValues(alpha: .5),
      disabledForegroundColor: ink.withValues(alpha: .7),
      minimumSize: const Size(0, 50),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
    ),
    child: KeepWordsText(
      label,
      from: 0,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: fontSize,
        height: 20 / fontSize,
        fontWeight: weight,
        letterSpacing: 0,
      ),
    ),
  );
}

/// The line under the title stands without its full stop.
String _noStop(String text) =>
    text.endsWith('.') ? text.substring(0, text.length - 1) : text;

/// "Why are you cancelling?": one tap picks the reason.
class CancelReasonsSheet extends StatelessWidget {
  const CancelReasonsSheet({
    super.key,
    this.corner = 14,
    this.rowHeight,
    required this.maxHeight,
    required this.title,
    required this.subtitle,
    required this.reasons,
    required this.onKeep,
  });

  final double corner, maxHeight;
  final String title, subtitle;

  /// Null: by how many reasons there are.
  final double? rowHeight;
  final List<CancelReasonItem> reasons;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) => RideQuestionSheet(
    corner: corner,
    maxHeight: maxHeight,
    head: Padding(
      padding: const EdgeInsets.fromLTRB(24, 9, 24, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RideQuestionGrip(40, 5, MoveraTokens.of(context).cancelGrip),
          const SizedBox(height: 11),
          Semantics(
            header: true,
            child: EvenText(
              title,
              even: true,
              align: TextAlign.center,
              style: const TextStyle(
                fontSize: 23,
                height: 29 / 23,
                fontWeight: FontWeight.w700,
                letterSpacing: -.3,
              ),
            ),
          ),
          const SizedBox(height: 3),
          EvenText(
            _noStop(subtitle),
            align: TextAlign.center,
            style: TextStyle(
              color: MoveraTokens.of(context).cancelText,
              fontSize: 15,
              height: 21 / 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Material(
        color: MoveraTokens.of(context).surfaceRaised,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(16),
        textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: MoveraTokens.of(context).rideInk,
          letterSpacing: 0,
          fontFamily: MoveraPageText.family,
        ),
        child: Column(
          children: [
            for (final (i, reason) in reasons.indexed)
              _ReasonRow(
                key: ValueKey<String>('trip-cancel-reason-${reason.code}'),
                reason: reason,
                first: i == 0,
                height:
                    rowHeight ??
                    switch (reasons.length) {
                      > 6 => 59,
                      6 => 66,
                      _ => 72,
                    },
              ),
          ],
        ),
      ),
    ),
    buttons: RideQuestionPill(
      key: const ValueKey<String>('trip-cancel-keep'),
      label: tr.keepTrip,
      color: _blue,
      onTap: onKeep,
    ),
  );
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({
    super.key,
    required this.reason,
    required this.first,
    required this.height,
  });

  final CancelReasonItem reason;
  final bool first;
  final double height;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: reason.onTap,
        child: Stack(
          children: [
            if (!first)
              PositionedDirectional(
                start: 64,
                end: 0,
                top: 0,
                height: 1,
                child: ColoredBox(color: MoveraTokens.of(context).cancelLine),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 14, 7),
                child: Row(
                  children: [
                    CancelReasonIcon(reason.icon, circle: 40, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              KeepWordsText(
                                reason.title,
                                from: 0,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  height: 21 / 15.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (reason.notCounted) const _NotCounted(),
                            ],
                          ),
                          if (reason.detail.isNotEmpty)
                            EvenText(
                              reason.detail,
                              style: TextStyle(
                                color: MoveraTokens.of(context).rideQuiet,
                                fontSize: 12.8,
                                height: 17 / 12.8,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Transform.flip(
                      flipX: Directionality.of(context) == TextDirection.rtl,
                      child: CustomPaint(
                        size: Size(8, 14),
                        painter: _ChevronPainter(
                          MoveraTokens.of(context).cancelMark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NotCounted extends StatelessWidget {
  const _NotCounted();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('cancel-reason-not-counted'),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).cancelGreenSoft,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      tr.doesnTCount,
      style: TextStyle(
        color: MoveraTokens.of(context).cancelGreen,
        fontSize: 12,
        height: 19 / 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.colour);

  final Color colour;

  @override
  bool shouldRepaint(_ChevronPainter old) => old.colour != colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 9, size.height / 16);
    canvas.drawPath(
      Path()
        ..moveTo(1.5, 1.5)
        ..lineTo(7.5, 8)
        ..lineTo(1.5, 14.5),
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }
}

/// "Cancel this ride?" after a reason: the red button does it, the blue one
/// keeps the trip, "Change" goes back to the reasons.
class CancelConfirmSheet extends StatelessWidget {
  const CancelConfirmSheet({
    super.key,
    this.corner = 14,
    required this.maxHeight,
    required this.title,
    required this.reason,
    required this.icon,
    required this.onChange,
    this.noShowFee,
    this.youGet,
    required this.note,
    required this.confirmLabel,
    required this.onConfirm,
    required this.keepLabel,
    required this.onKeep,
  });

  final double corner, maxHeight;
  final String title, reason;
  final CancelIcon icon;

  /// Null where no list of reasons came before.
  final VoidCallback? onChange;

  /// A no-show's amounts, the server's: they take the place of the reason.
  final String? noShowFee, youGet;
  final String note, confirmLabel, keepLabel;
  final VoidCallback onConfirm, onKeep;

  @override
  Widget build(BuildContext context) => RideQuestionSheet(
    corner: corner,
    maxHeight: maxHeight,
    head: Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 23),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RideQuestionGrip(54, 4, MoveraTokens.of(context).cancelGripSmall),
          const SizedBox(height: 22),
          Semantics(
            header: true,
            child: EvenText(
              title,
              even: true,
              align: TextAlign.center,
              style: const TextStyle(
                fontSize: 25,
                height: 34 / 25,
                fontWeight: FontWeight.w600,
                letterSpacing: -.4,
              ),
            ),
          ),
        ],
      ),
    ),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 21),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: MoveraTokens.of(context).surfaceRaised,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x121E283C),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: noShowFee == null && youGet == null
                ? _reason(context)
                : _amounts(context),
          ),
          const SizedBox(height: 22),
          ConstrainedBox(
            // The sheet has one height, with one line here or two.
            constraints: const BoxConstraints(minHeight: 42),
            child: EvenText(
              note,
              even: true,
              align: TextAlign.center,
              style: TextStyle(
                color: MoveraTokens.of(context).cancelInk,
                fontSize: 15.2,
                height: 21 / 15.2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
    buttons: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: RideQuestionPill(
              key: const ValueKey<String>('confirm-trip-cancellation'),
              label: confirmLabel,
              color: _red,
              onTap: onConfirm,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: RideQuestionPill(
              key: const ValueKey<String>('keep-trip-cancellation'),
              label: keepLabel,
              color: _blue,
              onTap: onKeep,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _reason(BuildContext context) {
    // A small phone or large text: "Change" stands under the reason, so
    // that its words have the room.
    final large = isLargeText(context);
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final change = onChange == null
        ? null
        : TextButton(
            key: const ValueKey<String>('change-cancel-reason'),
            onPressed: onChange,
            style: TextButton.styleFrom(
              foregroundColor: _blue,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: KeepWordsText(
              tr.csDriverChangeReason,
              from: 0,
              style: const TextStyle(
                fontSize: 17.5,
                height: 24 / 17.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 116),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(narrow ? 14 : 18, 12, 14, 12),
        child: Row(
          children: [
            CancelReasonIcon(
              icon,
              circle: narrow ? 52 : 68,
              size: narrow ? 28 : 36,
            ),
            SizedBox(width: narrow ? 12 : 18),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.csDriverReasonLabel,
                    style: TextStyle(
                      color: MoveraTokens.of(context).cancelLabel,
                      fontSize: 14.5,
                      height: 21 / 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  EvenText(
                    reason,
                    style: const TextStyle(
                      fontSize: 17.5,
                      height: 23 / 17.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.2,
                    ),
                  ),
                  if (large) ?change,
                ],
              ),
            ),
            if (!large && change != null) ...[const SizedBox(width: 4), change],
          ],
        ),
      ),
    );
  }

  Widget _amounts(BuildContext context) {
    Widget line(String label, String amount, {bool mine = false}) {
      final words = KeepWordsText(
        label,
        from: 0,
        style: TextStyle(
          fontSize: mine ? 17.5 : 16.5,
          height: 22 / (mine ? 17.5 : 16.5),
          fontWeight: mine ? FontWeight.w600 : FontWeight.w500,
        ),
      );
      final money = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          amount,
          style: TextStyle(
            color: mine ? MoveraTokens.of(context).cancelMine : null,
            fontSize: 20,
            height: 24 / 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      return Container(
        constraints: const BoxConstraints(minHeight: 58),
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: isLargeText(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  words,
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: money,
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: words),
                  const SizedBox(width: 12),
                  money,
                ],
              ),
      );
    }

    return Column(
      key: const ValueKey<String>('no-show-amounts'),
      children: [
        if (noShowFee case final fee?) line(tr.csDriverNoShowFee, fee),
        if (noShowFee != null && youGet != null)
          Padding(
            padding: EdgeInsetsDirectional.only(start: 18),
            child: Divider(
              height: 1,
              thickness: 1,
              color: MoveraTokens.of(context).cancelDivider,
            ),
          ),
        if (youGet case final share?) line(tr.rcYouGet, share, mine: true),
      ],
    );
  }
}
