import 'dart:async';

import 'package:movera/core/live/live_location_share.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:movera/core/realtime/reconnect_backoff.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/contracts/server_clock.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/live/live_trip_calls.dart';
import 'package:movera/core/live/live_trip_chat.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/live_trip_news.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/live/quiet_cancel.dart';
import 'package:movera/core/ride/trip_live_details.dart';

/// The trip's live events from the server: `GET /trips/{tripId}/events`
/// with `Accept: text/event-stream` (contract §4). `id:` is the trip's
/// sequence; a dropped stream resumes from the last one (`?after=`,
/// `Last-Event-ID`), with backoff.
///
/// Every projection it reads goes to [LiveTripCommands], so the next
/// command sends the server's version. The echo of this phone's own
/// command (arrived after Arrive, completed after Finish…) is not passed
/// on: the screen already moved, and a terminal echo would otherwise end
/// the trip a second time. A rider cancel, an admin's change or anything
/// else comes through to the screen as before. A chat message
/// (`kind: message`) goes to [LiveTripChat] as well.
///
/// The server's ride check ("Is everything OK?", contract
/// `onTrip.rideCheck.ask`) comes as a `trip_projection` WITHOUT a version
/// change, so after Start it looks like the echo of Start: a projection
/// that carries a ride check this stream has not passed on yet, still open
/// for the driver, is never an echo.
///
/// The waiting (stopped, going on, an alert) also changes without a new
/// version: [LiveTripNews] tells it from the echo, and the screen gets that
/// content without a status.
class ApiDriverRealtime implements DriverRealtime {
  ApiDriverRealtime({
    required http.Client client,
    required Uri apiBase,
    required Future<String?> Function() accessToken,
    this.renewSession,
    LiveTripCommands? trips,
    LiveTripChat? chat,
    LiveTripCalls? calls,
    Duration Function(int attempt)? reconnectDelay,
    this.streamIdleTimeout = defaultStreamIdleTimeout,
    DateTime Function()? now,
  }) : _client = client,
       _calls = calls,
       _base = apiBase,
       _token = accessToken,
       _trips = trips,
       _chat = chat,
       _delay = reconnectDelay ?? _backoff,
       _now = now ?? DateTime.now;

  final http.Client _client;
  final Uri _base;
  final Future<String?> Function() _token;
  final LiveTripCommands? _trips;
  final LiveTripChat? _chat;
  final LiveTripCalls? _calls;
  final Duration Function(int attempt) _delay;
  final Future<void> Function()? renewSession;
  final DateTime Function() _now;

  /// Finder D2 (2026-11-07), like the offer feed's `feedIdleTimeout`: a
  /// stream that goes silent without closing (an iPhone that locked or
  /// changed network leaves the socket half open) is closed and opened
  /// again after this long with nothing on it. The server sends
  /// `: heartbeat` every 15 s, so a healthy stream is never this quiet.
  final Duration streamIdleTimeout;

  static const defaultStreamIdleTimeout = Duration(seconds: 45);

  final StreamController<DriverRealtimeEvent> _out =
      StreamController<DriverRealtimeEvent>.broadcast();
  String? _tripId;
  int _last = 0;
  int _attempts = 0;
  int _generation = 0;
  bool _open = false;
  bool _disposed = false;
  StreamSubscription<String>? _feed;
  Timer? _retry;
  Timer? _idle;
  DateTime? _lastLineAt;

  /// The `checkId`s of the server ride checks passed on to the screen for
  /// the trip of this stream ([_tripId]).
  final Set<String> _rideChecksPassed = <String>{};

  /// The same for the longer rides the rider accepted (`askId`).
  final Set<String> _longRidesPassed = <String>{};

  static Duration _backoff(int attempt) => reconnectBackoff(attempt);

  /// True while the stream is open.
  bool get connected => _open;

  /// The last trip sequence read.
  int get lastSequence => _last;

  @override
  Stream<DriverRealtimeEvent> subscribe(String tripId) {
    if (_disposed) throw StateError('Realtime disposed');
    if (tripId.trim().isEmpty) {
      throw ArgumentError.value(tripId, 'tripId', 'Trip ID is required');
    }
    if (_tripId != tripId) {
      _close();
      _tripId = tripId;
      _last = 0;
      _attempts = 0;
      _rideChecksPassed.clear();
      _longRidesPassed.clear();
      unawaited(_connect());
    }
    return _out.stream.where((event) => event.tripId == tripId);
  }

  /// The stream resumes by itself; a resync asked while it is down opens
  /// it now instead of after the backoff. An "open" stream with nothing on
  /// it for [streamIdleTimeout] (the watchdog timer may not have run while
  /// the phone was locked) counts as down.
  ///
  /// S6 I-2 (2026-11-07): [reopen] after the app was hidden: a lock or an
  /// app switch of a few seconds leaves the socket half open with no way
  /// to tell, and the watchdog would only see it after
  /// [streamIdleTimeout] (a status up to 45 s late on screen). The stream
  /// is opened again with `after=` the last sequence, so only what was
  /// missed is replayed.
  @override
  Future<void> reconnectAndResync(String tripId, {bool reopen = false}) async {
    if (_disposed || _tripId != tripId) return;
    if (_open && !reopen && !_silentTooLong) return;
    _retry?.cancel();
    await _connect();
  }

  bool get _silentTooLong {
    final last = _lastLineAt;
    return last != null && _now().difference(last) >= streamIdleTimeout;
  }

  /// The server sends its own events for every command (arrive, start…).
  @override
  Future<void> sendSignal({
    required String tripId,
    required DriverRealtimeKind kind,
    String? message,
  }) async {}

  Uri _uri(String tripId) => _base.replace(
    path:
        '${_base.path.replaceFirst(RegExp(r'/$'), '')}/trips/${Uri.encodeComponent(tripId)}/events',
    // v0.18.144 (contract.json#liveLocation.relay): ?live=true also carries
    // the rider's live point (`event: live_location`, no id).
    queryParameters: {'live': 'true', if (_last > 0) 'after': '$_last'},
  );

  Future<void> _connect() async {
    final tripId = _tripId;
    if (_disposed || tripId == null) return;
    final generation = ++_generation;
    // A stream opened again (a resume) keeps the credit of its time up.
    _endUptime();
    _idle?.cancel();
    _idle = null;
    // A half-open stream's cancel may never complete: it must not hold up
    // the new stream.
    final old = _feed;
    _feed = null;
    unawaited(old?.cancelQuietly());
    _open = false;
    // The stream replays the trip from its first event. What this phone
    // already knows (the accept answer, or the trip read here) tells the
    // replay of history from news; see [ingest].
    if (_last == 0) await _trips?.ensureKnown(tripId);
    if (generation != _generation || _disposed) return;
    final http.StreamedResponse response;
    try {
      final token = await _token();
      final request = http.Request('GET', _uri(tripId))
        ..headers.addAll({
          'Accept': 'text/event-stream',
          'X-Api-Version': ApiClient.apiVersion,
          'X-Request-Id': ApiClient.randomKey(),
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
          if (_last > 0) 'Last-Event-ID': '$_last',
        });
      response = await _client.send(request).timeout(ApiClient.requestTimeout);
    } catch (error) {
      if (generation == _generation) _lost();
      return;
    }
    if (generation != _generation || _disposed) {
      // A stale answer is closed at once: draining a 200 event stream never
      // ends, so the orphan connection would stay open beside the new one
      // (and count against the server's per-session limit).
      if (response.statusCode == 200) {
        unawaited(response.stream.listen(null).cancelQuietly());
      } else {
        unawaited(response.stream.drain<void>().catchError((_) {}));
      }
      return;
    }
    if (response.statusCode != 200) {
      final suspended =
          response.statusCode == 403 && await _accountSuspended(response);
      if (generation != _generation || _disposed) return;
      if (response.statusCode != 403) {
        unawaited(response.stream.drain<void>().catchError((_) {}));
      }
      DriverLog.warn('trip events ${response.statusCode}', name: 'live');
      // Contract v0.18.231: 403 account_suspended is about the account; the
      // ride stays until it has ended.
      if (response.statusCode == 404 ||
          (response.statusCode == 403 && !suspended)) {
        // The trip is not this driver's any more (given to another
        // driver, or taken back by Movera): it is over here.
        _released(tripId);
        return;
      }
      if (response.statusCode == 401) {
        try {
          await renewSession?.call();
        } catch (_) {
          // The next try asks again.
        }
      }
      _lost();
      return;
    }
    _open = true;
    // Back after a drop: a message may have passed while the stream was
    // down, so the chat reads its history again.
    if (_attempts > 0) unawaited(_chat?.reconcile(tripId));
    // D2 (fix plan 2026-11-13, owner R3, as the offer feed): a 200 alone
    // is not "connected". The backoff starts again only after an event or
    // 30 s up ([streamConnectedAfter]); a stream the busy server ends
    // right after it opened is one more failed try.
    _openedAt = _now();
    final data = StringBuffer();
    void quiet() {
      if (generation != _generation) return;
      final feed = _feed;
      _feed = null;
      unawaited(feed?.cancelQuietly());
      DriverLog.warn('trip events silent, reopening', name: 'live');
      _lost();
    }

    void alive() {
      _lastLineAt = _now();
      _idle?.cancel();
      _idle = Timer(streamIdleTimeout, quiet);
    }

    alive();
    _feed = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            // Any line, the heartbeat comment too, shows the stream is
            // alive.
            if (generation == _generation) alive();
            if (line.startsWith('data:')) {
              data.write(line.substring(5).trim());
            } else if (line.isEmpty && data.isNotEmpty) {
              final raw = data.toString();
              data.clear();
              try {
                final json = jsonDecode(raw);
                if (json is Map) {
                  // A real event: the stream is connected (owner R3).
                  if (generation == _generation) _attempts = 0;
                  final event = Map<String, dynamic>.from(json);
                  // A live point is not a trip event: map only, never kept.
                  if (!LiveLocationHub.offer(event)) ingest(event);
                }
              } on FormatException {
                // A broken event is skipped; the next one carries the state.
              }
            }
          },
          onError: (Object _) {
            if (generation == _generation) _lost();
          },
          onDone: () {
            if (generation == _generation) _lost();
          },
          cancelOnError: true,
        );
  }

  /// Job 23 (§4 replay, §62 `inAppCalls`): a ring older (server clock:
  /// serverTime − occurredAt) than the longest ring the contract allows
  /// (ringSeconds ≤ 120) must not open the incoming call.
  static const maxRing = Duration(seconds: 120);

  /// Job 38 (L-RING-NO-SERVERTIME): with no server time, the phone's own
  /// arrival time of the message counts (set to the server clock).
  bool _staleRing(Map<String, dynamic> json) {
    final at = DateTime.tryParse('${json['occurredAt']}');
    if (at == null) return false;
    final stamped = DateTime.tryParse('${json['serverTime']}');
    // L-RING-CLOCK-AHEAD: no server time and the server's clock not known
    // yet: the phone's clock alone cannot tell; a doubtful ring rings.
    if (stamped == null && !ServerClock.known) return false;
    final server = stamped ?? _now().toUtc().add(ServerClock.offset);
    return server.difference(at) > maxRing;
  }

  /// One envelope from the stream (public for tests).
  void ingest(Map<String, dynamic> json) {
    final tripId = json['tripId'];
    final sequence = json['sequence'];
    if (tripId is! String || tripId != _tripId || sequence is! num) return;
    if (sequence.toInt() <= _last) return;
    _last = sequence.toInt();
    final projection = json['projection'];
    final status = projection is Map ? projection['status'] as String? : null;
    final version = json['version'];
    // The replay of the trip's history (requested, searching, offered…
    // before this driver's accept): older than what this phone knows, so
    // not news. Passing it on would read as the trip taken back. A chat
    // message never changes the trip, so its version says nothing about
    // that: it always comes through (a replay after a drop carries the
    // version of its time).
    // v0.18.38 §62: a call event never changes the trip either.
    final kind = json['kind'];
    final isCall = kind is String && kind.startsWith('call_');
    final isMessage = kind == 'message' || isCall;
    if (isCall) {
      final payload = json[kind == 'call_signal' ? 'signal' : 'call'];
      // Job 23 (as the rider's _staleRing): a replayed ring older than the
      // longest ring allowed was already answered, ended or missed.
      if (kind == 'call_ringing' && _staleRing(json)) {
        DriverLog.info('old call_ringing dropped', name: 'live');
      } else if (payload is Map) {
        _calls?.receive(tripId, kind, Map<String, dynamic>.from(payload));
      }
    }
    final known = _trips?.versionOf(tripId);
    if (!isMessage &&
        version is num &&
        known != null &&
        version.toInt() < known) {
      return;
    }
    Map<String, dynamic>? news;
    if (projection is Map && version is num) {
      final next = {
        ...Map<String, dynamic>.from(projection),
        'tripId': tripId,
        'version': version,
      };
      // Compared before the stored trip is replaced below.
      news = LiveTripNews.contentOf(_trips?.projectionOf(tripId), next);
      _trips?.observe(next);
    }
    // Contract v0.18.5 `chat.appStorage`: no chat is kept after the trip
    // (also when the end is this driver's own step, echoed below).
    if (status != null && _isTerminal(status)) _chat?.tripEnded(tripId);
    // v0.18.50 §72 L7: the rider's stream hears this driver's own cancel
    // as driver_cancelled; on his phone it is his own echo, like the
    // trip_projection one.
    // Contract `onTrip.rideCheck.ask` (safety): the server asks with a
    // trip_projection that keeps the trip's status and version, which
    // after this phone's own Start is exactly what its echo looks like.
    // A ride check the screen has not been handed yet, that the driver
    // can still answer, must reach the trip screen: never an echo. The
    // same check again, an answered or timed-out one and a terminal echo
    // stay filtered as before.
    final check = projection is Map
        ? TripRideCheck.tryParse(projection['rideCheck'])
        : null;
    final asks =
        check != null &&
        kind == 'trip_projection' &&
        status != null &&
        !_isTerminal(status) &&
        // Back in the queue (searching/requested) there is no ride to
        // check: a check on that echo is not a question to the driver.
        status != 'searching' &&
        status != 'requested' &&
        !_rideChecksPassed.contains(check.checkId) &&
        check.openForDriver(_now().toUtc().add(ServerClock.offset));
    // Plan job 21 (contract `longRide.projection`): the rider's Accept also
    // comes without a version change, so after this phone's own Start it
    // looks like its echo. Once per question it must reach the screen.
    final longRide = projection is Map
        ? TripLongRideAccepted.tryParse(projection['longRide'])
        : null;
    final tellsLongRide =
        longRide != null &&
        kind == 'trip_projection' &&
        status != null &&
        !_isTerminal(status) &&
        status != 'searching' &&
        status != 'requested' &&
        !_longRidesPassed.contains(longRide.askId);
    if (!asks &&
        !tellsLongRide &&
        (kind == 'trip_projection' || kind == 'driver_cancelled') &&
        (_trips?.isOwnEcho(
              tripId,
              status,
              version: version is num ? version.toInt() : null,
            ) ??
            false)) {
      if (news == null || kind != 'trip_projection') return;
      // Same step, new waiting: content only, never a status step.
      json = {...json, 'projection': news};
    }
    final event = DriverRealtimeEvent.tryParse(json);
    if (event == null) return;
    // The screen still hears it (its sequence gate counts every event);
    // the chat shows it and counts it as unread.
    if (event.chat case final message?) _chat?.receive(tripId, message);
    if (_out.isClosed) return;
    // Counted as handed over only when a screen is listening.
    if (check != null && _out.hasListener) {
      _rideChecksPassed.add(check.checkId);
    }
    if (longRide != null && _out.hasListener) {
      _longRidesPassed.add(longRide.askId);
    }
    _out.add(event);
  }

  /// The trip left this driver without an event they could read: the
  /// screen hears it as a trip back with dispatch.
  void _released(String tripId) {
    _open = false;
    _idle?.cancel();
    _idle = null;
    // This driver's own cancel handed it back: the screen already knows.
    if (_out.isClosed ||
        (_trips?.isOwnEcho(tripId, 'searching') ?? false) ||
        (_trips?.isOwnEcho(tripId, 'requested') ?? false)) {
      return;
    }
    final now = DateTime.now().toUtc();
    _out.add(
      DriverRealtimeEvent(
        eventId: 'released-$tripId-${_last + 1}',
        tripId: tripId,
        kind: DriverRealtimeKind.tripProjection,
        sequence: ++_last,
        at: now,
        serverTime: now,
        status: TripStatus.searching,
      ),
    );
  }

  /// When the open stream answered 200; null while none is open.
  DateTime? _openedAt;

  /// Owner R3: a stream that stayed open [streamConnectedAfter] was
  /// connected, so the next wait is the shortest again.
  void _endUptime() {
    final opened = _openedAt;
    _openedAt = null;
    if (opened != null && _now().difference(opened) >= streamConnectedAfter) {
      _attempts = 0;
    }
  }

  void _lost() {
    _open = false;
    _endUptime();
    _idle?.cancel();
    _idle = null;
    if (_disposed || _tripId == null) return;
    _retry?.cancel();
    _retry = Timer(_delay(_attempts++), () => unawaited(_connect()));
  }

  void _close() {
    _generation++;
    _openedAt = null;
    _retry?.cancel();
    _retry = null;
    _idle?.cancel();
    _idle = null;
    _lastLineAt = null;
    final feed = _feed;
    _feed = null;
    _open = false;
    unawaited(feed?.cancelQuietly());
  }

  @override
  void unsubscribe() {
    _close();
    _tripId = null;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unsubscribe();
    unawaited(_out.close());
  }
}

bool _isTerminal(String wire) =>
    TripStatusWire.tryParse(wire)?.isTerminal ?? false;

Future<bool> _accountSuspended(http.StreamedResponse response) async {
  try {
    final body = jsonDecode(
      (await http.Response.fromStream(
        response,
      ).timeout(ApiClient.requestTimeout)).body,
    );
    return body is Map && body['reason'] == 'account_suspended';
  } catch (_) {
    return false;
  }
}
