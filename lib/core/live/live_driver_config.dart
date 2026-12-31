import 'package:flutter/widgets.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/hidden_stream_rule.dart';
import 'package:movera/core/logging/crash_catcher.dart';
import 'package:movera/core/safety/emergency_numbers.dart';
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/safety/sos_contacts_sms.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:movera/core/admin/trip_rules_admin_config.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/dispatch/one_stream_fallback.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/live/quiet_cancel.dart';
import 'package:movera/core/realtime/reconnect_backoff.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The last good DriverAppConfig, kept on the device as the raw document so
/// a start without network uses yesterday's settings. G17: one copy per
/// zone (like the rider app's `RiderConfigCache`), so a restart in Tunis
/// never shows the Swedish numbers first; the last document used (any
/// zone) is kept too.
abstract class DriverConfigCache {
  /// [zoneId]'s document; without one, the last document used.
  Future<Map<String, dynamic>?> read([String? zoneId]);

  /// Keeps [document] as [zoneId]'s copy and as the last one used.
  Future<void> write(Map<String, dynamic> document, {String? zoneId});
}

/// [document]'s zone, when it names one.
String? _zoneOf(Map<dynamic, dynamic>? document) {
  final zone = document?['zoneId'];
  return zone is String && zone.trim().isNotEmpty ? zone.trim() : null;
}

class PrefsDriverConfigCache implements DriverConfigCache {
  const PrefsDriverConfigCache();

  /// The last document used (any zone); StartCountryHints reads it too.
  static const key = 'movera_driver_config_v1';

  /// G17: [zoneId]'s own copy.
  static String keyOf(String zoneId) => '${key}_$zoneId';

  @override
  Future<Map<String, dynamic>?> read([String? zoneId]) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic>? decode(String? raw) {
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    }

    if (zoneId == null) return decode(prefs.getString(key));
    final own = decode(prefs.getString(keyOf(zoneId)));
    if (own != null) return own;
    // A copy kept before G17 (one key only) is the zone's when it says so.
    final last = decode(prefs.getString(key));
    return _zoneOf(last) == zoneId ? last : null;
  }

  @override
  Future<void> write(Map<String, dynamic> document, {String? zoneId}) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(document);
    final zone = zoneId ?? _zoneOf(document);
    if (zone != null) await prefs.setString(keyOf(zone), encoded);
    await prefs.setString(key, encoded);
  }
}

class MemoryDriverConfigCache implements DriverConfigCache {
  /// The last document used (any zone).
  Map<String, dynamic>? document;

  /// G17: one copy per zone.
  final Map<String, Map<String, dynamic>> byZone = {};

  @override
  Future<Map<String, dynamic>?> read([String? zoneId]) async {
    if (zoneId == null) return document;
    return byZone[zoneId] ?? (_zoneOf(document) == zoneId ? document : null);
  }

  @override
  Future<void> write(Map<String, dynamic> document, {String? zoneId}) async {
    final zone = zoneId ?? _zoneOf(document);
    if (zone != null) byZone[zone] = document;
    this.document = document;
  }
}

/// DriverAppConfig from the server (contract §6, owner 2026-10-27):
/// `GET /driver/config` on start and on every `config_published` from
/// `/driver/config/stream`. G17 (owner 2026-11-12): both name `?zoneId=`,
/// the zone the driver is in ([zoneId]: the active trip's zone, else the
/// open zone around the phone's position; contract v0.18.72 §89
/// `driverConfigZone.app`); with neither no zoneId is sent and the server
/// picks. A new zone is read at once ([zoneChanged]) and its stream
/// opened again.
/// Each newer document is put in use at once ([DriverAppConfig.apply]);
/// an older or equal version of the same zone is ignored. No server: the
/// last document received, else the app's own settings. Never throws to
/// its callers.
class LiveDriverConfig extends ChangeNotifier {
  LiveDriverConfig({
    required http.Client client,
    required Uri apiBase,
    required Future<String?> Function() accessToken,
    this.renewSession,
    this.onContentPublished,
    this.onZonesPublished,
    this.onEventsPublished,
    this.onReservationsChanged,
    this.onAirportQueueChanged,
    this.onZoneChanged,
    String? Function()? zoneId,
    DriverConfigCache? cache,
    this.retryAfter = const Duration(seconds: 5),
    this.retryMax = const Duration(seconds: 60),
    math.Random? random,
    this.requestTimeout = const Duration(seconds: 60),
    DateTime Function()? now,
    bool Function()? mayCloseHidden,
  }) : _now = now ?? DateTime.now,
       _mayCloseHidden = mayCloseHidden ?? _driverIdle,
       _random = random ?? math.Random(),
       _client = client,
       _base = apiBase,
       _token = accessToken,
       _zoneSource = zoneId ?? _noZone,
       _cache = cache ?? const PrefsDriverConfigCache();

  final DateTime Function() _now;

  /// Owner 2026-12-23 20:57 (battery and data): whether the stream may close
  /// while the app is hidden ([HiddenStreamRule]).
  final bool Function() _mayCloseHidden;

  static bool _driverIdle() {
    final presence = LiveDriverServices.instance?.presence;
    // No live services (a test, a demo): nothing is known, it stays open.
    if (presence == null) return false;
    return HiddenStreamRule.mayClose(
      online: presence.serverOnline,
      onTrip: presence.onTrip,
      now: DateTime.now(),
    );
  }

  /// Closed because the app is hidden; opened again on return.
  bool _hiddenClosed = false;
  AppLifecycleListener? _lifecycle;

  void _onHide() {
    if (_hiddenClosed || !_watching || _disposed || _external) return;
    if (!_mayCloseHidden()) return;
    _hiddenClosed = true;
    _generation++;
    _retry?.cancel();
    _retry = null;
    _endUptime();
    unawaited(_stream?.cancelQuietly());
    _stream = null;
  }

  void _onShow() {
    if (!_hiddenClosed) return;
    _hiddenClosed = false;
    if (!_watching || _disposed || _external) return;
    // What was published while hidden is read now, then followed again.
    unawaited(refresh());
    unawaited(_connect());
  }

  static String? _noZone() => null;

  /// G17: the zone the driver is in now, or null when the app cannot tell.
  final String? Function() _zoneSource;

  /// G17: the zone the settings are read for (null: none named, the
  /// server picks, contract v0.18.72 §89 `driverConfigZone.serverDefault`).
  String? _zone;

  /// The zone of [current] (its `zoneId` as served).
  String? _currentZone;

  /// G17: called when the document in use is for another zone than
  /// before (the zone's content is read again).
  final void Function()? onZoneChanged;

  /// The zone named on the calls now (null: none, the server picks).
  String? get zoneId => _zone;

  bool _started = false;

  /// F1: counts the zone changes, so a read started before one is not put
  /// in use after it.
  int _zoneEpoch = 0;

  /// D12-5: when the open stream last sent a line (heartbeats every 15 s,
  /// D12-7); null while no stream is open.
  DateTime? _lastLine;

  /// D12-5: a stream with a line this recent is alive; a resume keeps it.
  static const freshFor = Duration(seconds: 20);

  @visibleForTesting
  bool get streamFresh {
    final last = _lastLine;
    return _stream != null &&
        last != null &&
        _now().difference(last) < freshFor;
  }

  final http.Client _client;
  final Uri _base;
  final Future<String?> Function() _token;
  final DriverConfigCache _cache;
  final Future<void> Function()? renewSession;

  /// Contract v0.10.0 §19: a `config_published` with doc `content` (the
  /// Content page published) goes here instead of a config fetch.
  final void Function()? onContentPublished;

  /// Contract v0.11.0 §21: a `config_published` with doc `zones` (a zone
  /// was created, changed, opened or closed) goes here.
  final void Function()? onZonesPublished;

  /// Contract v0.18.6 §32 (G4-F6): a `config_published` with doc `events`
  /// (an event of the driver's country was created, changed or deleted)
  /// goes here.
  final void Function()? onEventsPublished;

  /// Contract v0.18.45 §68 (L-a Q7 "Live push"): the booked rides must be
  /// read again (`GET /driver/reservations`). Called on each
  /// `driver_reservations_changed` (a hint only) and each time the stream
  /// opens, so a reconnect catches what was missed while it was down.
  final void Function()? onReservationsChanged;

  /// Contract v0.18.145 (`contract.json#loadCut.airportQueueLive`): the
  /// driver's place in an airport line must be read again. Called on each
  /// `airport_queue_changed` (a hint only) and each time the stream opens.
  final void Function()? onAirportQueueChanged;
  final Duration retryAfter;

  /// Owner 2026-11-10: a refused stream waits [retryAfter] (5 s), then
  /// doubles each failure (10, 20, 40) up to [retryMax] (60 s), with a
  /// small random jitter (±10 %); a connected stream starts again at 5 s.
  /// Owner 2026-11-13 (R3 "Yes, update rule", contract v0.18.83
  /// `realtime.connectedRule`): connected means the stream delivered an
  /// event or stayed up [streamConnectedAfter] (30 s); a 200 alone is not
  /// connected, so a stream the busy server ends right after it opened
  /// is one more failed try and quick repeated closes back off.
  final Duration retryMax;
  final math.Random _random;
  int _failures = 0;

  /// When the open stream answered 200; null while none is open.
  DateTime? _openedAt;

  /// The Retry-After of the last refused stream (503 / 429, at most 60 s).
  Duration? _refusedFor;

  /// The wait before the next reconnect (counts one more failure); never
  /// sooner than a Retry-After the server sent.
  Duration nextRetryWait() {
    final floor = _refusedFor;
    _refusedFor = null;
    final wait = _backoffWait();
    return floor != null && floor > wait ? floor : wait;
  }

  Duration _backoffWait() {
    final doubled = retryAfter * math.pow(2, math.min(_failures, 16)).toInt();
    _failures++;
    final capped = doubled > retryMax ? retryMax : doubled;
    final factor = 0.9 + 0.2 * _random.nextDouble();
    final ms = (capped.inMilliseconds * factor).round().clamp(
      retryAfter.inMilliseconds,
      retryMax.inMilliseconds,
    );
    return Duration(milliseconds: ms);
  }

  final Duration requestTimeout;

  DriverAppConfig? _current;
  final Map<String?, Future<DriverAppConfig?>> _inFlight = {};
  StreamSubscription<String>? _stream;
  Timer? _retry;
  bool _watching = false;

  /// Job 3 / L19: each [_connect] has its own number; only the newest one
  /// may keep a stream or reconnect, so a resume never leaves two open.
  int _generation = 0;
  bool _disposed = false;

  /// The document in use, or null while the app runs on its own settings.
  DriverAppConfig? get current => _current;

  Uri _uri(String path, {String? zoneId}) => _base.replace(
    path: '${_base.path}$path',
    queryParameters: zoneId == null ? null : {'zoneId': zoneId},
  );

  Future<Map<String, String>> _headers(String accept) async {
    final token = await _token();
    return {
      'Accept': accept,
      'X-Api-Version': '0.5',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// Loads the last document kept on the device (the zone's own copy),
  /// then asks the server.
  Future<void> start() async {
    _started = true;
    final zone = _zoneSource();
    _zone = zone;
    final epoch = _zoneEpoch;
    Map<String, dynamic>? cached;
    try {
      cached = await _cache.read(zone);
    } catch (error) {
      DriverLog.warn('driver_config.cache_read_failed: $error');
    }
    // F1: [zoneChanged] ran while the copy was read: its zone and its
    // document stay; this older read is not put back.
    if (epoch != _zoneEpoch || _disposed) {
      await refresh();
      return;
    }
    if (cached != null) _take(cached);
    await refresh();
  }

  /// G17: the zone the driver is in may have changed (a trip started, a
  /// new position, the zone list arrived). Another zone than the one
  /// followed: its saved copy is put in use at once (else, for another
  /// country, the numbers go back to the default until the new document
  /// arrives), it is read from the server and the stream opens again for
  /// it. The same zone, or none known: nothing happens.
  Future<void> zoneChanged() async {
    if (!_started || _disposed) return;
    final zone = _zoneSource();
    if (zone == _zone) return;
    _zone = zone;
    final epoch = ++_zoneEpoch;
    Map<String, dynamic>? cached;
    try {
      // §89: no zone known: the server picks; the document stays until
      // its answer.
      if (zone != null) cached = await _cache.read(zone);
    } catch (error) {
      DriverLog.warn('driver_config.cache_read_failed: $error');
    }
    if (epoch != _zoneEpoch || _disposed) return;
    if (zone == null) {
      // Nothing to show first.
    } else if (cached != null) {
      _take(cached);
    } else if (_currentZone != zone && !_sameCountry(zone, _currentZone)) {
      // Never another country's numbers while the zone's own load (a
      // country the zone list does not name counts as another).
      EmergencyNumbers.reset();
      SosContactsSmsConfig.reset();
    }
    if (_watching) {
      // L20 fix: a connect still waiting for its answer (the zone-less one
      // opened at sign-in) is outdated too; its answer is closed on arrival.
      _generation++;
      _retry?.cancel();
      _retry = null;
      unawaited(_stream?.cancelQuietly());
      _stream = null;
      _lastLine = null;
    }
    await refresh();
    if (_watching && _zone == zone && !_disposed) {
      // L20 stream: the one stream keeps the zone it opened with; it opens
      // again for the new one.
      if (_external) onStreamZoneChanged?.call();
      unawaited(_connect());
    }
  }

  /// True only when the zone list names the same country for both.
  static bool _sameCountry(String a, String? b) {
    final country = DriverZones.byId(a)?.country;
    return country != null && country == DriverZones.byId(b)?.country;
  }

  /// Puts a kept or served [document] in use (another zone's replaces the
  /// one in use whatever its version).
  bool _take(Map<String, dynamic> document) {
    // v0.18.57 §79: the country's emergency numbers, offline too.
    EmergencyNumbers.accept(document['emergencyNumbers']);
    // v0.18.101 §92 (BQ-V34): whether SOS texts the emergency contacts.
    SosContactsSmsConfig.accept(document['sosContactsSms']);
    // v0.18.346 (contract.json#driverSound): the country's start values of
    // Sound & voice and Accessibility; missing (an older server) = the
    // standard ones. The driver's own choices still win.
    SoundSettings.acceptConfig(document['driverSound']);
    // v0.18.122 L20 stream (contract.json#driverOneStream): the zone's
    // realtime.oneStream; missing (an older server) = off.
    final realtime = document['realtime'];
    final one = realtime is Map && realtime['oneStream'] == true;
    final used = _use(
      DriverAppConfig.fromJson(document),
      zone: _zoneOf(document),
      oneStream: one,
      // v0.18.150 (contract.json#driverOneStreamFallback): the backup
      // numbers; missing or out of range = 3 / 10.
      fallback: OneStreamFallback.fromJson(
        realtime is Map ? realtime['oneStreamFallback'] : null,
      ),
    );
    // v0.18.154 P16c (contract.json#appUpdate): the zone's minimum app
    // version and store links of the document now in use.
    if (used) MinAppVersion.accept(document['appUpdate']);
    // v0.18.158 (contract.json#crashCatcher.setting): the zone's crash
    // reports switch of the document now in use (missing = on).
    if (used) {
      CrashCatcher.acceptSwitch(
        document['crashReports'],
        zoneId: document['zoneId'] is String
            ? document['zoneId'] as String
            : null,
      );
    }
    return used;
  }

  /// L20 stream: whether the zone's document in use says to open ONE live
  /// connection (`GET /driver/stream`) instead of the offer feed + this
  /// stream (`DriverAppConfig.realtime.oneStream`, default off).
  bool get oneStream => _oneStream;
  bool _oneStream = false;

  /// L20 stream backup (v0.18.150): after how many failed tries of the one
  /// stream the offer feed opens the two old streams, and for how long
  /// (`DriverAppConfig.realtime.oneStreamFallback`, default 3 / 10 min).
  OneStreamFallback get oneStreamFallback => _oneStreamFallback;
  OneStreamFallback _oneStreamFallback = const OneStreamFallback();

  /// L20 stream: while true the offer feed's one stream carries this
  /// stream's events ([deliver]) and this class opens no stream of its own.
  bool get onOneStream => _external;
  bool _external = false;

  /// L20 stream: the zone the one stream must name (null: the server picks).
  String? get streamZone => _zone;

  /// L20 stream: the config half of the one stream's id: the version in use
  /// for [streamZone] (0 when none, so the server sends the newest).
  int get streamVersion {
    final zone = _zone;
    return _current != null && zone != null && zone == _currentZone
        ? _current!.version
        : 0;
  }

  /// L20 stream: the zone changed while on the one stream; it opens again
  /// for the new zone (set by `linkOneStream`).
  void Function()? onStreamZoneChanged;

  /// L20 stream: the offer feed took the settings events over (true) or
  /// gave them back (false). Taking over closes this class's own stream;
  /// giving back opens it again (when followed).
  void useOneStream(bool on) {
    if (on == _external) return;
    _external = on;
    if (on) {
      _generation++;
      _retry?.cancel();
      _retry = null;
      _endUptime();
      unawaited(_stream?.cancelQuietly());
      _stream = null;
      _lastLine = null;
    } else if (_watching && !_disposed) {
      unawaited(_connect());
    }
  }

  /// L20 stream: the one stream (re)opened: as on every (re)connect of the
  /// settings stream, the booked rides are read again (§68).
  void oneStreamOpened() {
    onReservationsChanged?.call();
    onAirportQueueChanged?.call();
  }

  /// L20 stream: one settings event from the one stream.
  void deliver(Map<String, dynamic> event) {
    if (_disposed) return;
    _event(event);
  }

  /// Asks the server for the document; concurrent calls share one request.
  Future<DriverAppConfig?> refresh() {
    final zone = _zone;
    return _inFlight[zone] ??= _fetch(zone).whenComplete(() {
      // A block, not an arrow: remove() returns this future itself.
      _inFlight.remove(zone);
    });
  }

  Future<DriverAppConfig?> _fetch(String? zone) async {
    try {
      // Contract v0.18.2 `auth.beforeSignIn`: no session, no call (the
      // app's own settings are used until the driver signs in).
      final token = await _token();
      if (token == null || token.isEmpty) return _current;
      final uri = _uri('/driver/config', zoneId: zone);
      var response = await _client
          .get(uri, headers: await _headers('application/json'))
          .timeout(requestTimeout);
      if (response.statusCode == 401 && renewSession != null) {
        await renewSession!();
        // Asked again only with a renewed token: a 401 is never retried
        // with the token the server just refused.
        final renewed = await _token();
        if (renewed == null || renewed.isEmpty || renewed == token) {
          return _current;
        }
        response = await _client
            .get(uri, headers: await _headers('application/json'))
            .timeout(requestTimeout);
      }
      if (response.statusCode != 200) return _current;
      final raw = jsonDecode(response.body);
      if (raw is! Map || raw['version'] is! int) return _current;
      // G17: the zone changed while this was asked; its own read follows.
      if (zone != _zone || _disposed) return _current;
      final document = Map<String, dynamic>.from(raw);
      if (_take(document)) {
        try {
          await _cache.write(document, zoneId: _zoneOf(document) ?? zone);
        } catch (error) {
          DriverLog.warn('driver_config.cache_write_failed: $error');
        }
      }
    } catch (error) {
      DriverLog.warn('driver_config.fetch_failed: $error');
    }
    return _current;
  }

  /// Puts [next] in use unless the app has the same or a newer version of
  /// the same zone (G17: another zone's document always replaces it).
  bool _use(
    DriverAppConfig next, {
    String? zone,
    bool oneStream = false,
    OneStreamFallback fallback = const OneStreamFallback(),
  }) {
    final known = _current;
    final sameZone = known == null || zone == null || zone == _currentZone;
    if (known != null && sameZone && known.version >= next.version) {
      return false;
    }
    final moved = known != null && !sameZone;
    _oneStream = oneStream;
    _oneStreamFallback = fallback;
    _current = next;
    _currentZone = zone ?? _currentZone;
    next.apply();
    if (!_disposed) notifyListeners();
    if (moved) onZoneChanged?.call();
    return true;
  }

  /// Follows `config_published` and fetches each newer document at once;
  /// reconnects after [retryAfter] when the stream ends or fails.
  Future<void> watch() async {
    if (_watching) return;
    _watching = true;
    try {
      _lifecycle ??= AppLifecycleListener(onHide: _onHide, onShow: _onShow);
    } catch (_) {
      // No binding (a plain test): never hidden.
    }
    await _connect();
  }

  Future<void> _connect() async {
    // L20 stream: the offer feed's one stream carries the settings events.
    if (_disposed || !_watching || _external || _hiddenClosed) return;
    final generation = ++_generation;
    bool stale() => generation != _generation || _disposed || !_watching;
    try {
      // Contract v0.18.2 `auth.beforeSignIn`: no session, no stream; the
      // app starts watching again once the driver signs in ([watch]).
      final token = await _token();
      if (token == null || token.isEmpty) {
        stop();
        return;
      }
      final zone = _zone;
      final request =
          http.Request('GET', _uri('/driver/config/stream', zoneId: zone))
            ..headers.addAll({
              ...await _headers('text/event-stream'),
              // §89: versions are counted per zone. Only the version of
              // the zone asked for (never another zone's, and none when
              // the server picks the zone).
              if (_current != null && zone != null && zone == _currentZone)
                'Last-Event-ID': '${_current!.version}',
            });
      final response = await _client.send(request).timeout(requestTimeout);
      if (stale()) {
        // A newer connect (or stop) took over while this one waited: its
        // response is closed at once, never kept open beside the new one.
        unawaited(response.stream.listen(null).cancelQuietly());
        return;
      }
      if (response.statusCode != 200) {
        unawaited(response.stream.drain<void>().catchError((_) {}));
        _refusedFor = streamRetryAfter(response.statusCode, response.headers);
        if (response.statusCode == 401) {
          await renewSession?.call();
          // A 401 is never retried in a loop: the stream opens again only
          // with a renewed token, else after the next sign-in.
          final renewed = await _token();
          if (renewed == null || renewed.isEmpty || renewed == token) {
            stop();
            return;
          }
        }
        _reconnect();
        return;
      }
      final data = StringBuffer();
      // Owner R3: a 200 alone is not connected; the backoff starts again
      // only after an event or [streamConnectedAfter] up ([_endUptime]).
      // A stream a resume or a zone change replaced counts its own uptime.
      _endUptime();
      _openedAt = _now();
      // §68: every (re)connect reads the booked rides again; v0.18.145 the
      // airport queue too.
      onReservationsChanged?.call();
      onAirportQueueChanged?.call();
      // Those reads may replace this stream (a sign-out): then it is closed
      // at once, never kept open beside the next one.
      if (stale()) {
        _openedAt = null;
        unawaited(response.stream.listen(null).cancelQuietly());
        return;
      }
      // D12-5: only a received line shows the stream is alive.
      _lastLine = null;
      // L20 fix: never two open: one kept before is closed first.
      unawaited(_stream?.cancelQuietly());
      _stream = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
              _lastLine = _now();
              if (line.startsWith('data:')) {
                data.write(line.substring(5).trim());
                return;
              }
              if (line.isNotEmpty || data.isEmpty) return;
              final raw = data.toString();
              data.clear();
              try {
                final event = jsonDecode(raw);
                // A real event: the stream is connected (owner R3).
                if (event is Map && !stale()) _failures = 0;
                // An event of a replaced stream is not handled.
                if (event is Map && !stale()) _event(event);
              } on FormatException {
                // A broken event is skipped; the next one or a restart fixes it.
              }
            },
            onDone: () {
              if (!stale()) _reconnect();
            },
            onError: (Object _) {
              if (!stale()) _reconnect();
            },
            cancelOnError: true,
          );
    } catch (error) {
      DriverLog.warn('driver_config.stream_failed: $error');
      if (!stale()) _reconnect();
    }
  }

  /// One settings event: from this class's own stream, or (L20 stream) from
  /// the offer feed's one stream ([deliver]).
  void _event(Map<dynamic, dynamic> event) {
    if (event['kind'] == 'driver_reservations_changed') {
      onReservationsChanged?.call();
      return;
    }
    if (event['kind'] == 'airport_queue_changed') {
      onAirportQueueChanged?.call();
      return;
    }
    if (event['kind'] != 'config_published') return;
    if (event['doc'] == 'content') {
      onContentPublished?.call();
      return;
    }
    if (event['doc'] == 'zones') {
      onZonesPublished?.call();
      return;
    }
    if (event['doc'] == 'events') {
      onEventsPublished?.call();
      return;
    }
    final version = event['version'];
    // §89: "newer" only within the same zone.
    final eventZone = event['zoneId'];
    final otherZone =
        (eventZone is String && eventZone != _currentZone) ||
        (_zone != null && _zone != _currentZone);
    if (version is! int || otherZone || version > (_current?.version ?? 0)) {
      unawaited(refresh());
    }
  }

  /// Job 3 / L19: the app is on screen again. The settings are read again
  /// (a phone in the background may have missed `config_published`, and
  /// its stream may have died without a word); a followed stream opens
  /// again at once.
  Future<DriverAppConfig?> resumed() {
    // G17: the phone may be in another zone than when it went away.
    unawaited(zoneChanged());
    // D12-5: a stream that sent a line in the last [freshFor] missed
    // nothing; keep it and skip the read (a short trip out of the app).
    if (_watching && !_disposed && streamFresh) {
      return Future<DriverAppConfig?>.value(current);
    }
    if (_watching && !_disposed) {
      _retry?.cancel();
      _retry = null;
      unawaited(_stream?.cancelQuietly());
      _stream = null;
      unawaited(_connect());
    }
    return refresh();
  }

  /// Stops following the stream (signed out, or the server refused the
  /// session); [watch] starts it again.
  void stop() {
    _watching = false;
    _hiddenClosed = false;
    _generation++;
    _openedAt = null;
    _retry?.cancel();
    _retry = null;
    unawaited(_stream?.cancelQuietly());
    _stream = null;
  }

  /// Owner R3: a stream that stayed open [streamConnectedAfter] was
  /// connected, so the next wait is the shortest again.
  void _endUptime() {
    final opened = _openedAt;
    _openedAt = null;
    if (opened != null && _now().difference(opened) >= streamConnectedAfter) {
      _failures = 0;
    }
  }

  void _reconnect() {
    _endUptime();
    _stream = null;
    if (_disposed || !_watching || _hiddenClosed) return;
    _retry?.cancel();
    _retry = Timer(nextRetryWait(), () {
      unawaited(refresh());
      unawaited(_connect());
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _watching = false;
    _lifecycle?.dispose();
    _lifecycle = null;
    _retry?.cancel();
    unawaited(_stream?.cancelQuietly());
    super.dispose();
  }
}
