part of 'accept_ride.dart';

/// Contract v0.18.209 `moveraCredit.taximeter` (owner 2026-12-11, Sweden):
/// the full fare keyed in the taximeter as a fixed price before the trip,
/// the payment split rider + "faktura/kredit Movera". The card shows on the
/// accepted / to-pickup / arrived screens and at Start trip; on board only
/// when a route change gave a new fixed price (the re-key line, before
/// completion). The server's numbers only; offline the latest final split
/// the phone kept (`moveraCredit.taximeter.offline`). No field = today's
/// screens.
extension _AcceptRideTaximeter on _AcceptRideState {
  /// The server's split of this trip (kept for the re-key line and for
  /// offline), else the latest final split kept; null for none.
  TaximeterSplit? get _taximeter {
    final split = _AcceptRideStateGetters(this)._serverMoney?.taximeter;
    TaximeterMemory.observe(widget.tripId, split);
    return split ?? TaximeterMemory.lastFinal(widget.tripId);
  }

  /// The card above the primary action, or nothing.
  List<Widget> _taximeterBlock() {
    // cardPayments.methodLocked: a card / Apple Pay / Google Pay ride is
    // never paid in the car: no taximeter split ("collect from the rider").
    if (isCardPaymentMethod(_AcceptRidePayment(this)._paymentMethodNow)) {
      return const [];
    }
    final split = _taximeter;
    if (split == null) return const [];
    final rekey = TaximeterMemory.rekeyTo(widget.tripId, split);
    final beforeTrip =
        _stage == ActiveRideStage.headingToPickup ||
        _stage == ActiveRideStage.waitingForRider;
    if (!beforeTrip && rekey == null) return const [];
    return [
      TaximeterCard(split: split, rekeyTo: rekey, tripId: widget.tripId),
      const SizedBox(height: 10),
    ];
  }
}
