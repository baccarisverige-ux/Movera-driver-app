import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';

/// A movera-server started on this computer, with a database of its own,
/// for tests of the real Home against the server's own answers.
///
/// `MOVERA_E2E_BASE` (http://127.0.0.1:…), `MOVERA_E2E_DB` (its database's
/// URL, for psql), `MOVERA_E2E_DRIVER` and `MOVERA_E2E_RIDER` (the server's
/// seeded test driver and rider). Without them such a test is skipped.
class RealServer {
  RealServer._(this.base, this._db, this._driver, this._rider);

  final Uri base;
  final String _db, _driver, _rider;

  static RealServer? fromEnvironment() {
    final env = Platform.environment;
    final base = Uri.tryParse(env['MOVERA_E2E_BASE'] ?? '');
    final db = env['MOVERA_E2E_DB'],
        driver = env['MOVERA_E2E_DRIVER'],
        rider = env['MOVERA_E2E_RIDER'];
    if (base == null || db == null || driver == null || rider == null) {
      return null;
    }
    // This computer only, never a server others use.
    if (base.host != '127.0.0.1' || !db.contains('@127.0.0.1:')) {
      throw StateError('MOVERA_E2E_BASE and MOVERA_E2E_DB: 127.0.0.1 only');
    }
    return RealServer._(base, db, driver, rider);
  }

  /// Every call the app made: "GET /api/v1/…".
  final List<String> asked = [];
  late final http.Client _http = _Written(IOClient(), asked);
  String? _riderToken;
  int _keys = 0;

  /// The app's own services, signed in as the driver.
  Future<LiveDriverServices> signIn(DriverLocationRepository gps) async {
    // The test binding answers every call with 400 by itself.
    HttpOverrides.global = null;
    // A new code each time: no wait between the tests.
    await sql('delete from otp_sessions');
    final tokens = MemoryTokenStore();
    final api = ApiClient(client: _http, baseUri: base, tokens: tokens);
    final auth = AuthRepository(api: api, tokens: tokens);
    final code = await auth.requestCode(_driver);
    await auth.verify(code.phone, code.sessionId, '1234');
    return LiveDriverServices(
      client: _http,
      origin: base,
      tokens: tokens,
      api: api,
      location: gps,
      locationEvery: const Duration(seconds: 5),
    );
  }

  /// The rider's own call; the body of the answer.
  Future<Map<String, dynamic>> rider(
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async {
    if (_riderToken == null && !path.startsWith('/auth')) {
      final asked = await rider('POST', '/auth/otp/request', {
        'phone': _rider,
        'app': 'rider',
      });
      final answer = await rider('POST', '/auth/otp/verify', {
        'phone': _rider,
        'app': 'rider',
        'sessionId': asked['sessionId'],
        'code': '1234',
      });
      _riderToken = answer['accessToken'] as String;
    }
    final client = HttpClient();
    try {
      final request = await client.openUrl(
        method,
        base.resolve('/api/v1$path'),
      );
      request.headers
        ..set('X-Api-Version', '0.5')
        ..set('Content-Type', 'application/json')
        ..set(
          'Idempotency-Key',
          'e2e-${DateTime.now().microsecondsSinceEpoch}-${_keys++}',
        );
      if (_riderToken case final token?) {
        request.headers.set('Authorization', 'Bearer $token');
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      if (response.statusCode >= 300) {
        // Never the body of a sign-in.
        throw StateError(
          '$method $path: ${response.statusCode} '
          '${path.startsWith('/auth') ? '' : text}',
        );
      }
      return text.isEmpty
          ? {}
          : Map<String, dynamic>.from(jsonDecode(text) as Map);
    } finally {
      client.close();
    }
  }

  /// The rider cancels the rides an earlier run left open.
  Future<void> noOpenRides() async {
    final open = await sql(
      "select trip_id from trips where status not in "
      "('completed','cancelled_by_rider','cancelled_by_driver','no_show') "
      "and status not like 'cancel%'",
    );
    for (final id in open.split('\n').where((id) => id.isNotEmpty)) {
      final trip = await rider('GET', '/trips/$id');
      await rider('POST', '/trips/$id/cancel', {
        'expectedVersion': trip['version'],
        'reasonCode': 'plans_changed',
      });
    }
  }

  /// The rider asks for a price and books it: the new trip's id. [road]:
  /// the quote's stored Google line, which needs Google's key to come by
  /// itself; the server hands it on from there.
  Future<String> book({
    required Map<String, Object> pickup,
    required Map<String, Object> dropoff,
    List<Map<String, Object>> stops = const [],
    DateTime? at,
    String? road,
  }) async {
    final when = {
      'kind': at == null ? 'live' : 'scheduled',
      'scheduledAt': ?at?.toUtc().toIso8601String(),
      'paymentMethod': 'cash',
    };
    final quotes = await rider('POST', '/quotes', {
      'pickup': pickup,
      'dropoff': dropoff,
      'stops': stops,
      ...when,
    });
    final list = (quotes['items'] ?? quotes['quotes']) as List;
    final quote = list.cast<Map<dynamic, dynamic>>().firstWhere(
      (q) => q['categoryId'] == 'comfort',
      orElse: () => list.first as Map,
    );
    if (road != null) {
      await sql(
        "update quotes set route_polyline='${road.replaceAll("'", "''")}' "
        "where quote_id='${quote['quoteId']}'",
      );
    }
    final trip = await rider('POST', '/trips', {
      'quoteId': quote['quoteId'],
      'categoryId': quote['categoryId'],
      'pickup': pickup,
      'dropoff': dropoff,
      'stops': stops,
      'walletFirst': false,
      ...when,
    });
    return trip['tripId'] as String;
  }

  Future<String> sql(String command) async {
    final done = await Process.run('psql', [_db, '-Atqc', command]);
    if (done.exitCode != 0) throw StateError('psql: ${done.stderr}');
    return (done.stdout as String).trim();
  }
}

class _Written extends http.BaseClient {
  _Written(this._inner, this._asked);

  final http.Client _inner;
  final List<String> _asked;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    _asked.add('${request.method} ${request.url.path}');
    return _inner.send(request);
  }
}

class StillGps implements DriverLocationRepository {
  const StillGps(this.point);

  final GeoPoint point;

  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: point,
    accuracyMeters: 5,
    measuredAt: DateTime.now(),
  );

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// Lets real time pass (the network, pictures) together with the test's
/// clock until [done], at most [seconds].
Future<void> realUntil(
  WidgetTester tester,
  bool Function() done,
  String what, {
  int seconds = 40,
}) async {
  for (var i = 0; i < seconds * 10; i++) {
    if (done()) return;
    await realTime(tester, 1);
  }
  fail('not in $seconds s: $what');
}

Future<void> realTime(WidgetTester tester, int tenths) async {
  for (var i = 0; i < tenths; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}
