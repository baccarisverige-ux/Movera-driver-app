import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/logging/trace_log.dart';

/// D-C (owner test 2026-12-12, build 69, phone locked on Wi-Fi only): after
/// 23:21:5xZ the server heard nothing for 25 min while the app kept trying
/// (Sentry: 100+ no-answer failures held). These tests rule out our code:
/// a refresh does not break later calls, and a network that comes back is
/// used at once, with the app still in the background (no unlock, no
/// lifecycle event).
void main() {
  const base = 'https://api.test.movera.se';

  group('the bug log says why a call got no answer', () {
    late TraceLog saved;
    late TraceLog trace;

    setUp(() {
      saved = TraceLog.instance;
      trace = TraceLog.instance = TraceLog();
    });
    tearDown(() => TraceLog.instance = saved);

    Future<Map<String, Object>> failWith(Object error) async {
      final api = ApiClient(
        client: MockClient((request) async => throw error),
        baseUri: Uri.parse(base),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      );
      await expectLater(
        api.post(LiveLocationReporter.locationPath, body: {'fixes': []}),
        throwsA(anything),
      );
      return trace.events.lastWhere((e) => e.a == 'net' && e.n == 'error').f;
    }

    test(
      'no route (errno 51): kind socket, code 51, ms; never the message',
      () async {
        final f = await failWith(
          _SocketClientException(
            const SocketException(
              'Connection failed',
              osError: OSError('Network is unreachable', 51),
              address: null,
            ),
          ),
        );
        expect(f['result'], 'offline');
        expect(f['kind'], 'socket');
        expect(f['code'], 51);
        expect(f.containsKey('ms'), isTrue);
        expect(f.values.join(' '), isNot(contains('unreachable')));
        expect(f.values.join(' '), isNot(contains('Connection failed')));
      },
    );

    test(
      'host lookup (errno 8) and a plain client error are told apart',
      () async {
        final lookup = await failWith(
          _SocketClientException(
            const SocketException(
              "Failed host lookup: 'api.test.movera.se'",
              osError: OSError('nodename nor servname provided', 8),
            ),
          ),
        );
        expect([lookup['kind'], lookup['code']], ['socket', 8]);
        expect(lookup.values.join(' '), isNot(contains('movera.se')));
        final plain = await failWith(http.ClientException('Connection closed'));
        expect(plain['kind'], 'client');
        expect(plain.containsKey('code'), isFalse);
      },
    );

    test('a timeout is kind timeout', () async {
      final api = ApiClient(
        client: MockClient(
          (request) => Completer<http.Response>().future, // never answers
        ),
        baseUri: Uri.parse(base),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        timeout: const Duration(milliseconds: 20),
      );
      await expectLater(
        api.post(LiveLocationReporter.locationPath, body: {'fixes': []}),
        throwsA(anything),
      );
      final f = trace.events.lastWhere((e) => e.a == 'net' && e.n == 'error').f;
      expect([f['result'], f['kind']], ['timeout', 'timeout']);
    });
  });

  test('after a refresh every later call goes out with the new token on the '
      'same client (nothing is rebuilt or stopped)', () async {
    final tokens = MemoryTokenStore()..save(access: 'old', refresh: 'r1');
    final seen = <String>[];
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == ApiClient.refreshPath) {
          return http.Response(
            jsonEncode({'accessToken': 'new', 'refreshToken': 'r2'}),
            200,
          );
        }
        final auth = request.headers['Authorization'];
        seen.add('$auth');
        if (auth == 'Bearer old') return http.Response('{}', 401);
        return http.Response(jsonEncode({'accepted': 1}), 200);
      }),
      baseUri: Uri.parse(base),
      tokens: tokens,
    );
    for (var i = 0; i < 30; i++) {
      await api.post(LiveLocationReporter.locationPath, body: {'fixes': []});
    }
    expect(seen.first, 'Bearer old');
    expect(seen.skip(1), everyElement('Bearer new'));
    expect(seen, hasLength(31), reason: 'one retry after the refresh, then 29');
  });

  test('network down for 25 min in the background, then back while still '
      'locked: the next tick posts, renews the expired token itself and '
      'sends the queued fixes still taken', () async {
    var now = DateTime.utc(2026, 12, 12, 23, 21, 50);
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    var networkUp = true;
    var tokenExpired = false;
    final posted = <int>[];
    var refreshes = 0;
    final api = ApiClient(
      client: MockClient((request) async {
        if (!networkUp) throw http.ClientException('Connection failed');
        if (request.url.path == ApiClient.refreshPath) {
          refreshes++;
          tokenExpired = false;
          return http.Response(
            jsonEncode({'accessToken': 'a2', 'refreshToken': 'r2'}),
            200,
          );
        }
        if (tokenExpired && request.headers['Authorization'] == 'Bearer a1') {
          return http.Response('{}', 401);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        posted.add((body['fixes'] as List).length);
        return http.Response(jsonEncode({'accepted': 1}), 200);
      }),
      baseUri: Uri.parse(base),
      tokens: tokens,
    );
    final reporter = LiveLocationReporter(
      api: api,
      location: _MovingGps(() => now),
      every: const Duration(hours: 1),
      now: () => now,
      restampHeldFix: false,
    );
    expect(await reporter.sendNow(fresh: true), isTrue);
    expect(posted, [1]);

    networkUp = false;
    tokenExpired = true; // the 15-min token runs out during the outage
    var failed = 0;
    for (var i = 0; i < 150; i++) {
      now = now.add(const Duration(seconds: 10));
      if (!await reporter.sendNow(fresh: true)) failed++;
    }
    expect(failed, 150, reason: 'every attempt fails while down (no answer)');
    expect(refreshes, 0);

    networkUp = true; // back, phone still locked: no resume, no lifecycle
    now = now.add(const Duration(seconds: 10));
    expect(await reporter.sendNow(fresh: true), isTrue);
    expect(refreshes, 1, reason: '401 -> one refresh -> retry');
    // Kept: the newest 30 queued fixes, of which those younger than 10 min
    // go with the new one.
    expect(posted.last, greaterThan(1));
    expect(posted.last, lessThanOrEqualTo(LiveLocationReporter.maxQueued + 1));
    now = now.add(const Duration(seconds: 10));
    expect(await reporter.sendNow(fresh: true), isTrue);
    expect(posted.last, 1, reason: 'back to one fix per tick');
  });
}

/// A GPS that answers a new fix on every read (the stream is unused here).
class _MovingGps implements DriverLocationRepository {
  _MovingGps(this.now);
  final DateTime Function() now;
  var _n = 0;

  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: GeoPoint(59.33 + (_n++) * 0.0001, 18.06),
    accuracyMeters: 5,
    measuredAt: now(),
  );

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

/// package:http's IOClient throws its ClientException wrapper of a
/// SocketException; the same shape here.
class _SocketClientException extends http.ClientException
    implements SocketException {
  _SocketClientException(this.cause) : super(cause.message);
  final SocketException cause;

  @override
  InternetAddress? get address => cause.address;

  @override
  OSError? get osError => cause.osError;

  @override
  int? get port => cause.port;
}
