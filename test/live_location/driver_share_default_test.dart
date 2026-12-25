import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owner 2026-12-24: "Also share location from driver must be on by default".
/// The app's own services with a server double: no screen is open here, so
/// this is also the driver with another app (Google Maps) in front.
void main() {
  const base = 'https://api.test.movera.se';
  late _Server server;
  late _Gps gps;
  LiveDriverServices? live;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = _Server();
    gps = _Gps();
  });

  Future<void> run(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  /// The app starts (again): same phone storage, nothing in memory.
  Future<LiveDriverServices> start(WidgetTester tester) async {
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient(server.answer);
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse(base),
      tokens: tokens,
    );
    final app = live = LiveDriverServices(
      client: client,
      origin: Uri.parse(base),
      tokens: tokens,
      api: api,
      location: gps,
    )..reporter.start();
    // The phone's first position.
    await run(tester, 1);
    return app;
  }

  Future<void> close() async {
    unawaited(live?.dispose());
    live = null;
  }

  Map<String, dynamic> trip(
    String status, {
    String id = 't1',
    int version = 1,
    String kind = 'now',
    String? after,
  }) => {
    'tripId': id,
    'version': version,
    'status': status,
    'kind': kind,
    if (after != null) 'nextAfterTripId': after,
  };

  testWidgets('accept: the place goes out by itself, at the zone\'s pace, '
      'until the pickup; never an "off"', (tester) async {
    server.every = 10;
    final app = await start(tester);
    await run(tester, 1);
    expect(server.puts, isEmpty, reason: 'online, no ride');
    app.trips.observe(trip('accepted'));
    await run(tester, 1);
    expect(server.puts, hasLength(1));
    expect(server.puts.single.trip, 't1');
    expect(server.puts.single.body, {
      'sharing': true,
      'lat': 59.33,
      'lng': 18.06,
      'accuracyM': 8.0,
    });
    await run(tester, 30);
    expect(server.puts, hasLength(4), reason: 'every 10 s');
    app.trips.observe(trip('arrived', version: 2));
    await run(tester, 10);
    expect(server.puts, hasLength(5), reason: 'still at the pickup');
    app.trips.observe(trip('rider_onboard', version: 3));
    await run(tester, 40);
    expect(server.puts, hasLength(5), reason: 'the pickup ends it');
    expect(server.puts.every((p) => p.body['sharing'] == true), isTrue);
    await close();
  });

  for (final end in ['cancelled_by_rider', 'no_show', 'completed']) {
    testWidgets('$end: it stops', (tester) async {
      final app = await start(tester);
      app.trips.observe(trip('driver_to_pickup'));
      await run(tester, 1);
      expect(server.puts, hasLength(1));
      app.trips.observe(trip(end, version: 2));
      await run(tester, 40);
      expect(server.puts, hasLength(1));
      await close();
    });
  }

  testWidgets('a restart: it comes back with the trip', (tester) async {
    (await start(tester)).trips.observe(trip('driver_to_pickup'));
    await run(tester, 1);
    await close();
    server.puts.clear();
    (await start(tester)).trips.observe(trip('driver_to_pickup'));
    await run(tester, 1);
    expect(server.puts.single.body['sharing'], isTrue);
    await close();
  });

  testWidgets('a booked ride: only once it is live; a ride queued behind this '
      'one: when it is his turn', (tester) async {
    final app = await start(tester);
    app.trips.observe(trip('accepted', id: 'booked', kind: 'scheduled'));
    app.trips.observe(trip('in_trip', id: 'now'));
    app.trips.observe(trip('accepted', id: 'queued', after: 'now'));
    await run(tester, 20);
    expect(server.puts, isEmpty);
    app.trips.observe(trip('completed', id: 'now', version: 2));
    app.trips.observe(trip('driver_to_pickup', id: 'queued', version: 2));
    await run(tester, 1);
    expect(server.puts.map((p) => p.trip), ['queued']);
    app.trips.observe(trip('rider_onboard', id: 'queued', version: 3));
    app.trips.observe(trip('completed', id: 'queued', version: 4));
    app.trips.observe(
      trip('driver_to_pickup', id: 'booked', kind: 'scheduled', version: 2),
    );
    await run(tester, 1);
    expect(server.puts.map((p) => p.trip), ['queued', 'booked']);
    await close();
  });

  testWidgets('off: said once, for this ride only, also after a restart', (
    tester,
  ) async {
    var app = await start(tester);
    app.trips.observe(trip('driver_to_pickup'));
    await run(tester, 1);
    app.share.set(false);
    await run(tester, 40);
    expect(server.puts.map((p) => p.body['sharing']), [true, false]);
    await close();
    server.puts.clear();
    app = await start(tester);
    app.trips.observe(trip('driver_to_pickup'));
    await run(tester, 40);
    expect(server.puts.map((p) => p.body), [
      {'sharing': false},
    ], reason: 'one question if the zone allows it, never a place');
    expect(app.share.on, isFalse);
    expect(app.share.allowed, isTrue, reason: 'the switch is there');
    app.trips.observe(trip('cancelled_by_rider', version: 2));
    app.trips.observe(trip('accepted', id: 't2'));
    await run(tester, 1);
    expect(app.share.on, isTrue);
    expect(server.puts.last.trip, 't2');
    expect(server.puts.last.body['sharing'], isTrue);
    await close();
  });

  testWidgets('off while a place is on its way: the "off" goes last', (
    tester,
  ) async {
    final app = await start(tester);
    server.hold = Completer<void>();
    app.trips.observe(trip('driver_to_pickup'));
    await run(tester, 1);
    app.share.set(false);
    await run(tester, 1);
    expect(server.puts, hasLength(1));
    server.hold!.complete();
    server.hold = null;
    await run(tester, 20);
    expect(server.puts.map((p) => p.body['sharing']), [true, false]);
    await close();
  });

  testWidgets('zone off: asked once per ride, then silent', (tester) async {
    server.refuse = (409, 'live_location_off', null);
    final app = await start(tester);
    app.trips.observe(trip('driver_to_pickup'));
    await run(tester, 120);
    expect(server.puts, hasLength(1));
    expect(app.share.allowed, isFalse);
    await close();
  });

  for (final (status, reason) in [
    (409, 'live_location_not_active'),
    (404, null),
  ]) {
    testWidgets('$status $reason: over for this ride, no loop', (tester) async {
      server.refuse = (status, reason, null);
      final app = await start(tester);
      app.trips.observe(trip('driver_to_pickup'));
      await run(tester, 120);
      expect(server.puts, hasLength(1));
      server.refuse = null;
      app.trips.observe(trip('driver_to_pickup', version: 2));
      await run(tester, 20);
      expect(server.puts, hasLength(1));
      await close();
    });
  }

  testWidgets('429: not before its Retry-After', (tester) async {
    server.refuse = (429, 'live_location_too_often', 20);
    (await start(tester)).trips.observe(trip('driver_to_pickup'));
    await run(tester, 19);
    expect(server.puts, hasLength(1));
    server.refuse = null;
    await run(tester, 3);
    expect(server.puts, hasLength(2));
    await close();
  });

  testWidgets('no network: fewer tries, at most a minute apart; then the '
      'normal pace', (tester) async {
    server.down = true;
    (await start(tester)).trips.observe(trip('driver_to_pickup'));
    await run(tester, 180);
    expect(server.puts.length, inInclusiveRange(5, 6), reason: 'not 22');
    server.down = false;
    await run(tester, 61);
    final back = server.puts.length;
    await run(tester, 16);
    expect(server.puts.length, back + 2);
    await close();
  });

  testWidgets('the token ran out in the background: renewed once, the place '
      'goes out', (tester) async {
    server.expired.add('Bearer a1');
    (await start(tester)).trips.observe(trip('driver_to_pickup'));
    await run(tester, 2);
    expect(server.refreshes, 1);
    expect(server.taken, 1);
    await run(tester, 8);
    expect(server.refreshes, 1);
    expect(server.taken, 2);
    await close();
  });

  testWidgets('signed out: nothing more goes out', (tester) async {
    final app = await start(tester);
    app.trips.observe(trip('driver_to_pickup'));
    await run(tester, 1);
    app.signedOut();
    await run(tester, 60);
    expect(server.puts, hasLength(1));
    await close();
  });

  testWidgets('one position stream; an old or a wide place is not shared', (
    tester,
  ) async {
    gps.accuracy = 180;
    final app = await start(tester);
    gps.emit();
    app.trips.observe(trip('driver_to_pickup'));
    await run(tester, 20);
    // The zone may be asked, never with a place.
    Iterable<_Put> places() =>
        server.puts.where((p) => p.body['sharing'] != false);
    expect(places(), isEmpty, reason: '180 m wide');
    gps.accuracy = 0;
    gps.emit();
    await run(tester, 11);
    expect(places(), isEmpty, reason: 'the width is not known');
    gps.accuracy = 12;
    gps.emit();
    await run(tester, 11);
    expect(places(), isNotEmpty);
    expect(server.puts.last.body['accuracyM'], 12.0);
    expect(gps.streams, 1);
    await close();
  });
}

class _Put {
  _Put(this.trip, this.body);
  final String trip;
  final Map<String, dynamic> body;
}

class _Server {
  final puts = <_Put>[];
  int taken = 0;
  int refreshes = 0;
  int every = 8;
  bool down = false;
  (int, String?, int?)? refuse;
  Completer<void>? hold;
  final expired = <String>{};

  static const _json = {'content-type': 'application/json'};

  Future<http.Response> answer(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/auth/refresh')) {
      refreshes++;
      return http.Response(
        jsonEncode({'accessToken': 'a2', 'refreshToken': 'r2'}),
        200,
        headers: _json,
      );
    }
    if (path.endsWith('/driver/location')) {
      return http.Response('{"accepted":1}', 200, headers: _json);
    }
    if (request.method != 'PUT' || !path.endsWith('/live-location')) {
      return http.Response('{"code":"not_found"}', 404, headers: _json);
    }
    if (expired.contains(request.headers['authorization'])) {
      return http.Response(
        '{"code":"unauthorized","message":"expired"}',
        401,
        headers: _json,
      );
    }
    puts.add(
      _Put(
        request.url.pathSegments[request.url.pathSegments.length - 2],
        jsonDecode(request.body) as Map<String, dynamic>,
      ),
    );
    await hold?.future;
    if (down) throw http.ClientException('no network');
    final no = refuse;
    if (no != null) {
      return http.Response(
        jsonEncode({'code': 'refused', 'message': 'no', 'reason': ?no.$2}),
        no.$1,
        headers: {..._json, if (no.$3 != null) 'retry-after': '${no.$3}'},
      );
    }
    taken++;
    return http.Response(
      jsonEncode({'sharing': true, 'sendEverySeconds': every}),
      200,
      headers: _json,
    );
  }
}

/// A phone that knows where it is.
class _Gps implements DriverLocationRepository {
  double accuracy = 8;
  int streams = 0;
  final _out = StreamController<DriverLocation>.broadcast();

  void emit() => _out.add(_now());

  DriverLocation _now() => DriverLocation(
    point: const GeoPoint(59.33, 18.06),
    headingDegrees: 0,
    speedMetersPerSecond: 0,
    measuredAt: DateTime.now(),
    accuracyMeters: accuracy,
  );

  @override
  Future<DriverLocation> getCurrentPosition() async => _now();

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) {
    streams++;
    return _out.stream;
  }
}
