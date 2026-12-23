part of 'accept_ride.dart';

/// v0.18.186 (contract.json#cancelScreens; owner 2026-11-29 mockup-v1): the
/// driver's cancel confirm sheet, moved here (Rule 25: file size).
extension _AcceptRideCancelConfirm on _AcceptRideState {
  Widget _cancelConfirmSheet(
    BuildContext sheetContext, {
    required _TripCancellationReason reason,
    required bool nextTrip,
    required bool isOnTrip,
    required bool noShow,
  }) {
    // v0.18.186 (contract.json#cancelScreens, mockup-v1): black and
    // white; the no-show shows the server's fee and the driver's part.
    final fee = _live?.waiting?.noShowFee;
    final share = _noShowDriverShare;
    Widget line(String a, String b, {bool strong = false, bool last = false}) =>
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: last
                ? null
                : const Border(bottom: BorderSide(color: Color(0xFFF0F1F2))),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  a,
                  style: TextStyle(
                    fontSize: strong ? 15 : 14,
                    fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                    color: strong
                        ? const Color(0xFF111111)
                        : const Color(0xFF6B7075),
                  ),
                ),
              ),
              Text(
                b,
                style: TextStyle(
                  fontSize: strong ? 15 : 14,
                  fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                  color: strong
                      ? const Color(0xFF2FBF5B)
                      : const Color(0xFF111111),
                ),
              ),
            ],
          ),
        );
    return _CleanSheet(
      key: const ValueKey<String>('trip-cancellation-confirmation'),
      scrolls: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeepWordsText(
            nextTrip
                ? tr.cancelNextTripQuestion
                : noShow
                ? tr.csDriverNoShowQ
                : isOnTrip
                ? tr.endThisTripEarlyQuestion
                : tr.csDriverCancelThisQ,
            style: _CleanSheet.title,
          ),
          if (!noShow) ...[
            const SizedBox(height: 6),
            Text(tr.csDriverReasonLine(reason.title), style: _CleanSheet.note),
          ],
          if (noShow && (fee != null || share != null)) ...[
            const SizedBox(height: 16),
            Container(
              key: const ValueKey<String>('no-show-amounts'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFEDEEF0), width: 1.5),
              ),
              child: Column(
                children: [
                  if (fee != null)
                    line(
                      tr.csDriverNoShowFee,
                      fee.formattedShort,
                      last: share == null,
                    ),
                  if (share != null)
                    line(
                      tr.rcYouGet,
                      share.formatted,
                      strong: true,
                      last: true,
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (nextTrip)
            _CancelNoteBox(text: tr.yourCurrentTripContinuesNextTrip)
          else if (isOnTrip)
            _CancelNoteBox(text: tr.onlyEndTripAfterYouHave)
          else if (noShow)
            _CancelNoteBox(text: tr.csDriverNoShowNotCounted)
          else
            // Every give-back counts (L-c, owner 2026-11-06).
            _CancelNoteBox(
              text:
                  '${tr.cancelRateEveryCancelCounts} ${tr.csDriverSentToOther}',
            ),
          const SizedBox(height: 18),
          HeightOrMore(
            height: 54,
            child: FilledButton(
              key: noShow
                  ? const ValueKey<String>('confirm-trip-cancellation')
                  : const ValueKey<String>('keep-trip-cancellation'),
              onPressed: () => popOwned(sheetContext, noShow),
              style: FilledButton.styleFrom(
                elevation: 0,
                backgroundColor: const Color(0xFF111111),
                foregroundColor: Colors.white,
                // The same pill; it keeps its corners when it grows.
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(27),
                ),
              ),
              child: ButtonLabel(
                noShow ? tr.csDriverMarkNoShow : tr.keepTrip,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          HeightOrMore(
            height: 46,
            child: TextButton(
              key: noShow
                  ? const ValueKey<String>('keep-trip-cancellation')
                  : const ValueKey<String>('confirm-trip-cancellation'),
              onPressed: () => popOwned(sheetContext, !noShow),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF111111),
              ),
              child: ButtonLabel(
                noShow
                    ? tr.csDriverWaitMore
                    : nextTrip
                    ? tr.cancelNextTrip
                    : isOnTrip
                    ? tr.endTripEarly
                    : tr.cancelTrip,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
