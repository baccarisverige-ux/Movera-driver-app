import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/secure_token_store.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/logging/sentry_allow.dart';
import 'package:movera/core/logging/sentry_extras.dart';
import 'package:movera/core/logging/sentry_start_app.dart';

/// D-B (2026-12-12). Server prod log 16:36:30-16:44:50Z: POST
/// /api/v1/driver/location answered 401 every 10 s with no POST /auth/refresh
/// in between; Sentry MOVERA-DRIVER-1/-3: 66 network-error events from one
/// iPhone in the background, none with a user id. Cause: the session entry
/// was in a Keychain item readable only while unlocked.
void main() {
  const base = 'https://api.test.movera.se';

  group('the session is readable on a locked iPhone', () {
    test('options: after first unlock, this device only', () {
      expect(
        sessionKeychainOptions.accessibility,
        KeychainAccessibility.first_unlock_this_device,
      );
    });

    for (final filters in [true, false]) {
      final how = filters
          ? 'the new-options read cannot see the old item'
          : 'the new-options read CAN see the old item';
      test('$how: the move is certain (new name, new options) and the entry '
          'is readable once the phone is locked', () async {
        final keychain = _Keychain(primarySeesLegacy: !filters)
          ..legacy['s'] = 'v';
        final store = MigratingSecureKeyValue(
          primary: keychain.primaryView,
          legacy: keychain.legacyView,
        );
        expect(await store.read('s'), 'v');
        expect(keychain.primary[MigratingSecureKeyValue.newKey('s')], 'v');
        expect(keychain.legacy.containsKey('s'), isFalse);
        keychain.locked = true;
        expect(await store.read('s'), 'v', reason: 'first-unlock item');
      });
    }

    test('before the move a locked phone still cannot read (as before); '
        'the move happens at the next unlocked read', () async {
      final keychain = _Keychain()
        ..legacy['s'] = 'v'
        ..locked = true;
      final store = MigratingSecureKeyValue(
        primary: keychain.primaryView,
        legacy: keychain.legacyView,
      );
      await expectLater(store.read('s'), throwsA(isA<StateError>()));
      expect(keychain.legacy['s'], 'v', reason: 'nothing deleted');
      keychain.locked = false;
      expect(await store.read('s'), 'v');
      keychain.locked = true;
      expect(await store.read('s'), 'v');
    });

    test('write-then-delete: a process that dies after the new write keeps '
        'the session; the old item goes at a later read', () async {
      final keychain = _Keychain()
        ..legacy['s'] = 'v'
        ..legacyDeleteFails = true; // the "kill" right after the new write
      final first = MigratingSecureKeyValue(
        primary: keychain.primaryView,
        legacy: keychain.legacyView,
      );
      expect(await first.read('s'), 'v');
      expect(keychain.primary[MigratingSecureKeyValue.newKey('s')], 'v');
      expect(keychain.legacy['s'], 'v', reason: 'both exist after the kill');
      keychain.legacyDeleteFails = false;
      final restarted = MigratingSecureKeyValue(
        primary: keychain.primaryView,
        legacy: keychain.legacyView,
      );
      expect(await restarted.read('s'), 'v');
      expect(keychain.legacy.containsKey('s'), isFalse);
    });

    test(
      'a failed new write never loses the session (old item kept)',
      () async {
        final keychain = _Keychain()
          ..legacy['s'] = 'v'
          ..primaryWriteFails = true;
        final store = MigratingSecureKeyValue(
          primary: keychain.primaryView,
          legacy: keychain.legacyView,
        );
        expect(await store.read('s'), 'v');
        expect(keychain.legacy['s'], 'v');
      },
    );

    test('a save writes the new item and removes the old; sign-out removes '
        'both', () async {
      final keychain = _Keychain()..legacy['s'] = 'old';
      final store = MigratingSecureKeyValue(
        primary: keychain.primaryView,
        legacy: keychain.legacyView,
      );
      await store.write('s', 'new');
      expect(keychain.primary[MigratingSecureKeyValue.newKey('s')], 'new');
      expect(keychain.legacy.containsKey('s'), isFalse);
      expect(await store.read('s'), 'new');
      await store.delete('s');
      expect(keychain.primary, isEmpty);
      expect(keychain.legacy, isEmpty);
    });

    test('SecureTokenStore over the native store reads the tokens while '
        'locked after one unlocked read', () async {
      final keychain = _Keychain()
        ..legacy[SecureTokenStore.sessionKey] = jsonEncode({
          'access': 'a',
          'refresh': 'r',
        });
      final tokens = SecureTokenStore(
        override: NativeSecureTokenStore(
          MigratingSecureKeyValue(
            primary: keychain.primaryView,
            legacy: keychain.legacyView,
          ),
        ),
      );
      expect(await tokens.readAccess(), 'a');
      keychain.locked = true;
      expect(await tokens.readAccess(), 'a');
      expect(await tokens.readRefresh(), 'r');
    });
  });

  group('401: one refresh, then stop', () {
    test('no readable session: the position post is not sent (no 401 to the '
        'server); other calls are unchanged', () async {
      var sent = 0;
      final api = ApiClient(
        client: MockClient((request) async {
          sent++;
          return http.Response('{"code":"unauthorized"}', 401);
        }),
        baseUri: Uri.parse(base),
        tokens: MemoryTokenStore(),
      );
      for (var i = 0; i < 3; i++) {
        await expectLater(
          api.post(
            '/api/v1/driver/location',
            body: {'fixes': []},
            requireSession: true,
          ),
          throwsA(
            isA<ApiError>()
                .having((e) => e.statusCode, 'statusCode', 401)
                .having((e) => e.code, 'code', ApiClient.noSession),
          ),
        );
      }
      expect(sent, 0);
      await expectLater(
        api.post('/api/v1/driver/trips/t/sos', body: {}),
        throwsA(isA<ApiError>()),
      );
      expect(sent, 1, reason: 'any other call (an SOS) still goes out');
    });

    test('a 401 renews once; a refused renewal ends the session and the next '
        'calls are not sent', () async {
      final paths = <String>[];
      var expired = 0;
      final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
      final api = ApiClient(
        client: MockClient((request) async {
          paths.add(request.url.path);
          return http.Response('{"code":"unauthorized"}', 401);
        }),
        baseUri: Uri.parse(base),
        tokens: tokens,
        onSessionExpired: () async => expired++,
      );
      await expectLater(
        api.post('/api/v1/driver/location', body: {'fixes': []}),
        throwsA(isA<ApiError>()),
      );
      expect(paths, ['/api/v1/driver/location', ApiClient.refreshPath]);
      expect(expired, 1);
      for (var i = 0; i < 5; i++) {
        await expectLater(
          api.post(
            '/api/v1/driver/location',
            body: {'fixes': []},
            requireSession: true,
          ),
          throwsA(isA<ApiError>()),
        );
      }
      expect(paths, hasLength(2), reason: 'nothing more reaches the server');
    });

    test('signed out during a trip: the position posts stop', () async {
      final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode({'accepted': 1}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
      final live = LiveDriverServices(
        client: client,
        origin: Uri.parse(base),
        tokens: tokens,
        api: ApiClient(
          client: client,
          baseUri: Uri.parse(base),
          tokens: tokens,
        ),
        location: _StillGps(),
      );
      final session = DriverSessionController(initialOnline: true);
      addTearDown(session.dispose);
      live.attach(session);
      session.beginTrip('trip');
      expect(live.presence.onTrip, isTrue);
      live.reporter.start();
      expect(live.reporter.running, isTrue);
      live.signedOut();
      expect(live.reporter.running, isFalse);
    });
  });

  group('locked Keychain (phone restarted, not yet unlocked)', () {
    test('no session readable: no sign-out, the trip stays, the fixes stay '
        'queued and go out after unlock', () async {
      final tokens = _LockableTokens();
      final posts = <List<dynamic>>[];
      var expired = 0;
      final client = MockClient((request) async {
        if (request.url.path == LiveLocationReporter.locationPath) {
          posts.add((jsonDecode(request.body) as Map)['fixes'] as List);
        }
        return http.Response(
          jsonEncode({'accepted': 1}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = ApiClient(
        client: client,
        baseUri: Uri.parse(base),
        tokens: tokens,
        onSessionExpired: () async => expired++,
      );
      final reporter = LiveLocationReporter(
        api: api,
        location: _StillGps(),
        every: const Duration(hours: 1),
        restampHeldFix: false,
        inFront: () => false,
      );
      tokens.locked = true;
      expect(await reporter.sendNow(fresh: true), isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(await reporter.sendNow(fresh: true), isFalse);
      expect(posts, isEmpty, reason: 'nothing sent without a token');
      expect(expired, 0, reason: 'never signed out for a locked Keychain');
      expect(reporter.unsent, hasLength(2), reason: 'the fixes stay queued');
      tokens.locked = false; // the driver unlocks the phone
      expect(await reporter.sendNow(fresh: true), isTrue);
      expect(posts.single, hasLength(3), reason: 'queued fixes + the new one');
      expect(expired, 0);
    });
  });

  group('background network errors: counted, not sent', () {
    late List<String> sent;
    late bool inFront;
    late SentryNetErrorReporter reporter;

    setUp(() {
      sent = [];
      inFront = false;
      var now = DateTime.utc(2026, 12, 12);
      reporter = SentryNetErrorReporter(
        send: (msg, method, route, code) async => sent.add(msg),
        clock: () => now = now.add(const Duration(minutes: 10)),
        inFront: () => inFront,
      )..enabled = true;
    });

    test('no answer in the background (connection, timeout): not sent, '
        'counted', () {
      expect(
        reporter.report('POST', '/api/v1/driver/location', 'offline'),
        isFalse,
      );
      expect(
        reporter.report('POST', '/api/v1/driver/location', 'timeout'),
        isFalse,
      );
      expect(sent, isEmpty);
      expect(reporter.heldInBackground, 2);
    });

    test('a 5xx answer in the background is still sent (network present)', () {
      expect(reporter.report('POST', '/api/v1/driver/location', 503), isTrue);
      expect(sent, ['Network error: server']);
    });

    test('back on screen: one summary by bucket with the last held call; '
        'the bug log gets the exact count and age', () async {
      final crumbs = <String>[];
      final trace = <Map<String, Object?>>[];
      var now = DateTime.utc(2026, 12, 12, 10);
      final summary = SentryNetErrorReporter(
        send: (msg, method, route, code) async {
          sent.add(msg);
          crumbs.add('$method $route $code');
        },
        clock: () => now,
        inFront: () => inFront,
      )..enabled = true;
      for (var i = 0; i < 12; i++) {
        now = now.add(const Duration(seconds: 10));
        summary.report('POST', '/api/v1/driver/location', 'offline');
      }
      expect(sent, isEmpty);
      inFront = true;
      now = now.add(const Duration(minutes: 1));
      expect(
        flushHeldNetErrors(summary, now: () => now, trace: _Trace(trace)),
        isTrue,
      );
      expect(sent, ['Network errors held in background: 10-99']);
      expect(crumbs, ['POST /api/v1/driver/location null']);
      expect(trace.single['result'], 'held_background');
      expect(trace.single['count'], 12);
      expect(trace.single['ms'], 170000, reason: 'since the first held one');
      expect(summary.heldInBackground, 0);
      expect(
        sentryAllowedMessages,
        containsAll(sentryNetHeldMessages),
        reason: 'the fixed texts pass the allowlist',
      );
    });

    test('the summary is rate-limited like the rest (1 per 5 min); the '
        'count keeps growing meanwhile', () {
      final now = DateTime.utc(2026, 12, 12, 10);
      final limited = SentryNetErrorReporter(
        send: (msg, method, route, code) async => sent.add(msg),
        clock: () => now,
        inFront: () => inFront,
      )..enabled = true;
      limited.report('POST', '/api/v1/driver/location', 'offline');
      inFront = true;
      expect(limited.flushHeld(), isTrue);
      inFront = false;
      limited.report('POST', '/api/v1/driver/location', 'offline');
      inFront = true;
      expect(limited.flushHeld(), isFalse, reason: 'within 5 min');
      expect(limited.heldInBackground, 1);
      expect(sent, ['Network errors held in background: 1-9']);
    });

    test('in front, the held summary goes before the next event', () {
      reporter.report('POST', '/api/v1/driver/location', 'offline');
      inFront = true;
      reporter.report('POST', '/api/v1/driver/location', 'offline');
      expect(sent, [
        'Network errors held in background: 1-9',
        'Network error: connection',
      ]);
    });

    test('in front: a no-answer failure is still sent', () {
      inFront = true;
      expect(
        reporter.report('POST', '/api/v1/driver/location', 'offline'),
        isTrue,
      );
      expect(sent, ['Network error: connection']);
      expect(reporter.heldInBackground, 0);
    });
  });
}

/// A Keychain with two accessibility classes: [legacy] (when unlocked) and
/// [primary] (after first unlock), keyed by name. While [locked], reads of a
/// legacy item throw. [primarySeesLegacy]: a plugin whose new-options read
/// does not filter on the accessibility (it then also sees old items).
class _Keychain {
  _Keychain({this.primarySeesLegacy = false});
  final bool primarySeesLegacy;
  final Map<String, String> primary = {};
  final Map<String, String> legacy = {};
  bool locked = false;
  bool primaryWriteFails = false;
  bool legacyDeleteFails = false;

  SecureKeyValue get primaryView => _View(
    read: (k) async {
      final value = primary[k];
      if (value != null) return value;
      if (primarySeesLegacy && legacy.containsKey(k)) {
        if (locked) throw StateError('interaction not allowed');
        return legacy[k];
      }
      return null;
    },
    write: (k, v) async {
      if (primaryWriteFails) throw StateError('write failed');
      if (legacy.containsKey(k)) throw StateError('duplicate item');
      primary[k] = v;
    },
    delete: (k) async => primary.remove(k),
  );

  SecureKeyValue get legacyView => _View(
    read: (k) async {
      if (!legacy.containsKey(k)) return null;
      if (locked) throw StateError('interaction not allowed');
      return legacy[k];
    },
    write: (k, v) async => legacy[k] = v,
    delete: (k) async {
      if (legacyDeleteFails) throw StateError('killed');
      legacy.remove(k);
    },
  );
}

class _View implements SecureKeyValue {
  _View({
    required Future<String?> Function(String) read,
    required Future<void> Function(String, String) write,
    required Future<void> Function(String) delete,
  }) : _read = read,
       _write = write,
       _delete = delete;
  final Future<String?> Function(String) _read;
  final Future<void> Function(String, String) _write;
  final Future<void> Function(String) _delete;

  @override
  Future<String?> read(String key) => _read(key);
  @override
  Future<void> write(String key, String value) => _write(key, value);
  @override
  Future<void> delete(String key) => _delete(key);
}

class _StillGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    accuracyMeters: 5,
    measuredAt: DateTime.now(),
  );

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

/// Tokens in a Keychain the OS keeps locked: reads give nothing.
class _LockableTokens implements TokenStore {
  bool locked = false;

  @override
  Future<String?> readAccess() async => locked ? null : 'a';

  @override
  Future<String?> readRefresh() async => locked ? null : 'r';

  @override
  Future<void> save({required String access, required String refresh}) async {}

  @override
  Future<void> clear() async {}
}

/// The bug log, recording what reaches it.
class _Trace extends TraceLog {
  _Trace(this.recorded);
  final List<Map<String, Object?>> recorded;

  @override
  void record(
    String area,
    String name, [
    Map<String, Object?> fields = const {},
  ]) => recorded.add(fields);
}
