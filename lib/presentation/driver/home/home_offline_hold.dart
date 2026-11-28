part of 'home.dart';

// Job 0.18.176 (owner 2026-11-28, decisions/session-2026-11-06.md end):
// from the start of the radar's go-offline hold the app shows no new
// offer. Offers that arrive are parked here, on the phone, not answered.
// Hold complete: [_DriverHomeState._goOffline] tells the server, which
// withdraws them. Let go, cancelled or backgrounded before 1 s: nothing
// goes to the server and every parked offer still open is shown.

/// The pause lasts only while the finger is down (RadarHoldOff always
/// ends it: release, cancel, background, dispose or its watchdog).
class _OfflineHoldPause {
  bool active = false;
  final List<({_HomeDirectOffer offer, bool outside})> parked = [];
}

/// One pause per Home state (kept out of home.dart: its size budget).
final _offlineHolds = Expando<_OfflineHoldPause>('offline-hold');

extension _HomeOfflineHold on _DriverHomeState {
  _OfflineHoldPause get _offlineHold =>
      _offlineHolds[this] ??= _OfflineHoldPause();

  bool get _offlineHoldActive => _offlineHold.active;

  void _parkDuringHold(_HomeDirectOffer offer, {required bool outside}) {
    if (_offlineHold.parked.any((item) => item.offer.id == offer.id)) return;
    _offlineHold.parked.add((offer: offer, outside: outside));
  }

  void _offerPauseOn() => _offlineHold.active = true;

  /// [completed]: the hold filled and [_confirmGoOffline] runs right
  /// after. Offline then: the parked offers are dropped (the server
  /// withdraws them). Still online (a claim in flight kept him online):
  /// they are shown like after an early release.
  void _offerPauseOff(bool completed) {
    if (!_offlineHold.active) return;
    _offlineHold.active = false;
    if (completed) {
      scheduleMicrotask(_replayParked);
    } else {
      _replayParked();
    }
  }

  /// Each parked offer goes through the normal path, only while it is
  /// still open (live: still listed by dispatch and before `expiresAt`).
  void _replayParked() {
    if (_offlineHold.active) return; // a new hold parks them again
    final parked = List.of(_offlineHold.parked);
    _offlineHold.parked.clear();
    if (!mounted || !_isOnline) return;
    final now = DateTime.now();
    for (final item in parked) {
      if (LiveDriverServices.active) {
        final open = _latestDispatchOffers
            .where((o) => o.id == item.offer.id)
            .firstOrNull;
        final until = open?.expiresAt;
        if (open == null || (until != null && !until.isAfter(now))) continue;
      }
      if (item.outside) {
        unawaited(_HomeOfferRadar(this)._showOutsideRadarOffer(item.offer));
      } else {
        _HomeOfferRadar(this)._showRadarHomeOffer(item.offer);
      }
    }
  }
}
