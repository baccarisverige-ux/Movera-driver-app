import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/online_position.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/location/run_clock.dart';
import 'package:movera/core/location/run_clock_io.dart';
import 'package:movera/core/safety/driver_sos.dart';

/// Contract v0.18.270 (`contract.json#sendAge`): every place the app sends
/// says how old it is when the request leaves.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const age = 'ageAtSendMs';
  const minute = 60 * 1000;

  /// `GeoFix`: nothing else may leave the phone in a place.
  const wire = {
    'lat',
    'lng',
    'accuracy',
    'heading',
    'speedMps',
    'moving',
    'measuredAt',
    'resentAt',
    age,
  };

  /// The phone's running clock; the wall clock goes on with it.
  late int? run;
  late DateTime wallAtStart;
  late int runAtStart;
  DateTime wall() =>
      wallAtStart.add(Duration(milliseconds: (run ?? runAtStart) - runAtStart));

  /// The bodies sent, and what the next ones are answered.
  late List<(http.Request, Map<String, dynamic>)> sent;
  late List<int> answers;
  late Map<String, dynamic> trip;

  late ApiClient api;

  setUp(() {
    run = runAtStart = 5000000;
    wallAtStart = DateTime.now();
    FixFreshnessFlags.debugSendAge = true;
    RunClock.debugRead = () => run;
    sent = [];
    answers = [];
    trip = {'tripId': 't1', 'version': 3, 'status': 'driver_to_pickup'};
    api = ApiClient(
      client: MockClient((request) async {
        final status = request.method == 'POST' && answers.isNotEmpty
            ? answers.removeAt(0)
            : 200;
        if (request.method == 'POST') {
          sent.add((request, jsonDecode(request.body) as Map<String, dynamic>));
        }
        if (status == 0) throw http.ClientException('no network');
        return http.Response(
          jsonEncode(
            status == 200
                ? {'accepted': 1, ...trip}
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

  tearDown(() {
    FixFreshnessFlags.debugSendAge = null;
    RunClock.debugRead = null;
  });

  List<Map<String, dynamic>> places() => [
    for (final (_, body) in sent) ...[
      if (body['fixes'] case final List<dynamic> all)
        for (final one in all) Map<String, dynamic>.from(one as Map),
      if (body['location'] case final Map<dynamic, dynamic> one)
        Map<String, dynamic>.from(one),
    ],
  ];

  void onlyContractFields() {
    for (final place in places()) {
      expect(place.keys.toSet().difference(wire), isEmpty);
    }
  }

  test('the Android clock is the time since the start, sleep included', () {
    // Linux says the same in /proc/uptime (seconds since the start).
    final since = double.parse(
      File('/proc/uptime').readAsStringSync().split(' ').first,
    );
    expect(readBootClock(), closeTo(since * 1000, 1000));
  }, skip: Platform.isLinux ? false : 'a Linux kernel only');

  test('a computer that is no phone has no clock: no age is sent', () {
    RunClock.debugRead = null;
    expect(RunClock.now(), isNull);
  });

  group('POST /driver/location', () {
    late _Phone phone;
    late GeolocatorPlatform original;
    late LiveLocationReporter reporter;
    late bool restamp;

    setUp(() {
      original = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = phone = _Phone(wall);
      restamp = false;
    });
    tearDown(() {
      reporter.stop();
      GeolocatorPlatform.instance = original;
    });

    Future<void> start() async {
      const service = DriverLocationService();
      reporter = LiveLocationReporter(
        api: api,
        location: service,
        every: const Duration(hours: 1),
        now: wall,
        restampHeldFix: restamp,
        markResent: true,
        inFront: () => true,
        telemetry: FixTelemetry(sink: (_, _, _) {}, now: wall),
        warning: StalePositionWarning(
          channel: const MethodChannel('test/none'),
          notifies: () => false,
        ),
        recoveryRead: () => Future.error(TimeoutException('none')),
        reopenStreams: () async {},
      )..start();
      await pumpEventQueue();
      sent.clear();
    }

    Future<Map<String, dynamic>> send() async {
      await reporter.sendNow();
      onlyContractFields();
      return places().last;
    }

    test('given 8 minutes before: about 480000, and once more later it '
        'counts from the first time', () async {
      await start();
      phone.give();
      await pumpEventQueue();
      run = run! + 8 * minute;
      final first = await send();
      expect(first[age], closeTo(480000, 1500));
      expect(first['resentAt'], isNotNull, reason: 'marked as before');
      run = run! + minute;
      expect((await send())[age], closeTo(540000, 1500));
    });

    test('new places start again', () async {
      await start();
      phone.give();
      await pumpEventQueue();
      run = run! + 5000;
      final one = await send();
      expect(one[age], closeTo(5000, 1500));
      expect(one.containsKey('resentAt'), isFalse);
      phone.give(lat: 59.4);
      await pumpEventQueue();
      expect((await send())[age], closeTo(0, 1500));
    });

    test('already 4 minutes old when the phone gives it, sent 1 minute '
        'later: about 300000', () async {
      await start();
      phone.give(old: const Duration(minutes: 4));
      await pumpEventQueue();
      run = run! + minute;
      expect((await send())[age], closeTo(300000, 1500));
    });

    test('a place dated ahead of the phone is new, never below 0', () async {
      await start();
      phone.give(old: const Duration(seconds: -4));
      await pumpEventQueue();
      expect((await send())[age], 0);
    });

    test('the phone\'s date is changed after it: the age does not jump, '
        'measuredAt stays', () async {
      await start();
      phone.give();
      await pumpEventQueue();
      final at = phone.last!.timestamp.toUtc().toIso8601String();
      wallAtStart = wallAtStart.add(const Duration(minutes: 3));
      run = run! + 10000;
      final place = await send();
      expect(place[age], closeTo(10000, 1500));
      expect(place['measuredAt'], at);
    });

    test(
      'kept without a network: each place its own age when it goes',
      () async {
        await start();
        phone.give();
        await pumpEventQueue();
        answers = [0];
        await send();
        run = run! + 30000;
        phone.give(lat: 59.4);
        await pumpEventQueue();
        run = run! + 2000;
        sent.clear();
        await send();
        expect(places().map((p) => p['lat']), [59.3326, 59.4]);
        expect(places().first[age], closeTo(32000, 1500));
        expect(places().last[age], closeTo(2000, 1500));
      },
    );

    test(
      'no running clock (the web): no age at all, the rest as today',
      () async {
        run = null;
        await start();
        phone.give();
        await pumpEventQueue();
        final place = await send();
        expect(place.containsKey(age), isFalse);
        expect(place.keys.toSet(), {
          'lat',
          'lng',
          'accuracy',
          'heading',
          'speedMps',
          'moving',
          'measuredAt',
        });
        expect(place['accuracy'], 5);
      },
    );

    test('the phone restarted its clock: no age, never one below 0', () async {
      await start();
      phone.give();
      await pumpEventQueue();
      wallAtStart = wall();
      run = runAtStart = 1000;
      expect((await send()).containsKey(age), isFalse);
    });

    test('what the trip steps and the SOS read has no age of an earlier '
        'send', () async {
      await start();
      phone.give();
      await pumpEventQueue();
      await send();
      expect(reporter.lastFix!.containsKey(age), isFalse);
      expect(DriverSos.positionOf(reporter.lastFix)!.keys.toSet(), {
        'lat',
        'lng',
        'accuracyM',
        'at',
      });
    });
  });

  group('a trip step', () {
    LiveFix fix({double? wide = 5}) => liveFixOf(
      DriverLocation(
        point: const GeoPoint(59.33, 18.06),
        accuracyMeters: wide,
        measuredAt: wall(),
        zeroAtRunMs: run,
      ),
      SentMotion(),
      now: wall,
    )!;

    test('no width from the phone is 0, never an invented one', () {
      expect(fix(wide: null)['accuracy'], 0);
      expect(fix(wide: double.nan)['accuracy'], 0);
      expect(fix(wide: 7)['accuracy'], 7);
      expect(
        DriverSos.positionOf(fix(wide: null))!.containsKey('accuracyM'),
        isFalse,
        reason: 'an SOS never says "0 m wide" for a width nobody knows',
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
      test('$name: the age at each try, the same key on the retry', () async {
        trip = {
          ...trip,
          'status': status,
          if (status == 'arrived')
            'waiting': {
              'away': {'since': '2026-12-25T10:00:00Z'},
            },
          'stops': [
            {'lat': 59.3, 'lng': 18.0, 'address': 'A'},
          ],
        };
        final place = fix();
        final trips = LiveTripCommands(api: api, lastFix: () => place)
          ..observe(Map.of(trip));
        run = run! + 20000;
        answers = [503, 200];
        expect((await ask(trips)).ok, isFalse);
        run = run! + 40000;
        await ask(trips);
        expect(sent, hasLength(2));
        expect(places().map((p) => p[age]), [20000, 60000]);
        onlyContractFields();
        final keys = sent.map((s) => s.$1.headers['Idempotency-Key']).toSet();
        expect(keys, hasLength(1), reason: 'one tap, one key');
        expect(keys.single, isNotNull);
      });
    }

    test('the place read before the final price has its age', () async {
      final read = fix();
      final trips = LiveTripCommands(
        api: api,
        lastFix: () => {
          ...read,
          'measuredAt': wall()
              .subtract(const Duration(minutes: 5))
              .toUtc()
              .toIso8601String(),
        },
        freshFix: () async {
          run = run! + 3000;
          return read;
        },
      )..observe({...trip, 'status': 'in_trip'});
      await trips.previewComplete('t1');
      expect(places().single[age], 3000);
      onlyContractFields();
    });
  });
}

/// A phone whose location service gives a place when told.
class _Phone extends GeolocatorPlatform {
  _Phone(this.wall);
  final DateTime Function() wall;
  final _stream = StreamController<Position>.broadcast();
  Position? last;

  void give({double lat = 59.3326, Duration old = Duration.zero}) {
    _stream.add(
      last = Position(
        latitude: lat,
        longitude: 18.0649,
        // The service reads the phone's date when it is handed over.
        timestamp: DateTime.now().subtract(old),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 90,
        headingAccuracy: 0,
        speed: 0.2,
        speedAccuracy: 0,
      ),
    );
  }

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.always;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      Future.error(TimeoutException('none'));

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      _stream.stream;
}
