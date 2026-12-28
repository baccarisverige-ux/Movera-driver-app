import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_commands.dart' show LiveFix;
import 'package:movera/core/live/online_position.dart' show measuredFixOf;
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/safety/pending_sos.dart';
import 'package:movera/core/safety/sos_contacts_sms.dart';

export 'package:movera/core/safety/pending_sos.dart';
export 'package:movera/core/safety/sos_contacts_sms.dart';

/// What the SOS to Movera came to.
enum DriverSosOutcome {
  /// Movera has it: the app shows "SOS sent" (and nothing later).
  sent,

  /// No live trip: the server takes an SOS only during one.
  noTrip,

  /// Every try failed: the driver is told to rely on the 112 call.
  failed,
}

/// The SOS outcome with what the server said about the SMS to the
/// driver's emergency contacts (v0.18.101 §92 `SosReceipt.contactsSms`;
/// null when the answer has none).
class DriverSosResult {
  const DriverSosResult(
    this.outcome, {
    this.contactsSms,
    this.toldByNotice = false,
  });

  final DriverSosOutcome outcome;
  final SosContactsSms? contactsSms;

  /// Review 2026-11-21: a refusal already raised the persistent "SOS not
  /// sent" notice, so the screen shows no second message for it.
  final bool toldByNotice;
}

/// Contract v0.7.0 §15 (owner safety part 1, 2026-10-27): the driver's SOS
/// alerts Movera with `POST /driver/trips/{tripId}/sos` while the phone opens
/// 112. The phone's GPS goes once; one Idempotency-Key per press, kept for
/// every retry, so Movera gets one SOS however often the network drops it.
class DriverSos {
  DriverSos({
    required ApiClient api,
    Future<void> Function(Duration)? sleep,
    DateTime Function()? now,
    PendingSosStore? pending,
  }) : _api = api,
       _sleep = sleep ?? Future<void>.delayed,
       _now = now ?? DateTime.now,
       _pending = pending ?? const PendingSosStore();

  final ApiClient _api;
  final PendingSosStore _pending;

  /// Audit 2026-11-20 item 1: the waits of the background retries of an
  /// SOS that is still not confirmed (the last one repeats, no end).
  static const backgroundDelays = [
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 40),
    Duration(seconds: 60),
  ];

  /// The wait before a kept SOS without a known trip looks up the driver's
  /// trip again, once Movera answered that there is none (or refused the
  /// lookup). A lookup that got no answer waits [backgroundDelays].
  static const refusedDelay = Duration(minutes: 5);

  /// A kept SOS older than this (from its `at`) is not sent any more: a
  /// trip-less SOS must never attach to a later trip. It is logged, dropped
  /// and told to the driver. Contract v0.18.148 `sosPressTime.maxAgeSeconds`
  /// (1800): the server refuses it after this too.
  static const maxAge = Duration(minutes: 30);

  /// Set by the app root: a kept SOS was given up on (too old, refused,
  /// another driver, sign-out) without reaching Movera; the driver is told.
  static void Function()? onExpired;

  /// Bumped by [signedOut]: what began before is never saved or posted.
  static int _generation = 0;

  /// The SOS whose POST is on its way, and whether sign-out dropped it.
  static String? _inFlightKey;
  static bool _inFlightDropped = false;

  /// One background retry loop per app run.
  static Future<void>? _retrying;

  /// The [_generation] [_retrying] was started in: after a sign-out a new
  /// SOS never joins the ending loop of before (as the rider app).
  static int _retryingGeneration = -1;

  /// The phone storage writes of the SOS, in order; the send never waits
  /// for them (the POST goes out at once).
  static Future<void> _writes = Future<void>.value();

  static void _store(Future<void> Function() write) {
    _writes = _writes.then((_) => write()).catchError((Object _) {});
  }

  @visibleForTesting
  static Future<void> get writesDone => _writes;

  @visibleForTesting
  static Future<void> resetForTesting() async {
    await _writes;
    await _retrying?.catchError((Object _) {});
    _retrying = null;
    _inFlightKey = null;
    _inFlightDropped = false;
  }

  final Future<void> Function(Duration) _sleep;
  final DateTime Function() _now;

  static const profilePath = '/api/v1/driver/profile';

  /// Waits between tries when the SOS did not get through.
  static const retryDelays = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  static String _key() => 'sos-${ApiClient.randomKey()}';

  /// The SOS body's position from a contract `GeoFix`; null without one.
  static Map<String, Object?>? positionOf(LiveFix? fix) {
    final lat = fix?['lat'];
    final lng = fix?['lng'];
    if (lat is! num || lng is! num) return null;
    final accuracy = fix?['accuracy'];
    final at = fix?['measuredAt'];
    return {
      'lat': lat,
      'lng': lng,
      // 0: the phone did not say how wide it is.
      if (accuracy is num && accuracy > 0) 'accuracyM': accuracy,
      'at': at is String ? at : DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// Sends the SOS for [tripId] (or the trip the server holds for this
  /// driver when null) with [fix], the phone's last GPS.
  Future<DriverSosOutcome> send({String? tripId, LiveFix? fix}) async =>
      (await sendWithReceipt(tripId: tripId, fix: fix)).outcome;

  /// [send], with the receipt's `contactsSms` (v0.18.101 §92).
  Future<DriverSosResult> sendWithReceipt({
    String? tripId,
    LiveFix? fix,
  }) async {
    const noTrip = DriverSosResult(DriverSosOutcome.noTrip);
    const failed = DriverSosResult(DriverSosOutcome.failed);
    final key = _key();
    final body = <String, Object?>{
      'at': _now().toUtc().toIso8601String(),
      if (positionOf(fix) case final position?) 'position': position,
    };
    var id = tripId;
    // Kept before the first try: an app killed or a network lost now
    // still sends it later (audit 2026-11-20 item 1). Tied to the driver
    // signed in at press time (read in the queued write, so the POST
    // never waits for it).
    String? driver;
    final generation = _generation;
    Future<void> keep(String? trip) async {
      // Signed out since the press: never saved again.
      if (generation != _generation) return;
      driver ??= await _pending.owner();
      if (generation != _generation) return;
      await _pending.save(
        PendingSos(key: key, tripId: trip, body: body, driverId: driver),
      );
    }

    _store(() => keep(id));
    for (var attempt = 0; ; attempt++) {
      try {
        if (id == null) {
          try {
            id = await _activeTripId();
          } on ApiError catch (error) {
            // Only a 404 means no trip; any other profile trouble (403,
            // 401, 5xx, network) keeps the SOS and tries again.
            if (error.statusCode == 404) {
              _store(() => _pending.clear(key));
              return noTrip;
            }
            if (attempt >= retryDelays.length || !_retryable(error)) {
              DriverLog.warn('sos trip unknown: ${error.code}', name: 'safety');
              _retryLater();
              return failed;
            }
            await _sleep(retryDelays[attempt]);
            continue;
          }
          if (id == null) {
            _store(() => _pending.clear(key));
            return noTrip;
          }
          // The trip it is for, kept: a later retry still finds it.
          final trip = id;
          _store(() => keep(trip));
        }
        // Signed out since the press: an SOS of before is never posted.
        if (generation != _generation) return failed;
        _inFlightKey = key;
        final Map<String, dynamic> receipt;
        try {
          receipt = await _api.post(
            '/api/v1/driver/trips/${Uri.encodeComponent(id)}/sos',
            body: body,
            idempotencyKey: key,
          );
        } finally {
          if (_inFlightKey == key) _inFlightKey = null;
          _inFlightDropped = false;
        }
        _store(() => _pending.clear(key));
        return DriverSosResult(
          DriverSosOutcome.sent,
          contactsSms: SosContactsSms.fromJson(receipt['contactsSms']),
        );
      } on ApiError catch (error) {
        if (error.statusCode == 404) {
          _store(() => _pending.clear(key));
          return noTrip;
        }
        if (error.statusCode == 409) {
          // Contract v0.18.148 (sosPressTime): the server judges an SOS
          // of an ended trip by its press time `at`, so a 409 (pressed
          // outside the trip, too old, not live) is a
          // final refusal: dropped, and the driver is told "SOS not sent,
          // call 112" (owner 2026-11-20 "after 30 min or any refusal").
          DriverLog.warn(
            'sos refused: ${error.reason ?? error.code}',
            name: 'safety',
          );
          _store(() => _pending.clear(key));
          onExpired?.call();
          return const DriverSosResult(
            DriverSosOutcome.failed,
            toldByNotice: true,
          );
        }
        if (!keepTrying(error)) {
          _store(() => _pending.clear(key));
          DriverLog.warn('sos not sent: ${error.code}', name: 'safety');
          return failed;
        }
        if (attempt >= retryDelays.length) {
          DriverLog.warn('sos not sent yet: ${error.code}', name: 'safety');
          _retryLater();
          return failed;
        }
      } catch (error) {
        if (attempt >= retryDelays.length) {
          DriverLog.warn(
            'sos not sent yet: ${error.runtimeType}',
            name: 'safety',
          );
          _retryLater();
          return failed;
        }
      }
      await _sleep(retryDelays[attempt]);
    }
  }

  void _retryLater() => unawaited(
    retryPending().catchError((Object error) {
      DriverLog.warn('sos retry stopped: ${error.runtimeType}', name: 'safety');
    }),
  );

  /// Sends the kept SOS again, with the same key and body (its press time
  /// `at` unchanged), with growing waits, until Movera confirms it, refuses
  /// it, or it is [maxAge] old (contract v0.18.148 sosPressTime). Called
  /// after a failed press and on app start; a second call while one runs
  /// joins it, unless that one is from before a sign-out.
  Future<void> retryPending() {
    final running = _retrying;
    if (running != null && _retryingGeneration == _generation) return running;
    late final Future<void> loop;
    loop = _retryLoop().whenComplete(() {
      if (identical(_retrying, loop)) _retrying = null;
    });
    _retrying = loop;
    _retryingGeneration = _generation;
    return loop;
  }

  Future<void> _retryLoop() async {
    final generation = _generation;
    Future<void> shortWait(int attempt) {
      final last = backgroundDelays.length - 1;
      return _sleep(backgroundDelays[attempt < last ? attempt : last]);
    }

    for (var attempt = 0; ; attempt++) {
      await _writes;
      // Signed out meanwhile: the SOS of before is gone, the loop stops.
      if (generation != _generation) return;
      final sos = await _pending.read();
      if (sos == null) return;
      final at = DateTime.tryParse('${sos.body['at']}');
      if (at == null || _now().difference(at) > maxAge) {
        await _giveUp(sos, 'kept sos too old, dropped');
        return;
      }
      // Whose phone it is now: an SOS of another driver (a sign-out and a
      // new sign-in) is never sent, also not to his trip.
      final me = await _pending.owner();
      if (sos.driverId != null && me != null && sos.driverId != me) {
        await _giveUp(sos, 'kept sos of another driver, dropped');
        return;
      }
      var id = sos.tripId;
      if (id == null) {
        // Only the driver who pressed it may look up his own trip; an SOS
        // of unknown driver waits for its age instead.
        if (sos.driverId == null || me != sos.driverId) {
          await _sleep(refusedDelay);
          continue;
        }
        try {
          id = _idOf((await _api.get(profilePath))['activeTripId']);
        } on ApiError catch (error) {
          // A profile read that fails never drops the SOS. Refused (403): as
          // no trip. No answer, or a server or sign-in trouble: soon again.
          if (keepTrying(error)) {
            await shortWait(attempt);
            continue;
          }
        } catch (_) {
          await shortWait(attempt);
          continue;
        }
        if (id == null) {
          await _sleep(refusedDelay);
          continue;
        }
      }
      if (generation != _generation) return;
      try {
        _inFlightKey = sos.key;
        try {
          await _api.post(
            '/api/v1/driver/trips/${Uri.encodeComponent(id)}/sos',
            body: sos.body,
            idempotencyKey: sos.key,
          );
        } catch (_) {
          // Dropped by a sign-out while it was on its way, and it did not
          // get through: now the driver is told.
          if (_inFlightDropped) onExpired?.call();
          if (generation != _generation) return;
          rethrow;
        } finally {
          _inFlightKey = null;
          _inFlightDropped = false;
        }
        await _pending.clear(sos.key);
        DriverLog.info('pending sos sent', name: 'safety');
        return;
      } on ApiError catch (error) {
        // Contract v0.18.148 (sosPressTime): any refusal (409 any reason,
        // 404, 403, 400) is final: dropped and told to the driver.
        if (error.statusCode == 409 ||
            error.statusCode == 404 ||
            !keepTrying(error)) {
          await _giveUp(sos, 'kept sos refused: ${error.code}');
          return;
        }
      } catch (_) {
        // Network or storage trouble: try again after the wait.
      }
      await shortWait(attempt);
    }
  }

  /// Owner 2026-11-20 "Show 'SOS not sent'": every kept SOS given up on
  /// is told to the driver (existing text safetySosNotSent).
  Future<void> _giveUp(PendingSos sos, String why) async {
    DriverLog.warn(why, name: 'safety');
    await _pending.clear(sos.key);
    onExpired?.call();
  }

  /// Sign-out (and before another driver signs in): a kept SOS is told to
  /// the driver as not sent and dropped from this phone.
  static Future<void> signedOut({PendingSosStore? store}) {
    _generation++;
    final pending = store ?? const PendingSosStore();
    // In the write queue: a save of a press still running lands first and
    // is then dropped too; nothing saves it again after.
    final done = Completer<void>();
    _store(() async {
      try {
        final sos = await pending.read();
        if (sos == null) return;
        DriverLog.warn('kept sos dropped at sign-out', name: 'safety');
        await pending.clear(sos.key);
        // On its way now: told only if it then fails (a success is not
        // "not sent").
        if (sos.key == _inFlightKey) {
          _inFlightDropped = true;
        } else {
          onExpired?.call();
        }
      } finally {
        done.complete();
      }
    });
    return done.future;
  }

  static String? _idOf(Object? id) =>
      id is String && id.trim().isNotEmpty ? id : null;

  /// Not given up on: a network or server trouble, or a sign-in to renew.
  static bool keepTrying(ApiError error) =>
      _retryable(error) || error.statusCode == 401 || error.statusCode == 408;

  Future<String?> _activeTripId() async {
    final profile = await _api.get(profilePath);
    final id = profile['activeTripId'];
    return id is String && id.trim().isNotEmpty ? id : null;
  }

  /// Review 2026-11-21: any 408, 429 or 5xx (also a bare 429 from a proxy
  /// with no JSON code) is retried, never taken as a refusal.
  static bool _retryable(ApiError error) =>
      error.isRetryable ||
      error.code == ApiError.network ||
      error.code == ApiError.timeout ||
      error.code == 'rate_limited' ||
      error.code == 'unavailable' ||
      (error.statusCode != null && error.statusCode! >= 500);

  /// The position an SOS and a Ride Check report carry: the newest one the
  /// phone or the browser gave, with the time it was really measured (a
  /// browser sends a held position again stamped now, up to 30 minutes later).
  static LiveFix? lastPlaceOf(LiveDriverServices live) =>
      live.reporter.newestMeasuredFix;

  /// The SOS from the app: the live build sends it with [lastPlaceOf] (or a
  /// fresh position); the demo, which has no server, answers
  /// sent so it shows what drivers see.
  static Future<DriverSosOutcome> fromApp() async =>
      (await fromAppWithReceipt()).outcome;

  /// [fromApp] with the receipt's `contactsSms`; the demo has none (so
  /// "SOS sent" alone, as before).
  static Future<DriverSosResult> fromAppWithReceipt() async {
    final live = LiveDriverServices.instance;
    if (live == null) return const DriverSosResult(DriverSosOutcome.sent);
    final fix =
        lastPlaceOf(live) ??
        measuredFixOf(
          await live.reporter.freshFix().timeout(
            const Duration(seconds: 3),
            onTimeout: () => null,
          ),
        );
    return DriverSos(api: live.api).sendWithReceipt(fix: fix);
  }
}
