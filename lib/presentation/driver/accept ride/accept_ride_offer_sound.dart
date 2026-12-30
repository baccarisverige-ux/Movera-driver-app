part of 'accept_ride.dart';

/// Owner 2026-12-29 ("Yeah, make a sound like a normal like ride"; Fable
/// offers report MEDIUM 2): the on-trip Exclusive offer (the next-trip
/// card) rings and vibrates exactly like an Exclusive offer on Home: the
/// same [RadarOfferSound] (the Movera offer sound, looped) and one
/// [OfferVibration.forNewOffer] per new offer while the driver's Vibrate
/// setting is on (G4-E6, contract `driverOffers.push.rule`).
///
/// New Year design 23: it rings until Accept or No, or until the offer is
/// gone (run out, withdrawn); a tap elsewhere does not stop it. Design 24:
/// while the app is away the server's push rings (`offerPush.ts`, kind
/// exclusive = sound "offer"), so the trip screen's own sound pauses while
/// the trip is hidden or covered ([_offersHeld]) and the same offer rings
/// again when it is back.
extension _AcceptRideOfferSound on _AcceptRideState {
  /// After the next frame: the build may have changed the card.
  void _syncOfferSound() {
    if (_offerSoundQueued) return;
    _offerSoundQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _offerSoundQueued = false;
      _syncOfferSoundNow();
    });
  }

  /// Now: the app went away or came back, or a route or the menu covers
  /// the trip (no frame may come while hidden).
  void _syncOfferSoundNow() {
    if (!mounted) return;
    if (_onTripRadarState == _OnTripRadarState.matching) {
      // Accept sent: quiet (NY-23).
      _offerSound.silence();
      return;
    }
    final card = _nextTripRadarOffer;
    if (card == null || _onTripRadarState != _OnTripRadarState.offerAvailable) {
      // No offer up (No, run out, withdrawn, trip over): quiet, and the
      // next offer rings again.
      _offerSound.sync(const <String>[]);
      return;
    }
    if (_offersHeld) {
      _offerSound.pause();
      return;
    }
    _offerSound.sync([card.serverOfferId ?? card.id]);
  }
}
