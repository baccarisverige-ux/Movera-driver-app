import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/widgets/movera_modal_sheet.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';

/// Driver-facing copy for an authoritative terminal outcome.
///
/// Rider cancellation keeps its dedicated [RiderCancelledSheet]. No fee or
/// payout promises are made here: those belong to backend policy.
({String title, String body}) tripOutcomeCopy(TripStatus status) =>
    switch (status) {
      TripStatus.completed => (
        title: tr.tripCompleted,
        body: tr.moveraRecordedThisTripAsCompleted,
      ),
      TripStatus.cancelledByAdmin => (
        title: tr.tripCancelledByMovera,
        body: tr.moveraCancelledThisTripStopIn,
      ),
      TripStatus.cancelledBySystem => (
        title: tr.tripCancelledByMovera,
        body: tr.moveraClosedThisTripStopIn,
      ),
      TripStatus.cancelledByDriver => (
        title: tr.tripCancelled,
        body: tr.thisTripWasCancelledFromYour,
      ),
      TripStatus.cancelledByRider => (
        title: tr.riderCancelled,
        body: tr.riderCancelledThisTrip,
      ),
      TripStatus.noShow => (
        title: tr.riderNoShowRecorded,
        body: tr.thisPickupWasClosedBecauseRider,
      ),
      TripStatus.expired => (
        title: tr.tripExpired,
        body: tr.thisTripIsNoLongerActive,
      ),
      TripStatus.failed => (
        title: tr.tripCouldNotContinue,
        body: tr.tripWasClosedBecauseOfSystem,
      ),
      TripStatus.searching || TripStatus.requested => (
        title: tr.tripRemovedByMovera,
        body: tr.moveraGaveThisTripBackTo,
      ),
      _ => (title: tr.tripEnded, body: tr.thisTripIsNoLongerActive),
    };

Future<void> showTripOutcomeSheet(
  BuildContext context, {
  required TripStatus status,
  required bool hasNext,
  Money? driverShare,
}) {
  return showMoveraModalSheet<void>(
    context: context,
    heightFactor: 0.9,
    minHeightFactor: 0.46,
    fitContent: true,
    barrierColor: const Color(0x730D1519),
    barrierDismissible: false,
    builder: (sheetContext) => TripOutcomeSheet(
      status: status,
      hasNext: hasNext,
      driverShare: driverShare,
      onAcknowledge: () => popOwned(sheetContext),
    ),
  );
}

class TripOutcomeSheet extends StatelessWidget {
  const TripOutcomeSheet({
    super.key,
    required this.status,
    required this.hasNext,
    required this.onAcknowledge,
    this.driverShare,
  });

  final TripStatus status;
  final bool hasNext;
  final VoidCallback onAcknowledge;

  /// The driver's own part of the fee of this end
  /// (`cancellation.driverShare`), said after the title as when the rider
  /// cancels ("+45 kr"); never the rider's fee. Null or 0: nothing is said.
  final Money? driverShare;

  @override
  Widget build(BuildContext context) {
    final copy = tripOutcomeCopy(status);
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
          key: const ValueKey<String>('trip-outcome-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey<String>('trip-outcome-scroll'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: KeepWordsText(
                          // The amount stays on one line with its currency.
                          switch (driverShare) {
                            final share? when share.minorUnits > 0 =>
                              '${copy.title}'
                                  '${HomeIslandNotices.feeSuffix(share).replaceAll(RegExp(r'(?<=\d) '), '\u00A0')}',
                            _ => copy.title,
                          },
                          style: TextStyle(
                            color: MoveraTokens.of(context).goneInk,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        hasNext
                            ? tr.bodyYourNextTripStartsNow(copy.body)
                            : copy.body,
                        style: TextStyle(
                          color: MoveraTokens.of(context).goneMuted,
                          fontSize: 15,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              HeightOrMore(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: const ValueKey<String>('trip-outcome-acknowledge'),
                  onPressed: onAcknowledge,
                  style: FilledButton.styleFrom(
                    backgroundColor: MoveraTokens.of(context).goneInk,
                    // The same pill; it keeps its corners when it grows.
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(27),
                    ),
                  ),
                  child: ButtonLabel(hasNext ? tr.goToNextTrip : tr.ok),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
