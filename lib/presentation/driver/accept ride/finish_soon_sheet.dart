import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_modal_sheet.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';

/// "Finish so soon?": asked when the driver finishes a trip right after
/// pickup. A compact sheet that fits its content. True finishes the trip.
///
/// Owner, approved 12:01 UTC 24 Dec (wsoon1.png, soon1.cjs): the Collect
/// cash sheet's parts (white head with the grip and the title, light grey
/// middle with one white card, white foot with two round buttons); today's
/// words and rules.
Future<bool?> showFinishSoonSheet(
  BuildContext context, {
  required int minutesSincePickup,
}) {
  return showMoveraModalSheet<bool>(
    context: context,
    barrierColor: cancelBarrier,
    // Sized to its content; the room up to 0.9 is for long words and
    // large text (Round 4: French and Swedish at 130 %).
    heightFactor: 0.9,
    fitContent: true,
    builder: (sheetContext) => FinishSoonSheet(
      minutesSincePickup: minutesSincePickup,
      onBack: () => popOwned(sheetContext, false),
      onFinish: () => popOwned(sheetContext, true),
    ),
  );
}

class FinishSoonSheet extends StatelessWidget {
  const FinishSoonSheet({
    super.key = const ValueKey<String>('short-trip-finish-sheet'),
    required this.minutesSincePickup,
    required this.onBack,
    required this.onFinish,
  });

  final int minutesSincePickup;
  final VoidCallback onBack;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final minutes = minutesSincePickup < 1 ? 1 : minutesSincePickup;
    return RideQuestionSheet(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      corner: 16,
      head: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RideQuestionGrip(54, 4, MoveraTokens.of(context).finishGrip),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: KeepWordsText(
                tr.finishSoSoonQuestion,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: MoveraTokens.of(context).rideInk,
                  fontSize: 25,
                  height: 30 / 25,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: _card(context, tr.youPickedUpRiderMinutesMin(minutes)),
      ),
      buttons: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RideQuestionPill(
                key: const ValueKey<String>('finish-soon-back'),
                label: tr.backToRide,
                color: MoveraTokens.of(context).greyButton,
                ink: MoveraTokens.of(context).rideInk,
                fontSize: 16.5,
                onTap: onBack,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RideQuestionPill(
                key: const ValueKey<String>('finish-soon-finish'),
                label: tr.finishTrip,
                color: RideSheet.blue,
                fontSize: 16.5,
                onTap: onFinish,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The white card: the clock in its grey circle, the words beside it;
  /// a small phone or large text puts the clock above the words, as the
  /// Collect cash case does.
  Widget _card(BuildContext context, String note) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final under = isLargeText(context);
    final circle = narrow || under ? 52.0 : 58.0;
    final icon = Container(
      key: const ValueKey<String>('finish-soon-icon'),
      width: circle,
      height: circle,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).greyButton,
        shape: BoxShape.circle,
      ),
      // wsoon1: Solar's bold clock, in blue.
      child: MoveraPageIcon(
        MoveraIcon.clockCircle,
        size: circle * 32 / 58,
        color: RideSheet.blue,
      ),
    );
    final words = KeepWordsText(
      note,
      textKey: const ValueKey<String>('finish-soon-note'),
      style: TextStyle(
        color: MoveraTokens.of(context).noteInk,
        fontSize: 16,
        height: 22 / 16,
        fontWeight: FontWeight.w500,
      ),
    );
    return Container(
      padding: EdgeInsets.all(narrow ? 14 : 18),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D141E32),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: under
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [icon, const SizedBox(height: 8), words],
            )
          : Row(
              children: [
                icon,
                SizedBox(width: narrow ? 12 : 15),
                Expanded(child: words),
              ],
            ),
    );
  }
}
