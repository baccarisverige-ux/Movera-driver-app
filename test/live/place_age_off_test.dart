import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/online_position.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/run_clock.dart';
import 'package:movera/core/safety/driver_sos.dart';

/// `MOVERA_SEND_PLACE_AGE` is off by default: a place goes out as in build
/// 103, also on a phone that has a running clock. The tap itself:
/// test/loc/loc3_arrived_in_garage_test.dart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var run = 0;
  late List<http.Request> sent;
  late List<int> answers;
  late ApiClient api;
  const trip = {
    'tripId': 't1',
    'version': 3,
    'waiting': {
      'away': {'since': '2026-12-25T10:00:00Z'},
    },
    'stops': [
      {'lat': 59.3, 'lng': 18.0, 'address': 'A'},
    ],
  };

  setUp(() {
    run = 5000000;
    RunClock.debugRead = () => run;
    sent = [];
    answers = [];
    api = ApiClient(
      client: MockClient((request) async {
        final post = request.method == 'POST';
        if (post) sent.add(request);
        final status = post && answers.isNotEmpty ? answers.removeAt(0) : 200;
        return http.Response(
          jsonEncode(
            status == 200
                ? {'accepted': 1, ...trip, 'status': 'driver_to_pickup'}
                : {'code': 'unavailable', 'message': 'no'},
          ),
          status,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
  });
  tearDown(() => RunClock.debugRead = null);

  DriverLocation place({double? wide = 5}) => DriverLocation(
    point: const GeoPoint(59.33, 18.06),
    accuracyMeters: wide,
    measuredAt: DateTime.now(),
    zeroAtRunMs: run,
  );
  LiveFix fix({double? wide = 5}) =>
      liveFixOf(place(wide: wide), SentMotion(), now: DateTime.now)!;

  void noAge() {
    expect(sent, isNotEmpty);
    for (final request in sent) {
      expect(request.body, contains('"measuredAt"'));
      expect(request.body, isNot(contains('ageAtSendMs')));
      expect(request.body, isNot(contains('zeroAtRunMs')));
    }
  }

  test('the position stream: no age', () async {
    final reporter = LiveLocationReporter(
      api: api,
      location: _Phone(place()),
      every: const Duration(hours: 1),
      restampHeldFix: false,
    );
    addTearDown(reporter.stop);
    expect(await reporter.sendNow(), isTrue);
    noAge();
  });

  test('Go online: no age', () {
    expect(
      jsonEncode(withSentPlace({'location': fix()})),
      isNot(contains('ageAtSendMs')),
    );
  });

  for (final (name, status, ask) in [
    ('Arrived', 'driver_to_pickup', (LiveTripCommands t) => t.arrive('t1')),
    (
      'back at the pickup',
      'arrived',
      (LiveTripCommands t) => t.resumeWaiting('t1'),
    ),
    (
      'Arrived at a stop',
      'in_trip',
      (LiveTripCommands t) => t.arriveAtStop('t1', 0),
    ),
  ]) {
    test('$name: no age, and the retry is the same body to the letter, with '
        'the same key', () async {
      final held = fix();
      final trips = LiveTripCommands(api: api, lastFix: () => held)
        ..observe({...trip, 'status': status});
      run += 20000;
      answers = [503, 200];
      await ask(trips);
      run += 40000;
      await ask(trips);
      expect(sent, hasLength(2));
      expect(sent.last.bodyBytes, sent.first.bodyBytes);
      expect(
        sent.map((s) => s.headers['Idempotency-Key']).toSet(),
        hasLength(1),
      );
      noAge();
    });
  }

  test('a width the phone does not know goes as 100, also in an SOS', () {
    for (final unknown in [null, -1.0, double.nan]) {
      expect(fix(wide: unknown)['accuracy'], 100);
      expect(DriverSos.positionOf(fix(wide: unknown))!['accuracyM'], 100);
    }
    expect(fix(wide: 7)['accuracy'], 7);
    expect(fix(wide: 0)['accuracy'], 0);
  });
}

class _Phone implements DriverLocationRepository {
  _Phone(this.place);
  final DriverLocation place;

  @override
  Future<DriverLocation> getCurrentPosition() async => place;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}
