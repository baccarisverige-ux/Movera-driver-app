part of 'accept_ride.dart';

/// Contract v0.18.223 `cardPayments.switchMethod` / `methodLocked`: the
/// rider may change how the ride is paid after booking and DURING the ride
/// (pay in car → card / Apple Pay / Google Pay; the Movera wallet → pay in
/// car). The trip screen reads the method and the cash to collect from the
/// server's newest trip projection (every stream event, poll read and step
/// answer goes there first), never only from what the trip opened with.
extension _AcceptRidePayment on _AcceptRideState {
  /// The server's newest wire `paymentMethod` of this trip (aliases
  /// resolved), or null: the demo, or a projection without it.
  String? get _serverPaymentMethod {
    final projection = _AcceptRideLive(
      this,
    )._liveTrips?.projectionOf(widget.tripId);
    final wire = wirePaymentMethod(projection?['paymentMethod']);
    return wire == null
        ? null
        : ZoneDefaults.paymentMethodAliases[wire] ?? wire;
  }

  /// How the ride is paid now: the server's newest method, else the one
  /// the trip opened with.
  String? get _paymentMethodNow => _serverPaymentMethod ?? widget.paymentMethod;

  /// True while the ride is paid in the car (cash) now.
  bool get _paidByCashNow {
    final server = _serverPaymentMethod;
    return server == null ? widget.paidByCash : server == 'cash';
  }

  /// 'cash', 'card' (card / Apple Pay / Google Pay) or 'other' (wallet).
  String _kind({required bool cash, required String? method}) => cash
      ? 'cash'
      : isCardPaymentMethod(method)
      ? 'card'
      : 'other';

  /// After a trip update: when the method or the server's cash to collect
  /// changed, the screen redraws, the saved trip and the receipt follow,
  /// and a switch to cash or to card is said on the island ("collect X in
  /// cash" with the server's `cashToCollect`, or "Paid by card – collect
  /// nothing"). True when something changed.
  bool _followPaymentSwitch() {
    final cash = _paidByCashNow;
    final method = _paymentMethodNow;
    final kind = _kind(cash: cash, method: method);
    final due = cash
        ? _AcceptRideStateGetters(this)._serverMoney?.cashToCollect
        : null;
    final seen = '$kind|$method|${due?.minorUnits}|${due?.currency}';
    final before = _paymentSeen;
    _paymentSeen = seen;
    // The first update is compared with what the trip opened with.
    final kindBefore =
        before?.split('|').first ??
        _kind(cash: widget.paidByCash, method: widget.paymentMethod);
    if (before == null ? kindBefore == kind : before == seen) return false;
    if (kind != kindBefore && kind == 'cash') {
      _islandNotice = tr.paymentSwitchedToCash(
        _AcceptRideStateGetters(this)._cashToCollect,
      );
      _islandNoticeKey++;
    } else if (kind != kindBefore && kind == 'card') {
      _islandNotice = tr.paidByCardCollectNothing;
      _islandNoticeKey++;
    }
    // The receipt and the saved trip keep the method now.
    final current = _waybills.current;
    if (current != null && current.tripId == widget.tripId) {
      _waybills.beginCurrent(
        current.copyWith(paidByCash: cash, paymentMethod: method),
      );
    }
    unawaited(_rideLifecycle.persistNow());
    return true;
  }
}
