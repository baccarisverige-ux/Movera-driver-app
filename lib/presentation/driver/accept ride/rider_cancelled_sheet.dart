import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/movera_modal_sheet.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';

/// The OK button: dark with white words in both modes.
const Color _button = Color(0xFF202A31);

/// Presents an authoritative rider-cancelled event to the driver.
///
/// The fee follows the backend's decision ([fee], R15-7): "+45 kr",
/// "no fee", or nothing while it is not decided.
Future<void> showRiderCancelledSheet(
  BuildContext context, {
  required String riderName,
  required bool wasOnTrip,
  Money? fee,
  String? feeKind,
  Money? riderFee,
}) {
  return showMoveraModalSheet<void>(
    context: context,
    heightFactor: 0.9,
    minHeightFactor: wasOnTrip ? 0.56 : 0.50,
    fitContent: true,
    barrierColor: const Color(0x730D1519),
    barrierDismissible: false,
    builder: (sheetContext) => RiderCancelledSheet(
      riderName: riderName,
      wasOnTrip: wasOnTrip,
      fee: fee,
      feeKind: feeKind,
      riderFee: riderFee,
      onAcknowledge: () => popOwned(sheetContext),
    ),
  );
}

class RiderCancelledSheet extends StatelessWidget {
  const RiderCancelledSheet({
    super.key,
    required this.riderName,
    required this.wasOnTrip,
    required this.onAcknowledge,
    this.fee,
    this.feeKind,
    this.riderFee,
  });

  final String riderName;
  final bool wasOnTrip;

  /// The driver's part (v0.18.7 `cancellation.driverShare`).
  final Money? fee;

  /// Q2 (contract v0.18.7): `cancel` or `no_show`, which rule set the
  /// rider's [riderFee] (a cancel after the driver arrived counts as a
  /// no-show when the zone says so). [riderFee] only says whether a fee
  /// was charged; its amount is the rider's and is never shown.
  final String? feeKind;
  final Money? riderFee;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final title = wasOnTrip ? tr.riderEndedTrip : tr.riderCancelled;
    final body = wasOnTrip
        ? tr.riderNameCancelledWhileTripWas(riderName)
        : tr.riderNameCancelledThisRequestCurrent(riderName);
    final status =
        (wasOnTrip
            ? tr.activeTripCancelledByRider
            : tr.pickupCancelledByRider) +
        HomeIslandNotices.feeSuffix(fee);
    // Price audit 2026-11-14 gap 19 (owner rule s06:1164, the driver sees
    // only his own money): the rider's fee amount is never shown here.
    // The driver's share is in [status] ("+45,00 kr"); this line only
    // names which fee it came from.
    final riderCharged = riderFee;
    final feeLine = riderCharged == null || riderCharged.isZero
        ? null
        : feeKind == 'no_show'
        ? tr.feeKindNoShowShort
        : feeKind == 'cancel'
        ? tr.feeKindCancelShort
        : null;

    // Sized by the sheet route: its usual height, taller only when the
    // text needs it. The text scrolls when even that is not enough, so the
    // only exit of this non-dismissible sheet stays on screen (UI-01).
    return Material(
      color: MoveraTokens.of(context).goneGround,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          child: Column(
            key: ValueKey<String>(
              wasOnTrip
                  ? 'rider-cancelled-mid-trip'
                  : 'rider-cancelled-pre-pickup',
            ),
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey<String>('rider-cancelled-scroll'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: MoveraTokens.of(context).goneHandle,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: MoveraTokens.of(context).goneDangerSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.person_off_outlined,
                              color: MoveraTokens.of(context).goneDanger,
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                KeepWordsText(
                                  tr.tripUpdate,
                                  style: TextStyle(
                                    color: MoveraTokens.of(context).goneMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                KeepWordsText(
                                  title,
                                  style: TextStyle(
                                    color: MoveraTokens.of(context).goneInk,
                                    fontSize: 22,
                                    height: 1.15,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      KeepWordsText(
                        body,
                        style: TextStyle(
                          color: MoveraTokens.of(context).goneMuted,
                          fontSize: 14,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: MoveraTokens.of(context).surfaceRaised,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: MoveraTokens.of(context).goneLine,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.verified_outlined,
                              size: 20,
                              color: MoveraTokens.of(context).goneGreen,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  KeepWordsText(
                                    status,
                                    style: TextStyle(
                                      color: MoveraTokens.of(context).goneInk,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (feeLine != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      feeLine,
                                      key: const ValueKey<String>(
                                        'rider-cancelled-fee-kind',
                                      ),
                                      style: TextStyle(
                                        color: MoveraTokens.of(
                                          context,
                                        ).goneMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (wasOnTrip) ...[
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.health_and_safety_outlined,
                              size: 19,
                              color: MoveraTokens.of(context).goneIcon,
                            ),
                            SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                tr.keepControlOfVehicleAndStop,
                                style: TextStyle(
                                  color: MoveraTokens.of(context).goneMuted,
                                  fontSize: 12.5,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              HeightOrMore(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: const ValueKey<String>('rider-cancelled-acknowledge'),
                  onPressed: onAcknowledge,
                  style: FilledButton.styleFrom(
                    elevation: 0,
                    backgroundColor: _button,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                  child: ButtonLabel(
                    wasOnTrip ? tr.iHaveStoppedSafely : tr.returnToRequests,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
