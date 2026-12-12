part of 'accept_ride.dart';

/// The collect amounts the sheet shows while the phone is offline: every
/// number is the server's own field of the trip (`TripProjection`), none
/// is worked out on the phone.
typedef _StoredCollect = ({
  Money cash,
  Money credit,
  String fare,
  Money total,
  Money? wallet,
});

/// Contract v0.18.209 `moveraCredit` (Rules plan/LANE-B-JOB1-STEPS-S2.md
/// D-4, Fable round 3 fix 5 and note): on a pay-in-car trip with a Movera
/// credit the cash to collect is fixed per fare version and stored on the
/// trip at its start, so the trip end shows it even offline; a route change
/// makes a new fare version, whose amount must show on the phone before the
/// trip can be completed. The app never completes with the stored amount:
/// "Payment collected" first asks the server for the CompletePreview and
/// shows it again when it differs.
extension _AcceptRideCredit on _AcceptRideState {
  /// The amount fixed at trip start, when the last complete-preview never
  /// reached the server and the trip carries a Movera credit; else null
  /// (then today's rule: no price the server did not just confirm).
  _StoredCollect? _offlineStoredCollect(LiveTripCommands trips) {
    if (!trips.previewOffline(widget.tripId)) return null;
    final money = _AcceptRideStateGetters(this)._serverMoney;
    final cash = money?.storedCollectWithCredit;
    final credit = money?.moveraCredit;
    if (money == null || cash == null || credit == null) return null;
    final total = money.riderFare;
    final wallet = money.walletApplied;
    // v0.18.209 (moveraCredit.cashDue): cashDue + moveraCredit + wallet
    // part = total exactly. Stored numbers that do not say so are not
    // shown (then today's rule: the server's preview only).
    if (!moveraCreditAddsUp(
      total: total,
      credit: credit,
      wallet: wallet,
      cash: cash,
    )) {
      return null;
    }
    return (
      cash: cash,
      credit: credit,
      fare: money.driverPay?.formatted ?? _fareWithWaiting,
      total: total,
      wallet: wallet,
    );
  }

  /// After the offline sheet: the server's preview now. Null (still
  /// offline or refused): nothing is completed. The caller shows the
  /// preview again unless it asks for exactly the [shown] amounts.
  Future<CompletePreview?> _previewAfterOffline(LiveTripCommands trips) async {
    _stageTransitioning = true;
    try {
      return await _whileStepBusy(() => trips.previewComplete(widget.tripId));
    } finally {
      _stageTransitioning = false;
    }
  }

  static bool _sameAsShown(CompletePreview fresh, _StoredCollect shown) =>
      fresh.cashDue == shown.cash && fresh.moveraCredit == shown.credit;

  /// "Payment collected" on the offline sheet: true when the server's
  /// preview asks for the shown amounts (complete then sends it); false
  /// when the sheet was shown again (a new amount, or still offline).
  Future<bool> _confirmOfflineCollect(
    LiveTripCommands trips,
    _StoredCollect shown,
  ) async {
    final fresh = await _previewAfterOffline(trips);
    if (!mounted) return false;
    if (fresh == null) {
      _AcceptRideLive(this)._showServerRefusal(tr.creditNeedsServer);
      unawaited(_AcceptRideTrip(this)._collectCash());
      return false;
    }
    if (_sameAsShown(fresh, shown)) return true;
    // A new fare version (route change): its amount shows first.
    unawaited(_AcceptRideTrip(this)._collectCash(changed: fresh));
    return false;
  }
}
