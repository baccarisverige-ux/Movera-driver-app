import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_location_share.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The driver's "Share my location" (contract `liveLocation`; owner
/// 2026-12-24: on by default). From the accept until the pickup his live
/// point goes to the rider by itself, also while another app is in front:
/// it uses the position the phone already reports with
/// ([LiveLocationReporter]), and never asks the GPS itself.
///
/// It follows the driver's trip as the server last told it, not a screen, so
/// it comes back after a restart and stops at pickup, cancel and end. The
/// switch turns it off for one ride; that is kept on the phone.
class DriverLocationShare extends ChangeNotifier {
  DriverLocationShare({
    required ApiClient api,
    required String? Function(Set<String> except) trip,
    required LivePoint? Function() point,
  }) : _api = api,
       _tripNow = trip,
       _point = point;

  /// The one of the app: [trips] says which ride, [reporter] has the place.
  DriverLocationShare.live(
    ApiClient api,
    LiveTripCommands trips,
    LiveLocationReporter reporter,
  ) : this(
        api: api,
        trip: trips.tripBeforePickup,
        point: () =>
            freshLivePoint(reporter.heldFix) ??
            freshLivePoint(reporter.lastFix),
      );

  /// The rides he switched it off for (the last [_offLimit] trip ids).
  static const offKey = 'live_location_off_trips';
  static const _offLimit = 10;

  /// After a refusal without a time of its own (a busy server, a session
  /// that cannot be renewed now).
  static const refusedWait = Duration(seconds: 30);

  /// The longest wait between two tries.
  static const longestWait = Duration(seconds: 60);

  final ApiClient _api;
  final String? Function(Set<String> except) _tripNow;
  final LivePoint? Function() _point;

  String? _trip;
  bool _on = true;
  bool? _allowed;

  /// The zone's `liveLocation.sendEverySeconds`, from the server's answers.
  Duration _every = const Duration(seconds: 8);

  /// Rides the server said are past sharing.
  final Set<String> _over = {};
  List<String>? _off;
  Timer? _timer;
  bool _busy = false;
  bool _tellOff = false;

  /// Off is on its way to the server, or failed: it is said again, at the
  /// pace of every other failed call, until the server has answered.
  bool _offUnanswered = false;

  /// The phone had no good place (just started, a garage): it waits.
  bool _waitsForPlace = false;
  int _noAnswer = 0;
  bool _disposed = false;

  /// The ride it runs for; null: none before its pickup.
  String? get tripId => _trip;

  /// The switch.
  bool get on => _on;

  /// Whether the zone allows it; null until the server answered.
  bool? get allowed => _allowed;

  /// The driver's trips changed, or the phone reported its position: the ride
  /// before its pickup, if another one, or the place it waited for.
  void sync() {
    final next = _tripNow(_over);
    if (next != _trip) {
      _begin(next);
    } else if (!_waitsForPlace) {
      return;
    }
    if (next != null) unawaited(_send());
  }

  void _begin(String? trip) {
    _timer?.cancel();
    _timer = null;
    _trip = trip;
    _on = true;
    _allowed = null;
    _tellOff = false;
    _offUnanswered = false;
    _waitsForPlace = false;
    _noAnswer = 0;
    _tell();
  }

  /// The switch, by hand: for this ride only.
  void set(bool on) {
    final trip = _trip;
    if (trip == null || on == _on) return;
    _on = on;
    _tellOff = !on;
    if (on) _offUnanswered = false;
    unawaited(_keep(trip, off: !on));
    _tell();
    unawaited(_send());
  }

  /// Signed out: nothing more goes out.
  void reset() {
    _over.clear();
    _off = null;
    _begin(null);
  }

  Future<void> _send() async {
    if (_busy || _disposed) return;
    _timer?.cancel();
    _timer = null;
    final now = _tripNow(_over);
    if (now != _trip) _begin(now);
    final trip = _trip;
    if (trip == null) return;
    _busy = true;
    _waitsForPlace = false;
    Duration? wait = _every;
    try {
      // Not before it is known whether he switched it off for this ride.
      final off = _off ??= await _readOff();
      if (trip != _trip) return;
      if (_allowed == null && off.contains(trip) && _on) {
        _on = false;
        _tell();
      }
      final Map<String, Object?> body;
      if (_on) {
        final at = _point();
        if (at == null) {
          // No timer: the next position report wakes it ([sync]).
          _waitsForPlace = true;
          wait = null;
          if (_allowed != null) return;
          // Asked once without a place, so the switch does not wait for it.
          body = const {'sharing': false};
        } else {
          body = {
            'sharing': true,
            'lat': at.point.latitude,
            'lng': at.point.longitude,
            if (at.accuracyM != null) 'accuracyM': at.accuracyM,
          };
        }
      } else {
        // Off: said once. After a restart also once, to learn whether the
        // zone allows it at all (then there is a switch to show).
        if (!_tellOff && !_offUnanswered && _allowed != null) return;
        _tellOff = false;
        _offUnanswered = true;
        body = const {'sharing': false};
      }
      final answer = await _api.put(
        '/api/v1/trips/${Uri.encodeComponent(trip)}/live-location',
        body: body,
        requireSession: true,
      );
      if (trip != _trip) return;
      _offUnanswered = false;
      _noAnswer = 0;
      final every = answer['sendEverySeconds'];
      if (every is int && every >= 5 && every <= 10) {
        _every = Duration(seconds: every);
      }
      wait = _waitsForPlace ? null : _every;
      if (_allowed != true) {
        _allowed = true;
        _tell();
      }
    } on ApiError catch (error) {
      if (trip != _trip) return;
      final status = error.statusCode;
      if (error.reason == 'live_location_not_active' ||
          status == 403 ||
          status == 404) {
        // Past the pickup, or not his ride any more.
        _over.add(trip);
      } else if (status == 409) {
        _allowed = false;
        _offUnanswered = false;
        _waitsForPlace = false;
        wait = null;
        _tell();
      } else {
        wait = status == null
            ? _afterNoAnswer()
            : _atMost(error.retryAfter ?? refusedWait);
      }
    } catch (error) {
      DriverLog.warn('live place not sent: ${error.runtimeType}', name: 'live');
      if (trip == _trip) wait = _afterNoAnswer();
    } finally {
      _busy = false;
      _next(trip, wait);
    }
  }

  /// No network: one try at the normal pace, then 16, 32, 60 s.
  Duration _afterNoAnswer() =>
      _atMost(_every * (1 << (_noAnswer++).clamp(0, 3)));

  static Duration _atMost(Duration wait) =>
      wait > longestWait ? longestWait : wait;

  void _next(String was, Duration? wait) {
    if (_disposed) return;
    if (_trip != was || _tellOff || _over.contains(was)) {
      // Another ride, or the switch, came while it was sending.
      unawaited(_send());
      return;
    }
    if (wait == null && _waitsForPlace && _point() != null) {
      // The place came while it asked.
      unawaited(_send());
      return;
    }
    // Zone off, or switched off and known: nothing left to do, no timer.
    if (wait == null || (!_on && !_offUnanswered && _allowed != null)) return;
    _timer?.cancel();
    _timer = Timer(wait, () => unawaited(_send()));
  }

  Future<List<String>> _readOff() async => [
    ...?(await SharedPreferences.getInstance()).getStringList(offKey),
  ];

  Future<void> _keep(String trip, {required bool off}) async {
    final ids = [...?_off?.where((id) => id != trip), if (off) trip];
    _off = ids.length > _offLimit ? ids.sublist(ids.length - _offLimit) : ids;
    try {
      await (await SharedPreferences.getInstance()).setStringList(
        offKey,
        _off!,
      );
    } catch (error) {
      DriverLog.warn('share choice not kept: ${error.runtimeType}');
    }
  }

  /// Not at once: a trip can be read while a page is being built.
  void _tell() => scheduleMicrotask(() {
    if (!_disposed) notifyListeners();
  });

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
