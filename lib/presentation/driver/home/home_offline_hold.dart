part of 'home.dart';

// Job 0.18.176 (owner 2026-11-28, decisions/session-2026-11-06.md end):
// from the start of the radar's go-offline hold the app shows no new
// offer. Offers that arrive are parked here, on the phone, not answered.
// Hold complete: [_DriverHomeState._goOffline] tells the server, which
// withdraws them. Let go, cancelled or backgrounded before 1 s: nothing
// goes to the server and every parked offer still open is shown.
//
// T18 (owner 27 Dec): one tap goes offline, no hold any more, so the pause
// is never on and nothing is parked; the check stays where offers arrive.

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
}
