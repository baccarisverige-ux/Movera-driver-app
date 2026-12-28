part of 'accept_ride.dart';

/// v0.18.186 (contract.json#cancelScreens) in the look of decision 319
/// (owner 2026-12-23, cancel_sheets.dart): the driver's cancel reasons and
/// the pop-up after one, filled from the ride.
extension _AcceptRideCancelConfirm on _AcceptRideState {
  /// The sheets end under the ride's black part.
  double get _cancelSheetHeight =>
      MediaQuery.sizeOf(context).height -
      RideEdgeFrame.topOf(context) -
      RideTop.blackHeight;

  CancelIcon _cancelIcon(_TripCancellationReason reason) => cancelIconOf(
    reason.code,
    toPickup: _stage == ActiveRideStage.headingToPickup,
  );

  Widget _cancelReasonsSheet(
    BuildContext sheetContext, {
    required List<_TripCancellationReason> reasons,
    required bool nextTrip,
    required bool isOnTrip,
    double corner = 14,
    double? rowHeight,
  }) => CancelReasonsSheet(
    corner: corner,
    rowHeight: rowHeight,
    key: ValueKey<String>(
      nextTrip
          ? 'next-trip-cancellation-reasons-sheet'
          : 'trip-cancellation-reasons-sheet',
    ),
    maxHeight: _cancelSheetHeight,
    title: nextTrip
        ? tr.whyAreYouCancellingNextTripQuestion
        : isOnTrip
        ? tr.whyAreYouEndingTripQuestion
        : tr.whyAreYouCancellingQuestion,
    subtitle: nextTrip
        ? tr.yourCurrentTripContinues
        : isOnTrip
        ? tr.stopInSafePlaceFirst
        : _stage == ActiveRideStage.waitingForRider
        ? tr.csDriverWaitedSub('${_waitSeconds ~/ 60}')
        : tr.pickReasonThatFitsBest,
    reasons: [
      for (final reason in reasons)
        (
          code: reason.code,
          title: reason.title,
          detail: reason.detail,
          icon: _cancelIcon(reason),
          // Every give-back counts (L-c, owner 2026-11-06); a no-show is
          // not a cancel on the driver's record.
          notCounted: reason.code == CancelReasons.current.noShow.code,
          onTap: () => popOwned(sheetContext, reason),
        ),
    ],
    onKeep: () => popOwned(sheetContext, null),
  );

  Widget _cancelConfirmSheet(
    BuildContext sheetContext, {
    required _TripCancellationReason reason,
    required bool nextTrip,
    required bool isOnTrip,
    required bool noShow,
    required VoidCallback? onChange,
    double corner = 14,
  }) => CancelConfirmSheet(
    corner: corner,
    key: const ValueKey<String>('trip-cancellation-confirmation'),
    maxHeight: _cancelSheetHeight,
    title: nextTrip
        ? tr.cancelNextTripQuestion
        : noShow
        ? tr.csDriverNoShowQ
        : isOnTrip
        ? tr.endThisTripEarlyQuestion
        : tr.csDriverCancelThisQ,
    reason: reason.title,
    icon: _cancelIcon(reason),
    onChange: onChange,
    // The server's fee and the driver's part.
    noShowFee: noShow ? _live?.waiting?.noShowFee?.formattedShort : null,
    youGet: noShow ? _noShowDriverShare?.formatted : null,
    note: nextTrip
        ? tr.yourCurrentTripContinues
        : isOnTrip
        ? tr.onlyEndTripAfterYouHave
        : noShow
        ? tr.csDriverNoShowNotCounted
        // Every give-back counts (L-c, owner 2026-11-06).
        : '${tr.cancelRateEveryCancelCounts}\n${tr.csDriverSentToOther}',
    confirmLabel: noShow
        ? tr.csDriverMarkNoShow
        : nextTrip
        ? tr.cancelNextTrip
        : isOnTrip
        ? tr.csDriverEndEarly
        : tr.cancelTrip,
    onConfirm: () => popOwned(sheetContext, true),
    keepLabel: noShow ? tr.csDriverWaitMore : tr.keepTrip,
    onKeep: () => popOwned(sheetContext, false),
  );
}
