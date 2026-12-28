// LOC-4 (boss, 24 December 2026): Arrived (pickup and middle stop), "I'm
// back" and SOS send the newest place of the phone with its own width and
// time. The final price still looks at the last SENT place. Going online
// asks once more when the phone's answer is rough.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The phone's GPS under the app's own location service.
class _Phone extends GeolocatorPlatform {
  List<Position> answers = [];
  int reads = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async =>
      LocationAccuracyStatus.precise;
  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    if (reads >= answers.length) throw TimeoutException('nothing more');
    return answers[reads++];
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      const Stream.empty();
}

Position _place(double lat, double wide, {Duration age = Duration.zero}) =>
    Position(
      latitude: lat,
      longitude: 18.06,
      timestamp: DateTime.now().subtract(age),
      accuracy: wide,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

class _Gps implements DriverLocationRepository {
  final stream = StreamController<DriverLocation>.broadcast(sync: true);

  @override
  Future<DriverLocation> getCurrentPosition() async =>
      throw TimeoutException('no fix');
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      stream.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final origin = Uri.parse('https://api.test.movera.se');
  late List<http.Request> seen;
  late Map<String, Object?> trip;

  MockClient client() => MockClient((request) async {
    seen.add(request);
    final path = request.url.path;
    final body = path.endsWith('/driver/profile')
        ? {'driverId': 'd1', 'activeTripId': 't1', 'version': 1}
        : path.endsWith('/driver/location')
        ? {'accepted': 1}
        : path.endsWith('/sos')
        ? {
            'incidentId': 'i1',
            'tripId': 't1',
            'receivedAt': '2026-12-24T10:00:00Z',
          }
        : path.endsWith('/complete-preview')
        ? {
            'previewId': 'p1',
            'expiresAt': '2026-12-24T10:02:00Z',
            'fare': {'amountMinor': 10000, 'currency': 'SEK'},
            'cashDue': {'amountMinor': 10000, 'currency': 'SEK'},
            'endedEarly': false,
          }
        : {'trip': trip};
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
  ApiClient api(http.Client client) => ApiClient(
    client: client,
    baseUri: origin,
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    seen = [];
    trip = {};
  });

  group('trip commands', () {
    const LiveFix sent = {
      'lat': 59.31,
      'lng': 18.05,
      'accuracy': 5,
      'measuredAt': '2026-12-24T09:50:00Z',
    };
    const LiveFix newest = {
      'lat': 59.3335,
      'lng': 18.0649,
      'accuracy': 400,
      'measuredAt': '2026-12-24T10:00:00Z',
    };
    LiveTripCommands commands() => LiveTripCommands(
      api: api(client()),
      lastFix: () => sent,
      newestFix: () => newest,
      freshFix: () async => newest,
      now: () => DateTime.utc(2026, 12, 24, 10, 0, 5),
    );
    Object? placeOf(String end) =>
        (jsonDecode(seen.lastWhere((r) => r.url.path.endsWith(end)).body)
            as Map)['location'];

    test('Arrived at the pickup: the newest place, with its width', () async {
      trip = {'tripId': 't1', 'status': 'driver_to_pickup', 'version': 3};
      final c = commands()..observe(trip);
      await c.arrive('t1');
      expect(placeOf('/arrive'), newest);
    });

    test('back at the pickup: the newest place', () async {
      trip = {
        'tripId': 't1',
        'status': 'arrived',
        'version': 4,
        'waiting': {
          'away': {'since': '2026-12-24T09:58:00Z'},
        },
      };
      final c = commands()..observe(trip);
      await c.resumeWaiting('t1');
      expect(placeOf('/arrive'), newest);
    });

    for (final back in [false, true]) {
      test('${back ? 'back at' : 'Arrived at'} a middle stop: the newest '
          'place', () async {
        trip = {
          'tripId': 't1',
          'status': 'in_trip',
          'version': 5,
          'stops': [
            {
              'lat': 59.33,
              'lng': 18.06,
              'address': 'Stop',
              if (back) 'arrivedAt': '2026-12-24T09:55:00Z',
              if (back) 'away': {'since': '2026-12-24T09:58:00Z'},
            },
          ],
        };
        final c = commands()..observe(trip);
        await (back ? c.resumeStopWaiting('t1', 0) : c.arriveAtStop('t1', 0));
        expect(placeOf('/arrive'), newest);
      });
    }

    test('the final price: the last SENT place is old, so one is read and '
        'sent, wide or not (#835)', () async {
      await commands().previewComplete('t1');
      expect(seen.first.url.path, '/api/v1/driver/location');
      expect((jsonDecode(seen.first.body) as Map)['fixes'], [newest]);
      expect(seen.last.url.path, endsWith('/complete-preview'));
    });
  });

  test('SOS sends the newest place with its width and time', () async {
    final gps = _Gps();
    final http.Client c = client();
    final live = LiveDriverServices(
      client: c,
      origin: origin,
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      api: api(c),
      location: gps,
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
    addTearDown(() async {
      LiveDriverServices.instance = null;
      await DriverSos.resetForTesting();
      await live.dispose();
    });
    live.reporter.start(
      first: {
        'lat': 59.31,
        'lng': 18.05,
        'accuracy': 5,
        'measuredAt': DateTime.now()
            .subtract(const Duration(seconds: 9))
            .toUtc()
            .toIso8601String(),
      },
    );
    await pumpEventQueue();
    expect(live.reporter.lastFix!['lat'], 59.31);
    final at = DateTime.now().toUtc();
    gps.stream.add(
      DriverLocation(
        point: const GeoPoint(59.34, 18.06),
        accuracyMeters: 180,
        measuredAt: at,
      ),
    );
    expect(await DriverSos.fromApp(), DriverSosOutcome.sent);
    final sos = seen.lastWhere((r) => r.url.path.endsWith('/sos'));
    final position = (jsonDecode(sos.body) as Map)['position'] as Map;
    expect((position['lat'], position['accuracyM']), (59.34, 180));
    expect(DateTime.parse(position['at'] as String), at);
  });

  group('going online', () {
    late _Phone phone;
    final before = GeolocatorPlatform.instance;
    const service = DriverLocationService();
    setUp(() {
      DriverLocationService.resetForTesting();
      GeolocatorPlatform.instance = phone = _Phone();
    });
    tearDown(() {
      GeolocatorPlatform.instance = before;
      debugDefaultTargetPlatformOverride = null;
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      Future<(double, int)> goOnline(List<Position> answers) async {
        debugDefaultTargetPlatformOverride = platform;
        phone.answers = answers;
        final got = await service.getGoOnlinePosition();
        return (got.point.latitude, phone.reads);
      }

      test('$platform: a new but rough answer is asked once more', () async {
        expect(
          await goOnline([
            _place(59.1, 100, age: const Duration(seconds: 2)),
            _place(59.2, 6),
          ]),
          (59.2, 2),
        );
      });

      test('$platform: nothing better comes: the first answer goes', () async {
        expect(await goOnline([_place(59.1, 100), _place(59.2, 300)]), (
          59.1,
          2,
        ));
        phone.reads = 0;
        expect(await goOnline([_place(59.1, 100)]), (59.1, 1));
      });

      test('$platform: a good answer (50 m) is taken at once', () async {
        expect(await goOnline([_place(59.1, 50), _place(59.2, 6)]), (59.1, 1));
      });
    }

    test('only when going online: every other read asks once', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      phone.answers = [_place(59.1, 100), _place(59.2, 6)];
      expect((await service.getFreshPosition()).point.latitude, 59.1);
      expect(phone.reads, 1);
    });
  });
}
