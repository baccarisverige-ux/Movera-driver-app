part of 'accept_ride.dart';

final _lostAnswers = Expando<_LostAnswer>('lostAnswer');

class _LostAnswer {
  VoidCallback? stop;
  Timer? again;

  /// A read is under way.
  bool asking = false;
  int reads = 0;

  /// The driver's own end of the trip that got no answer: when the server
  /// did it after all, the trip ends here as with its answer.
  _TripCancellationReason? cancel;
  bool complete = false;
}

/// A step without an answer (a bad line): the server may have done it or
/// not. The trip is read, now and again until it is known, and the screen
/// goes where the server is; nothing is sent again by itself but the second
/// half of a Start whose first half the server has, and only when that Start
/// is what got no answer.
extension _AcceptRideLostAnswer on _AcceptRideState {
  static const _again = Duration(seconds: 4);

  _LostAnswer get _lost => _lostAnswers[this] ??= _LostAnswer();

  void _watchLostAnswers() {
    final answers = _liveTrips?.lostAnswers;
    if (answers == null) return;
    answers.addListener(_askLostAnswer);
    _lost.stop = () => answers.removeListener(_askLostAnswer);
  }

  /// The page goes: it reads its trip no more.
  void _stopFollowing() {
    _followPoll?.cancel();
    _lost.stop?.call();
    _lost.again?.cancel();
  }

  /// Back to the front, or a new lost answer: asked at once.
  void _askLostAnswer() {
    _lost.reads = 0;
    unawaited(_readLostAnswer());
  }

  Future<void> _readLostAnswer() async {
    final lost = _lost;
    lost.again?.cancel();
    final trips = _liveTrips;
    bool open() =>
        mounted &&
        !_rideLifecycle.terminal &&
        !_liveUpdatesPaused &&
        (trips?.isUnanswered(widget.tripId) ?? false);
    if (lost.asking || !open()) return;
    lost.asking = true;
    try {
      final startLost = trips?.startUnanswered(widget.tripId) ?? false;
      await _AcceptRideLive(this)._followTickMoved(always: true);
      if (!mounted || trips == null) return;
      if (!trips.isUnanswered(widget.tripId)) {
        final status = TripStatusWire.tryParse(trips.statusOf(widget.tripId));
        // Read, and the trip goes on: his cancel or finish was not done. A
        // later end is somebody else's.
        if (!_rideLifecycle.terminal &&
            _pendingProjection == null &&
            status?.isTerminal == false) {
          lost
            ..cancel = null
            ..complete = false;
        }
        if (status == TripStatus.riderOnboard) {
          if (startLost && trips.startSentLast(widget.tripId)) {
            await _AcceptRideLive(
              this,
            )._serverStep((trips) => trips.start(widget.tripId));
          } else if (!_rideLifecycle.terminal) {
            // His last press was another step: the screen goes where the
            // server is, also past the phone's own half of that Start.
            _AcceptRideLive(
              this,
            )._pollMoved(status!, trips.projectionOf(widget.tripId));
          }
        }
      }
    } finally {
      lost.asking = false;
    }
    if (!open()) return;
    lost.again = Timer(
      _again * (1 << math.min(lost.reads++, 2)),
      () => unawaited(_readLostAnswer()),
    );
  }

  /// The driver's own cancel or no-show that got no answer, when [status]
  /// is where it takes the trip: the server did it. Forgotten when the trip
  /// goes on.
  _TripCancellationReason? _ownLostEnd(TripStatus status) {
    final reason = _lost.cancel;
    if (reason == null) return null;
    final noShow = reason.code == CancelReasons.current.noShow.code;
    final his = noShow
        ? status == TripStatus.noShow
        : status.isReleasedToDispatch || status == TripStatus.cancelledByDriver;
    _lost.cancel = null;
    return his ? reason : null;
  }
}
