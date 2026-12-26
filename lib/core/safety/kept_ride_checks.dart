import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A Ride check report Movera has not confirmed yet, kept on the phone so it
/// is sent again after a network loss or an app restart (as `PendingSos`).
class KeptRideCheck {
  const KeptRideCheck({
    required this.key,
    required this.tripId,
    required this.body,
    this.driverId,
    this.serverKnows = false,
  });

  /// The Idempotency-Key, the same until Movera gave a receipt for it.
  final String key;
  final String tripId;

  /// The driver signed in on this phone when it was made; another driver
  /// signed in later never sends it. Never filled in later.
  final String? driverId;
  final Map<String, Object?> body;

  /// Movera has this check already: this phone had a receipt for it.
  final bool serverKnows;

  /// Movera asked this check itself, so it has it.
  bool get isServerCheck => checkId.startsWith('srv_');

  String get checkId => '${body['checkId']}';

  /// "I need help": sent before every other kept report.
  bool get isAlarm => body['answer'] == 'need_help';
  bool get hasDetails => body['details'] != null;

  /// The same report with what changed. Another body, or a body Movera
  /// already gave a receipt for, needs a [KeptRideCheck.newKey]: the server
  /// answers a known key with its first answer.
  KeptRideCheck copyWith({
    String? key,
    String? driverId,
    bool? serverKnows,
    String? without,
  }) => KeptRideCheck(
    key: key ?? this.key,
    tripId: tripId,
    driverId: driverId ?? this.driverId,
    serverKnows: serverKnows ?? this.serverKnows,
    body: without == null ? body : ({...body}..remove(without)),
  );

  static String newKey() => 'ride-check-${ApiClient.randomKey()}';

  Map<String, Object?> toJson() => {
    'key': key,
    'tripId': tripId,
    if (driverId != null) 'driverId': driverId,
    if (serverKnows) 'serverKnows': true,
    'body': body,
  };

  static KeptRideCheck? fromJson(Object? json) {
    if (json is! Map) return null;
    final key = json['key'];
    final trip = json['tripId'];
    final driver = json['driverId'];
    final body = json['body'];
    if (key is! String || key.isEmpty || body is! Map) return null;
    if (trip is! String || trip.isEmpty) return null;
    if (body['checkId'] is! String) return null;
    return KeptRideCheck(
      key: key,
      tripId: trip,
      driverId: driver is String && driver.isNotEmpty ? driver : null,
      serverKnows: json['serverKnows'] == true,
      body: Map<String, Object?>.from(body),
    );
  }
}

/// Where they are kept (the phone's preferences, as the pending SOS): one
/// per check. A newer report of a check replaces its older one, because it
/// says all the older one said (shown, then the answer, then its details).
class KeptRideCheckStore {
  const KeptRideCheckStore();

  static const prefKey = 'kept_ride_checks_v1';

  Future<List<KeptRideCheck>> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefKey);
      final rows = raw == null ? null : jsonDecode(raw);
      if (rows is! List) return const [];
      return [
        for (final row in rows)
          if (KeptRideCheck.fromJson(row) case final report?) report,
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> save(KeptRideCheck report) async => _write([
    for (final kept in await read())
      if (kept.checkId != report.checkId) kept,
    report,
  ]);

  /// Clears only the report with [key], so a newer one of the same check is
  /// never dropped.
  Future<void> clear(String key) async => _write([
    for (final kept in await read())
      if (kept.key != key) kept,
  ]);

  /// Puts [next] in the place of the report with [key], if it is still there.
  Future<void> replace(String key, KeptRideCheck next) async =>
      _write([for (final kept in await read()) kept.key == key ? next : kept]);

  /// Movera has check [checkId]: also for a newer report of it kept since.
  Future<void> serverKnows(String checkId) async => _write([
    for (final kept in await read())
      kept.checkId == checkId ? kept.copyWith(serverKnows: true) : kept,
  ]);

  Future<void> clearAll() => _write(const []);

  Future<void> _write(List<KeptRideCheck> reports) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (reports.isEmpty) {
        await prefs.remove(prefKey);
      } else {
        await prefs.setString(
          prefKey,
          jsonEncode([for (final report in reports) report.toJson()]),
        );
      }
    } catch (_) {
      // No storage: the tries of the report itself still go on.
    }
  }
}

/// Sends the driver's Ride check reports (`POST /driver/trips/{tripId}/
/// ride-check`) and keeps each one until Movera confirms it, the way
/// [DriverSos] keeps an SOS: saved before the first try, tried again with
/// the same waits, and again on app start.
///
/// The driver is told nothing here: what the card says comes from [send].
class KeptRideChecks {
  KeptRideChecks({
    required ApiClient api,
    Future<void> Function(Duration)? sleep,
    DateTime Function()? now,
    KeptRideCheckStore store = const KeptRideCheckStore(),
    PendingSosStore owner = const PendingSosStore(),
  }) : _api = api,
       _sleep = sleep ?? Future<void>.delayed,
       _now = now ?? DateTime.now,
       _kept = store,
       _owner = owner;

  final ApiClient _api;
  final Future<void> Function(Duration) _sleep;
  final DateTime Function() _now;
  final KeptRideCheckStore _kept;
  final PendingSosStore _owner;

  /// THE END of a kept report, in this one place: what Movera answered means
  /// it will never take this report. 409 (the trip no longer takes Ride
  /// checks: the server's own window) and 404 (no such trip of this driver),
  /// and any other refusal that is not a network, server or sign-in trouble.
  /// It ends silently (owner 2026-12-26: the driver is told nothing new).
  static bool isEnd(ApiError error) =>
      error.statusCode == 409 ||
      error.statusCode == 404 ||
      !DriverSos.keepTrying(error);

  /// What of a kept [report] may still be sent at [now], in this one place;
  /// null when nothing may. The age is the kept SOS's own
  /// ([DriverSos.maxAge], from the report's `at`): after it "I need help" is
  /// no alarm any more and "card shown" no question, so Movera never rings or
  /// opens a case for something long past.
  ///
  /// What the driver said with a red row still goes, without the answer, but
  /// only to a check Movera has: an unknown one would start its "no answer"
  /// clock.
  static KeptRideCheck? dueForm(KeptRideCheck report, DateTime now) {
    final at = DateTime.tryParse('${report.body['at']}');
    if (at != null && now.difference(at) <= DriverSos.maxAge) return report;
    if (report.isAlarm) {
      return report.hasDetails && (report.serverKnows || report.isServerCheck)
          ? report.copyWith(key: KeptRideCheck.newKey(), without: 'answer')
          : null;
    }
    final onlyShown = report.body['answer'] == null && !report.hasDetails;
    return onlyShown ? null : report;
  }

  /// Movera has the whole report: any receipt for one without details; with
  /// details the receipt says so (contract v0.18.285 `detailsStored`).
  static bool isConfirmed(KeptRideCheck report, Map<String, dynamic> receipt) =>
      !report.hasDetails || receipt['detailsStored'] == true;

  /// Bumped by [signedOut]: what began before is never saved or sent.
  static int _generation = 0;

  /// The storage writes, in order; a send never waits for them.
  static Future<void> _writes = Future<void>.value();

  /// One background loop per app run, and whether it was asked again.
  static Future<void>? _retrying;
  static bool _askedAgain = false;

  /// The checks [send] is sending now: the background loop leaves them.
  static final List<String> _direct = <String>[];

  /// The checks this app run had a receipt for.
  static final Set<String> _serverHas = <String>{};

  /// The check whose kept report the background loop is sending now.
  static String? _inBackground;

  static void _store(Future<void> Function() write) {
    _writes = _writes.then((_) => write()).catchError((Object _) {});
  }

  @visibleForTesting
  static Future<void> get writesDone => _writes;

  @visibleForTesting
  static Future<void>? get retrying => _retrying;

  @visibleForTesting
  static Future<void> resetForTesting() async {
    _generation++;
    await _writes;
    await _retrying?.catchError((Object _) {});
    freshForTesting();
  }

  /// As a new app run, with nothing of an earlier test's clock.
  @visibleForTesting
  static void freshForTesting() {
    _writes = Future<void>.value();
    _retrying = null;
    _askedAgain = false;
    _inBackground = null;
    _direct.clear();
    _serverHas.clear();
  }

  /// Sends one report now: the first try and [DriverSos.retryDelays]. Gives
  /// Movera's receipt; null when the trip no longer takes checks (409, 404);
  /// throws when it did not get through. It is kept before the first try,
  /// and what is not confirmed here goes on in the background.
  Future<Map<String, dynamic>?> send({
    required String tripId,
    required Map<String, Object?> body,
  }) async {
    final generation = _generation;
    var report = KeptRideCheck(
      key: KeptRideCheck.newKey(),
      tripId: tripId,
      body: body,
      serverKnows: _serverHas.contains(body['checkId']),
    );
    final checkId = report.checkId;
    // An older report of this check is on its way: it may land after this
    // one, so this one goes once more behind it.
    final overlaps = _inBackground == checkId;
    _direct.add(checkId);
    var goesOn = false;
    var waitFirst = false;
    String? driver;
    void keep(KeptRideCheck next) => _store(() async {
      if (generation != _generation) return;
      driver ??= await _owner.owner();
      if (generation != _generation) return;
      await _kept.save(next.copyWith(driverId: driver));
    });
    keep(report);
    try {
      for (var attempt = 0; ; attempt++) {
        // Signed out since: a report of before is never sent.
        if (generation != _generation) {
          throw StateError('Signed out before the Ride check was sent');
        }
        try {
          final receipt = await _post(report);
          if (isConfirmed(report, receipt) && !overlaps) {
            final key = report.key;
            _store(() => _kept.clear(key));
          } else {
            keep(
              report.copyWith(
                key: KeptRideCheck.newKey(),
                serverKnows: _serverHas.contains(checkId),
              ),
            );
            goesOn = waitFirst = true;
          }
          return receipt;
        } on ApiError catch (error) {
          if (error.statusCode == 400 && report.hasDetails) {
            // Details never cost the answer: the same report at once
            // without them.
            keep(
              report = report.copyWith(
                key: KeptRideCheck.newKey(),
                without: 'details',
              ),
            );
            attempt--;
            continue;
          }
          if (isEnd(error)) {
            final key = report.key;
            _store(() => _kept.clear(key));
            if (error.statusCode == 409 || error.statusCode == 404) return null;
            rethrow;
          }
          // A sign-in to renew does not get better within these waits.
          if (error.statusCode == 401 ||
              attempt >= DriverSos.retryDelays.length) {
            goesOn = true;
            rethrow;
          }
        } catch (_) {
          if (attempt >= DriverSos.retryDelays.length) {
            goesOn = true;
            rethrow;
          }
        }
        await _sleep(DriverSos.retryDelays[attempt]);
      }
    } finally {
      _direct.remove(checkId);
      if (goesOn) _retryLater(waitFirst: waitFirst);
    }
  }

  Future<Map<String, dynamic>> _post(KeptRideCheck report) async {
    final generation = _generation;
    final receipt = await _api.post(
      '/api/v1/driver/trips/${Uri.encodeComponent(report.tripId)}/ride-check',
      body: report.body,
      idempotencyKey: report.key,
    );
    // Over the server's limit of checks the receipt names another check.
    if (receipt['checkId'] == report.checkId && generation == _generation) {
      _serverHas.add(report.checkId);
      _store(() => _kept.serverKnows(report.checkId));
    }
    return receipt;
  }

  void _retryLater({required bool waitFirst}) => unawaited(
    retryPending(waitFirst: waitFirst).catchError((Object error) {
      DriverLog.warn(
        'ride check retry stopped: ${error.runtimeType}',
        name: 'safety',
      );
    }),
  );

  /// Sends every kept report again, "I need help" first, with the waits of
  /// the kept SOS ([DriverSos.backgroundDelays], the last one repeats), until
  /// each is confirmed or ended ([isEnd]). Called after a send that did not
  /// get through and on app start; a call while one runs joins it.
  /// [waitFirst]: Movera just answered, so the first wait comes first.
  Future<void> retryPending({bool waitFirst = false}) {
    _askedAgain = true;
    return _retrying ??= _retryLoop(waitFirst);
  }

  Future<void> _retryLoop(bool waitFirst) async {
    var attempt = 0;
    Future<void> wait() {
      final last = DriverSos.backgroundDelays.length - 1;
      return _sleep(
        DriverSos.backgroundDelays[attempt < last ? attempt++ : last],
      );
    }

    try {
      if (waitFirst) await wait();
      while (true) {
        _askedAgain = false;
        final tried = <String>{};
        while (true) {
          await _writes;
          // A sign-out from here on: the report read below is not sent. The
          // loop itself goes on: the next driver's reports may have joined.
          final generation = _generation;
          final next = _next(await _kept.read(), tried);
          if (next == null) break;
          final againNow = await _sendKept(next, generation);
          if (!againNow) tried.add(next.checkId);
        }
        await _writes;
        // What [send] is sending now calls back here if it fails.
        final open = _next(await _kept.read(), const {}) != null;
        if (!open && !_askedAgain) return;
        if (open) await wait();
      }
    } finally {
      _retrying = null;
    }
  }

  /// The next kept report of this round: the alarms first.
  static KeptRideCheck? _next(List<KeptRideCheck> kept, Set<String> tried) {
    final open = kept.where(
      (report) =>
          !tried.contains(report.checkId) && !_direct.contains(report.checkId),
    );
    return open.where((report) => report.isAlarm).firstOrNull ??
        open.firstOrNull;
  }

  /// Sends one kept report once. True: Movera refused its details, so the
  /// same report goes again at once without them.
  Future<bool> _sendKept(KeptRideCheck kept, int generation) async {
    var report = kept;
    _inBackground = report.checkId;
    try {
      // Whose phone it is now: a report of another driver is never sent.
      final me = await _owner.owner();
      if (generation != _generation) return false;
      if (report.driverId != null && me != null && report.driverId != me) {
        DriverLog.warn(
          'kept ride check of another driver, dropped',
          name: 'safety',
        );
        _store(() => _kept.clear(report.key));
        return false;
      }
      final due = dueForm(report, _now());
      if (due == null) {
        DriverLog.warn('kept ride check too old, dropped', name: 'safety');
        _store(() => _kept.clear(report.key));
        return false;
      }
      if (due.key != report.key) {
        final old = report.key;
        _store(() => _kept.replace(old, due));
        report = due;
      }
      final receipt = await _post(report);
      if (isConfirmed(report, receipt)) {
        _store(() => _kept.clear(report.key));
        DriverLog.info('kept ride check sent', name: 'safety');
      } else {
        final again = report.copyWith(
          key: KeptRideCheck.newKey(),
          serverKnows: _serverHas.contains(report.checkId),
        );
        _store(() => _kept.replace(report.key, again));
      }
    } on ApiError catch (error) {
      if (error.statusCode == 400 && report.hasDetails) {
        final plain = report.copyWith(
          key: KeptRideCheck.newKey(),
          without: 'details',
        );
        // An old alarm sent without its answer: nothing is left of it.
        if (report.body['answer'] == null) {
          _store(() => _kept.clear(report.key));
          return false;
        }
        _store(() => _kept.replace(report.key, plain));
        return true;
      } else if (isEnd(error)) {
        DriverLog.warn(
          'kept ride check refused: ${error.code}',
          name: 'safety',
        );
        _store(() => _kept.clear(report.key));
      }
    } catch (_) {
      // Network or storage trouble: again after the wait.
    } finally {
      _inBackground = null;
    }
    return false;
  }

  /// Sign-out (and before another driver signs in): the kept reports go from
  /// this phone. In the write queue, so a save still running lands first and
  /// goes too; nothing saves it again after.
  static Future<void> signedOut({
    KeptRideCheckStore store = const KeptRideCheckStore(),
  }) {
    _generation++;
    _serverHas.clear();
    _store(store.clearAll);
    return _writes;
  }
}
