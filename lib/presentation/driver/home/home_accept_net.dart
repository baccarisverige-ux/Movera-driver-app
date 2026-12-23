part of 'home.dart';

final _acceptNets = Expando<_AcceptNet>('acceptNet');

class _AcceptNet {
  VoidCallback? stop;

  /// The newest Accept's round of asks; an older round ends.
  int round = 0;
}

/// L-ACCEPT-HANG-4S (supervisor 2026-12-23), the second net. An Accept that
/// ended as gone or "No connection" can still have been won: its answer, or
/// the Accept itself, was late on a bad line. Home then asks the server for
/// his current trip (`GET /driver/profile`, `activeTripId`; the trip itself
/// is read only when there is one), and once more after a few seconds, and
/// opens it.
extension _HomeAcceptNet on _DriverHomeState {
  static const _again = Duration(seconds: 4);

  /// An ask the server did not answer does not count: it is made again, the
  /// wait doubled up to 32 s, this many times at most.
  static const _mostUnanswered = 6;
  static const _mostOpenings = 10;

  void _startAcceptNet() {
    final dispatch = _dispatch;
    if (dispatch is! ApiDispatchRepository) return;
    void ask() => unawaited(_askTripAfterAccept(dispatch));
    dispatch.acceptNotWon.addListener(ask);
    (_acceptNets[this] = _AcceptNet()).stop = () =>
        dispatch.acceptNotWon.removeListener(ask);
  }

  void _stopAcceptNet() => _acceptNets[this]?.stop?.call();

  Future<void> _askTripAfterAccept(ApiDispatchRepository dispatch) async {
    final net = _acceptNets[this]!;
    final round = ++net.round;
    final won = dispatch.acceptsWon;
    // No newer Accept (its own end decides), no trip on screen or about to
    // open, and not while the start of the app looks for his trip itself.
    bool mayOpen() =>
        mounted &&
        net.round == round &&
        dispatch.acceptsUnderWay == 0 &&
        dispatch.acceptsWon == won &&
        _recoveryResolved &&
        _driverSession.activeTripId == null &&
        !_coveredByTrip &&
        _claimedHomeOffer == null;
    var wait = Duration.zero;
    var answered = 0, unanswered = 0;
    while (answered < 2 && unanswered < _mostUnanswered) {
      await Future<void>.delayed(wait);
      if (!mayOpen()) return;
      final trip = await _HomeLive(this)._serverActiveTrip();
      if (!mayOpen()) return;
      if (trip != null) {
        // Opened from what was read: the line may be down again. Another
        // page's own move can swallow it, so it is tried until it is there.
        for (var i = 0; i < _mostOpenings && mayOpen(); i++) {
          _openTripOfLostAccept(trip);
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        return;
      }
      if (_tripReadFailed[this] ?? false) {
        wait = _again * (1 << unanswered.clamp(0, 3));
        unanswered++;
      } else {
        wait = _again;
        answered++;
      }
    }
  }

  /// The rider waits: a page or a sheet over Home closes, as for a new
  /// Exclusive offer, and the trip opens the way a restored one does.
  void _openTripOfLostAccept(PersistedActiveRide trip) {
    // Its Exclusive card may be counting down again after "No connection":
    // it goes, and is not a miss.
    if (_outsideRadarOffer?.tripId == trip.tripId) {
      _HomeOfferRadar(this)._dismissOutsideRadarOffer();
    }
    final home = ModalRoute.of(context);
    if (home != null && !home.isCurrent) {
      Navigator.of(context).popUntil((route) => route == home);
    }
    _openRestoredRide(widget.activeRideRepository, trip);
  }
}
