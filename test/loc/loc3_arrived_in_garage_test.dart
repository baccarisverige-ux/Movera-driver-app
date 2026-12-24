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
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// A phone in a garage or under a roof: every fix is wide.
class _Gps implements DriverLocationRepository {
  static Duration age = Duration.zero;
  static bool hangOneShot = false;
  static GeoPoint point = const GeoPoint(59.3429, 18.0498);
  static double accuracy = 65;

  @override
  Future<DriverLocation> getCurrentPosition() async {
    if (hangOneShot) return Completer<DriverLocation>().future;
    return DriverLocation(
      point: point,
      accuracyMeters: accuracy,
      measuredAt: DateTime.now().subtract(age),
    );
  }

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

void main() {
  final requests = <String>[];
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
    _Gps.age = Duration.zero;
    _Gps.hangOneShot = false;
    _Gps.point = const GeoPoint(59.3429, 18.0498);
    _Gps.accuracy = 65;
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
  });
  tearDown(() {
    DriverRuntimeConfig.current = previousConfig;
    LiveDriverServices.instance = null;
    DriverAppTexts.reset();
  });

  Future<LiveDriverServices> reopen(
    WidgetTester tester,
    Map<String, Object?> trip, {
    PersistedActiveRide? saved,
  }) async {
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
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
              sessionController: DriverSessionController(),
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

  Future<void> tapArrived(WidgetTester tester) async {
    await tester.tap(find.text(tr.driveToStopNumber(1)).last);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final button = find.byKey(const ValueKey('active-ride-arrived-button'));
    await tester.ensureVisible(button);
    await tester.tap(button);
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
}
