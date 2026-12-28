// LOC-3 (plan/reports/rider-location/PLAN.md, Fable B red test 3,
// driver_location_red_test_B.dart.txt): "Arrived" works in a garage or
// under a roof. A fix 65 m wide, 10 m from the stop and 5 s old was
// refused (the app wanted 50 m or better), although the server checks
// only the centre (300 m) and the age (60 s, tapPosition.ts). The tap
// counts when the fix's circle reaches the stop; a wide fix far away is
// still refused.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/run_clock.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../../integration_test/staging/trip_steps.dart';

/// A phone in a garage or under a roof: every fix is wide.
class _Gps implements DriverLocationRepository {
  static Duration age = Duration.zero;
  static bool hangOneShot = false;
  static GeoPoint point = const GeoPoint(59.3429, 18.0498);
  static double accuracy = 65;
  static StreamController<DriverLocation> updates =
      StreamController<DriverLocation>.broadcast();
  static int reads = 0;

  /// The phone's running clock; null: it has none (the web).
  static int? run;

  @override
  Future<DriverLocation> getCurrentPosition() async {
    reads++;
    if (hangOneShot) return Completer<DriverLocation>().future;
    return DriverLocation(
      point: point,
      accuracyMeters: accuracy,
      measuredAt: DateTime.now().subtract(age),
      zeroAtRunMs: run == null ? null : run! - age.inMilliseconds,
    );
  }

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      updates.stream;
}

void main() {
  final requests = <String>[];
  final places = <Object?>[]; // What each Arrived tap carried.
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Map<String, Object?> projection(List<Map<String, Object?>> stops) => {
    'tripId': 'srv-stop-1',
    'status': 'in_trip',
    'version': 9,
    'categoryId': 'economy',
    'paymentMethod': 'card',
    'acceptedAt': '2026-11-01T22:00:00Z',
    'startedAt': '2026-11-01T22:05:00Z',
    'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Drottninggatan 1'},
    'dropoff': {'lat': 59.35, 'lng': 18.07, 'address': 'Hornsgatan 2'},
    'stops': stops,
    'fare': {'amountMinor': 15000, 'currency': 'SEK'},
    'driverEarnings': {'amountMinor': 12000, 'currency': 'SEK'},
    'terms': {
      'currency': 'SEK',
      'freeWaitMin': 3,
      'waitPerMin': {'amountMinor': 500, 'currency': 'SEK'},
      'noShowAfterMin': 5,
      'noShowFee': {'amountMinor': 5000, 'currency': 'SEK'},
      'stopFreeWaitMin': 0,
      'stopWaitPerMin': {'amountMinor': 500, 'currency': 'SEK'},
    },
  };

  final previousConfig = DriverRuntimeConfig.current;
  setUp(() {
    // The live build's 100 m check (tests otherwise arrive from anywhere).
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: false,
      externalRouting: false,
      skipAccountActivation: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      radarSound: false,
    );
    requests.clear();
    places.clear();
    _Gps.updates = StreamController<DriverLocation>.broadcast();
    _Gps.reads = 0;
    _Gps.age = Duration.zero;
    _Gps.hangOneShot = false;
    _Gps.point = const GeoPoint(59.3429, 18.0498);
    _Gps.accuracy = 65;
    _Gps.run = 1000000;
    FixFreshnessFlags.debugSendAge = true;
    RunClock.debugRead = () => _Gps.run;
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
  });
  tearDown(() {
    DriverRuntimeConfig.current = previousConfig;
    LiveDriverServices.instance = null;
    DriverAppTexts.reset();
    FixFreshnessFlags.debugSendAge = null;
    RunClock.debugRead = null;
  });

  Future<LiveDriverServices> reopen(
    WidgetTester tester,
    Map<String, Object?> trip, {
    PersistedActiveRide? saved,
  }) async {
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      if (request.url.path.endsWith('/arrive')) {
        places.add((jsonDecode(request.body) as Map)['location']);
      }
      if (request.url.path == '/api/v1/trips/srv-stop-1/arrive') {
        return json(200, {...trip, 'version': 10, 'status': 'arrived'});
      }
      if (request.method == 'POST' &&
          request.url.path ==
              '/api/v1/driver/trips/srv-stop-1/stops/0/arrive') {
        final at = DateTime.now().toUtc().toIso8601String();
        return json(200, {
          ...trip,
          'version': 10,
          'stops': [
            {...(trip['stops']! as List).first as Map, 'arrivedAt': at},
          ],
          'stopVisits': [
            {'stopIndex': 0, 'arrivedAt': at},
          ],
        });
      }
      return switch (request.url.path) {
        '/api/v1/driver/profile' => json(200, {
          'driverId': 'd1',
          'onlineStatus': 'on_trip',
          'version': 3,
          'activeTripId': 'srv-stop-1',
        }),
        '/api/v1/trips/srv-stop-1' => json(200, trip),
        _ => http.Response('', 503),
      };
    });
    final origin = Uri.parse('https://api.test.movera.se');
    final live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
    final session = DriverSessionController();
    live.attach(session);
    final repository = MemoryActiveRideRepository();
    if (saved != null) await repository.save(saved);
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            home: DriverHome(
              sessionController: session,
              dispatchRepository: live.dispatch,
              locationRepository: _Gps(),
              activeRideRepository: repository,
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return live;
  }

  Future<void> leave(WidgetTester tester, LiveDriverServices live) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  final stop = [
    {'lat': 59.3429, 'lng': 18.0498, 'address': 'Odenplan'},
  ];

  /// The driver opens the trip sheet and taps its blue button.
  Future<void> tapArrived(WidgetTester tester) async {
    expect(await tapTripControl(tester, 'active-ride-arrived-button'), isTrue);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('garage: a fix 65 m wide, 10 m from the stop, 5 s old: '
      'the tap posts the arrival', (tester) async {
    DriverAppTexts.language = 'sv';
    _Gps.point = const GeoPoint(59.34299, 18.0498); // about 10 m north
    _Gps.age = const Duration(seconds: 5);
    final live = await reopen(tester, projection(stop));
    await tapArrived(tester);
    expect(
      requests,
      contains('POST /api/v1/driver/trips/srv-stop-1/stops/0/arrive'),
    );
    expect(find.text(tr.waitingAtStopNumber(1)), findsWidgets);
    await leave(tester, live);
  });

  testWidgets('control: the same wide fix 300 m from the stop: no arrival '
      'is posted', (tester) async {
    DriverAppTexts.language = 'sv';
    _Gps.point = const GeoPoint(59.3456, 18.0498); // about 300 m north
    _Gps.age = const Duration(seconds: 5);
    final live = await reopen(tester, projection(stop));
    await tapArrived(tester);
    expect(
      requests,
      isNot(contains('POST /api/v1/driver/trips/srv-stop-1/stops/0/arrive')),
    );
    await leave(tester, live);
  });

  Map<String, Object?> toPickup() => {
    ...projection(const []),
    'status': 'driver_to_pickup',
    'startedAt': null,
  };

  // The pickup is at 59.3326; 0.001 degree north is about 111 m.
  for (final (name, north, wide, goes) in const [
    ('65 m wide, 10 m away', 0.0001, 65.0, true),
    ('200 m wide, 280 m away: its circle reaches', 0.00252, 200.0, true),
    ('65 m wide, 200 m away: its circle does not', 0.0018, 65.0, false),
    ('1,000 m wide, 500 m away: counts for 300 m only', 0.0045, 1000.0, false),
    ('50 m wide, 130 m away: a good fix, as before', 0.00117, 50.0, false),
  ]) {
    testWidgets('pickup, a fix $name', (tester) async {
      _Gps.point = GeoPoint(59.3326 + north, 18.0649);
      _Gps.accuracy = wide;
      final live = await reopen(tester, toPickup());
      await tapArrived(tester);
      if (goes) {
        final place = places.single! as Map;
        expect((place['lat'], place['accuracy']), (59.3326 + north, wide));
      } else {
        expect(places, isEmpty);
        expect(find.text(tr.moveWithin100MOfPickup(100)), findsOneWidget);
        expect(
          find.text(tr.locationUnavailableEnableLocationToConfirm),
          findsNothing,
        );
      }
      await leave(tester, live);
    });
  }

  // Contract v0.18.310: the server judges a rough place by its age and its
  // true width, so a rough tap is never sent without its age.
  for (final atStop in [false, true]) {
    final where = atStop ? 'stop' : 'pickup';
    final trip = atStop ? () => projection(stop) : toPickup;

    testWidgets('$where: a rough tap goes with its age and its true width', (
      tester,
    ) async {
      if (!atStop) _Gps.point = const GeoPoint(59.3327, 18.0649);
      _Gps.age = const Duration(seconds: 5);
      final live = await reopen(tester, trip());
      _Gps.run = 1004000; // 4 s later
      await tapArrived(tester);
      final place = places.single! as Map;
      expect((place['accuracy'], place['ageAtSendMs']), (65, 9000));
      expect(place, isNot(contains('zeroAtRunMs')));
      await leave(tester, live);
    });

    testWidgets('$where: no running clock, no age: a rough tap is not sent', (
      tester,
    ) async {
      if (!atStop) _Gps.point = const GeoPoint(59.3327, 18.0649);
      _Gps.run = null;
      final live = await reopen(tester, trip());
      await tapArrived(tester);
      expect(places, isEmpty);
      await leave(tester, live);
    });

    testWidgets('$where: a good place goes without a clock too, as before', (
      tester,
    ) async {
      if (!atStop) _Gps.point = const GeoPoint(59.3327, 18.0649);
      _Gps.run = null;
      _Gps.accuracy = 8;
      final live = await reopen(tester, trip());
      await tapArrived(tester);
      final place = places.single! as Map;
      expect(place['accuracy'], 8);
      expect(place, isNot(contains('ageAtSendMs')));
      await leave(tester, live);
    });
  }

  // The build switch is off (the default): as in build 103.
  group('switch off', () {
    setUp(() => FixFreshnessFlags.debugSendAge = null);

    for (final atStop in [false, true]) {
      final where = atStop ? 'stop' : 'pickup';

      testWidgets('$where: a rough tap is not sent, the driver reads that '
          'there is no location', (tester) async {
        if (!atStop) _Gps.point = const GeoPoint(59.3327, 18.0649);
        _Gps.age = const Duration(seconds: 5);
        final live = await reopen(
          tester,
          atStop ? projection(stop) : toPickup(),
        );
        await tapArrived(tester);
        expect(places, isEmpty);
        expect(
          find.text(tr.locationUnavailableEnableLocationToConfirm),
          findsOneWidget,
        );
        await leave(tester, live);
      });

      testWidgets('$where: a good place goes, without its age', (tester) async {
        if (!atStop) _Gps.point = const GeoPoint(59.3327, 18.0649);
        _Gps.accuracy = 8;
        final live = await reopen(
          tester,
          atStop ? projection(stop) : toPickup(),
        );
        await tapArrived(tester);
        final place = places.single! as Map;
        expect(place['accuracy'], 8);
        expect(place, isNot(contains('ageAtSendMs')));
        await leave(tester, live);
      });
    }
  });

  testWidgets('a newer good fix far away decides alone, not the wide one '
      'before it', (tester) async {
    _Gps.point = const GeoPoint(59.3327, 18.0649);
    _Gps.age = const Duration(seconds: 5);
    final live = await reopen(tester, toPickup());
    _Gps.updates.add(
      DriverLocation(
        point: const GeoPoint(59.3362, 18.0649), // 400 m
        accuracyMeters: 8,
        measuredAt: DateTime.now(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tapArrived(tester);
    expect(places, isEmpty);
    await leave(tester, live);
  });

  testWidgets('an old wide fix: the tap reads the place again', (tester) async {
    _Gps.point = const GeoPoint(59.3327, 18.0649);
    _Gps.age = const Duration(seconds: 50);
    final live = await reopen(tester, toPickup());
    _Gps.age = Duration.zero;
    final before = _Gps.reads;
    await tapArrived(tester);
    expect(_Gps.reads, greaterThan(before));
    expect(places, hasLength(1));
    await leave(tester, live);
  });

  testWidgets('a wide fix still never moves the car on the map', (
    tester,
  ) async {
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: false,
      externalRouting: false,
      skipAccountActivation: true,
      liveMapTicker: true, // The car on the map is drawn as in the app.
      reservationPopup: false,
      islandHint: false,
      radarSound: false,
    );
    _Gps.point = const GeoPoint(59.3400, 18.0649);
    _Gps.accuracy = 8;
    final live = await reopen(tester, toPickup());
    double car() => tester
        .widgetList<GoogleMap>(
          find.descendant(
            of: find.byKey(const ValueKey<String>('active-ride-map')),
            matching: find.byType(GoogleMap),
          ),
        )
        .single
        .markers
        .singleWhere((m) => m.markerId.value.contains('driver'))
        .position
        .latitude;
    Future<void> give(double lat, double wide) async {
      _Gps.updates.add(
        DriverLocation(
          point: GeoPoint(lat, 18.0649),
          accuracyMeters: wide,
          speedMetersPerSecond: 10,
          headingDegrees: 180,
          measuredAt: DateTime.now(),
        ),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    // 11 m on: the wide fix is not drawn, the good one is.
    final stood = car();
    await give(59.3399, 65);
    expect(car(), stood);
    await give(59.3399, 8);
    expect(car(), lessThan(stood));
    await leave(tester, live);
  });
}
