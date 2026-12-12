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
import 'package:movera/core/logging/sentry_extras.dart';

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

    test('an entry written before the update is moved on the first read '
        'and stays readable once the phone is locked', () async {
      final keychain = _Keychain()..legacy['s'] = 'v';
      final store = MigratingSecureKeyValue(
        primary: keychain.primaryView,
        legacy: keychain.legacyView,
      );
      expect(await store.read('s'), 'v');
      expect(keychain.primary['s'], 'v');
      expect(keychain.legacy.containsKey('s'), isFalse);
      keychain.locked = true;
      expect(await store.read('s'), 'v', reason: 'first-unlock item');
    });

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
      keychain.locked = false;
      expect(await store.read('s'), 'v');
      keychain.locked = true;
      expect(await store.read('s'), 'v');
    });

    test(
      'a write replaces an old-accessibility entry (no duplicate)',
      () async {
        final keychain = _Keychain()..legacy['s'] = 'old';
        final store = MigratingSecureKeyValue(
          primary: keychain.primaryView,
          legacy: keychain.legacyView,
        );
        await store.write('s', 'new');
        expect(keychain.primary['s'], 'new');
        expect(keychain.legacy.containsKey('s'), isFalse);
        await store.delete('s');
        expect(keychain.primary.containsKey('s'), isFalse);
      },
    );

    test('a failed move never loses the session', () async {
      final keychain = _Keychain()
        ..legacy['s'] = 'v'
        ..primaryWriteFails = true;
      final store = MigratingSecureKeyValue(
        primary: keychain.primaryView,
        legacy: keychain.legacyView,
      );
      expect(await store.read('s'), 'v');
      expect(keychain.legacy['s'], 'v', reason: 'put back');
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
/// [primary] (after first unlock). While [locked], legacy reads throw.
class _Keychain {
  final Map<String, String> primary = {};
  final Map<String, String> legacy = {};
  bool locked = false;
  bool primaryWriteFails = false;

  SecureKeyValue get primaryView => _View(
    read: (k) async => primary[k],
    write: (k, v) async {
      if (primaryWriteFails) throw StateError('write failed');
      if (legacy.containsKey(k)) throw StateError('duplicate item');
      primary[k] = v;
    },
    delete: (k) async => primary.remove(k),
  );

  SecureKeyValue get legacyView => _View(
    read: (k) async {
      if (locked) throw StateError('interaction not allowed');
      return legacy[k];
    },
    write: (k, v) async => legacy[k] = v,
    delete: (k) async => legacy.remove(k),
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
