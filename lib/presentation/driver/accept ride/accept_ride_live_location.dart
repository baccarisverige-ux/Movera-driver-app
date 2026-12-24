part of 'accept_ride.dart';

/// Contract v0.18.144 (owner 2026-11-20): "Anna is sharing her location (12 m
/// from pickup)" until the rider is on board. The driver's own switch is not
/// on the ride sheet (owner 2026-12-23, decision 319).
extension _AcceptRideLiveLocation on _AcceptRideState {
  Widget _riderLocationLine() {
    final api = LiveDriverServices.instance?.api;
    if (api == null || _stage == ActiveRideStage.onTrip) {
      return const SizedBox.shrink();
    }
    return DriverLiveLocationCard(
      key: ValueKey<String>('live-location-${widget.tripId}'),
      api: api,
      withSwitch: false,
      tripId: widget.tripId,
      riderName: _riderName,
      pickup: GeoPoint(_pickupPosition.latitude, _pickupPosition.longitude),
      // Only a real, recent GPS fix the phone sent (never the screen's
      // start point, which may be the pickup itself).
      position: () =>
          freshDriverPoint(LiveDriverServices.instance?.reporter.lastFix),
    );
  }
}
