part of 'accept_ride.dart';

/// Owner 2026-12-25 (booked-ride-APPROVED.mp4): the time to drive for a
/// booked ride came and its ride opened by itself; this sheet comes over it
/// at the same moment, with a chime and a short vibration of the phone.
extension _AcceptRideBookedStart on _AcceptRideState {
  Future<void> _showBookedStart() async {
    if (_rideLifecycle.terminal) return;
    final time = widget.bookedTime ?? widget.restoredSnapshot?.badgeTime;
    final name = _passengerName;
    rideStartAlert();
    await showRideStartSheet(
      context,
      sheetKey: const ValueKey<String>('booked-start-sheet'),
      picture: 'assets/icons/ride_start/booked_ride.png',
      small: time == null ? tr.g6RuleScheduled : tr.bookedStartSmall(time),
      title: tr.bookedStartTitle,
      line: [
        // A ride without a name says only the place.
        if (name != tr.rider && name != tr.riderDataUnavailable) name,
        rideStartPlace(_pickupAddress),
      ].where((part) => part.trim().isNotEmpty).join(' · '),
      second: tr.bookedStartCancel,
      onSecond: _bookedStartReasons,
    );
  }

  /// "Cancel ride": the reasons of a reservation, over the sheet. "Keep
  /// trip" goes back to the ride.
  Future<void> _bookedStartReasons() async {
    final reason = await showOverRideStart<_TripCancellationReason>(
      context,
      builder: (sheetContext) =>
          _AcceptRideCancelConfirm(this)._cancelReasonsSheet(
            sheetContext,
            reasons: _bookedReasons,
            nextTrip: false,
            isOnTrip: false,
            corner: 0,
            rowHeight: 62,
          ),
    );
    if (!mounted || reason == null) return;
    // After this sheet has gone: the question stands over the ride.
    unawaited(
      Future<void>.microtask(() async {
        if (!mounted || _rideLifecycle.terminal) return;
        await _AcceptRideTripRadar(this)._confirmCancellationReason(
          reason,
          fromReasons: true,
          corner: 0,
          otherReason: _bookedStartReasons,
        );
      }),
    );
  }

  /// He is on the way already, so not "Pickup is too far from me".
  static List<_TripCancellationReason> get _bookedReasons {
    List<CancelReason> of(CancelReasons list) => [
      for (final reason in list.of(CancelReasonGroup.scheduled))
        if (reason.code != 'scheduled_pickup_too_far') reason,
    ];
    final served = of(CancelReasons.current);
    return [
      for (final reason in served.isEmpty ? of(const CancelReasons()) : served)
        _TripCancellationReason(
          code: reason.code,
          // The film's own words; the list before the start keeps its own.
          title: switch (reason.code) {
            'scheduled_cannot_make_time' => tr.bookedStartLateReason,
            'scheduled_vehicle_issue' => tr.cancelReasonNextTripVehicleIssue,
            _ => reason.title,
          },
          subtitle: reason.subtitle,
        ),
    ];
  }
}
