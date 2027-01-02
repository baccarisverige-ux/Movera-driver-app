part of 'live_driver_services.dart';

/// Whether the server's side of the last Go online or Go offline is open.
class _LostPresence {
  bool open = false;

  /// The app is closing this: no answer is waited for any more.
  bool closed = false;
  Timer? again;
  int asks = 0;

  /// An answer, or a read of the profile, said how it is.
  void known() {
    open = false;
    asks = 0;
    again?.cancel();
  }
}

/// A Go online or Go offline without an answer (a bad line): the server may
/// have done it or not. While the app shows offline it is asked until it
/// answers, and set offline when it holds him online: nobody is offered
/// rides he does not see. Without a card or a word: he was told.
extension _LivePresenceOffline on LivePresence {
  /// Sets the server offline while [when] holds for the profile's status;
  /// [sent]: this phone did.
  Future<({Map<String, dynamic> profile, bool sent})> _postOffline(
    Map<String, dynamic> profile, {
    required bool Function(Object? status) when,
  }) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      if (!when(profile['onlineStatus'])) break;
      try {
        profile = await _api.post(
          LivePresence.availabilityPath,
          body: {
            'expectedVersion': profile['version'],
            'onlineStatus': 'offline',
          },
        );
        return (profile: profile, sent: true);
      } on ApiError catch (error) {
        final current = error.projection;
        if (error.code != 'version_mismatch' || current == null) rethrow;
        profile = current;
      }
    }
    return (profile: profile, sent: false);
  }

  void _noAnswer(Object error) {
    if (_lost.closed || error is! ApiError || !error.isUnanswered) return;
    _lost.open = true;
    _askLostLater();
  }

  void _askLostLater() {
    _lost.again?.cancel();
    _lost.again = Timer(
      Duration(seconds: 4 << math.min(_lost.asks++, 4)),
      _askLost,
    );
  }

  void _askLost() {
    if (_lost.open) unawaited(_serial(_settleLost));
  }

  Future<void> _settleLost() async {
    // A new Go online answers it itself; a trip is never touched.
    if (_lost.open && !_wantOnline && !onTrip) {
      try {
        final (:profile, sent: _) = await _postOffline(
          await _api.get(LivePresence.profilePath),
          when: (status) => !_wantOnline && !onTrip && status == 'online',
        );
        final status = profile['onlineStatus'];
        if (status == 'offline') serverOnline = false;
        if (status != 'online') _lost.known();
      } catch (error) {
        DriverLog.warn(
          'offline not settled: ${LivePresence._detail(error)}',
          name: 'live',
        );
        // Signed out, or refused: asking again changes nothing.
        if (error is ApiError && !error.isRetryable) _lost.known();
      }
    }
    if (_lost.open && !_lost.closed) _askLostLater();
  }
}
