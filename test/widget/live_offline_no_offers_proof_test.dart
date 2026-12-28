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
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// PROOF offline-no-offers (owner 2026-11-28, decisions/session-2026-11-06.md
/// end): live build. T18 (owner 27 Dec): no hold any more; sheet up ONE tap
/// on "OFF" goes offline, sheet down the button never goes offline. The
/// offer parking during the old 1 s hold went with it.
void main() {
  late List<http.Request> seen;
  late FutureOr<http.Response> Function(http.Request) availability;
  var openOffers = <Map<String, Object?>>[];
  // The server's own status (the profile read before going offline).
  var serverStatus = 'offline';

  /// The trip the server's profile names (`activeTripId`), and its answer.
  String? serverTripId;
  Map<String, Object?>? serverTrip;
  late LiveDriverServices live;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  setUp(() {
    serverStatus = 'offline';
    serverTripId = null;
    serverTrip = null;
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
  });

  tearDown(() => LiveDriverServices.instance = null);

  /// Made inside the test: its futures must run on the test's clock.
  void makeLive() {
    seen = [];
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      seen.add(request);
      final path = request.url.path;
      return switch (path) {
        '/api/v1/driver/profile' => json(200, {
          'driverId': 'd1',
          'onlineStatus': serverStatus,
          'version': serverStatus == 'online' ? 2 : 1,
          'activeTripId': ?serverTripId,
        }),
        final trip
            when serverTrip != null &&
                trip == '/api/v1/trips/${serverTrip!['tripId']}' =>
          json(200, serverTrip!),
        '/api/v1/driver/availability' => await availability(request),
        '/api/v1/driver/location' => json(200, {'accepted': 1}),
        '/api/v1/driver/offers' => json(200, {
          'items': openOffers,
          'nextCursor': null,
        }),
        // The live feed stays closed here; the list above is what is open.
        _ => http.Response('', 503),
      };
    });
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    );
    live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: api,
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
  }

  Future<void> frames(WidgetTester tester, Duration total) async {
    const step = Duration(milliseconds: 100);
    for (var t = Duration.zero; t < total; t += step) {
      await tester.pump(step);
    }
  }

  Future<DriverSessionController> goOnline(
    WidgetTester tester, {
    ActiveRideRepository? rides,
  }) async {
    makeLive();
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = DriverSessionController();
    live.attach(session);
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, __) => MaterialApp(
            navigatorObservers: [driverRouteObserver],
            home: DriverHome(
              sessionController: session,
              dispatchRepository: live.dispatch,
              locationRepository: _Gps(),
              activeRideRepository: rides,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    tester
        .widget<GestureDetector>(
          find.byKey(const ValueKey<String>('trip-radar-touch-target')),
        )
        .onTap!
        .call();
    await frames(tester, const Duration(milliseconds: 2000));
    return session;
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    await frames(tester, const Duration(seconds: 2));
  }

  final radar = find.byKey(const ValueKey<String>('trip-radar-touch-target'));
  final hand = find.byKey(const ValueKey<String>('home-go-hand'));
  final card = find.byKey(
    const ValueKey<String>('exclusive-offer-card-srv-offer-1'),
  );
  Iterable<http.Request> offCalls() => seen.where(
    (r) =>
        r.url.path == '/api/v1/driver/availability' &&
        (jsonDecode(r.body) as Map)['onlineStatus'] == 'offline',
  );
  void online200() => availability = (request) => _setStatus(
    request,
    (v) => serverStatus = v,
    json(200, {
      'driverId': 'd1',
      'onlineStatus': (jsonDecode(request.body) as Map)['onlineStatus'],
      'version': 2,
    }),
  );

  Future<void> openSheet(WidgetTester tester) async {
    final panel = tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel));
    panel.controller!.open();
    await frames(tester, const Duration(milliseconds: 600));
    expect(hand, findsOneWidget, reason: 'sheet up, online: OFF + hand');
  }

  Future<void> offerArrives() async {
    openOffers = [_exclusiveOffer()];
    live.dispatch.refreshOffers();
  }

  testWidgets('CONTROL: sheet up, no hold: the offer comes up', (tester) async {
    online200();
    openOffers = [];
    await goOnline(tester);
    await openSheet(tester);
    await offerArrives();
    await frames(tester, const Duration(seconds: 3));
    expect(card, findsOneWidget);
    await leave(tester);
  });

  testWidgets(
    '(c) sheet up, one tap on OFF: offline at once; an offer after it is never shown',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      await tester.tap(radar);
      await frames(tester, const Duration(milliseconds: 300));
      expect(offCalls(), hasLength(1), reason: 'one tap: offline');
      await offerArrives();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsNothing, reason: 'offline: no offer');
      expect(offCalls(), hasLength(1));
      await leave(tester);
    },
  );

  testWidgets(
    '(d) an offer that arrives while the offline request is in flight is not shown',
    (tester) async {
      openOffers = [];
      online200();
      await goOnline(tester);
      await openSheet(tester);
      final answer = Completer<http.Response>();
      availability = (r) =>
          answer.future; // the offline request stays in flight
      await tester.tap(radar);
      await frames(tester, const Duration(milliseconds: 300));
      expect(offCalls(), hasLength(1), reason: 'the tap sent offline');
      await offerArrives(); // the server still sends one before it answers
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsNothing, reason: 'in flight: no offer');
      answer.complete(
        json(200, {'driverId': 'd1', 'onlineStatus': 'offline', 'version': 3}),
      );
      await frames(tester, const Duration(seconds: 1));
      expect(card, findsNothing);
      expect(offCalls(), hasLength(1));
      await leave(tester);
    },
  );

  testWidgets(
    'sheet up, a press that slides off the button: online, the offer shows',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 300));
      await g.moveBy(const Offset(0, 200));
      await frames(tester, const Duration(milliseconds: 300));
      await offerArrives();
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsOneWidget);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );

  testWidgets('app to background and back: online, the offer shows', (
    tester,
  ) async {
    online200();
    openOffers = [];
    await goOnline(tester);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await frames(tester, const Duration(milliseconds: 1200));
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await offerArrives();
    await frames(tester, const Duration(seconds: 3));
    expect(card, findsOneWidget);
    expect(offCalls(), isEmpty);
    await leave(tester);
  });

  testWidgets(
    'SHEET DOWN ten quick taps: online, no server call, the offer shows',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      expect(hand, findsNothing);
      for (var i = 0; i < 10; i++) {
        await tester.tap(radar);
        await tester.pump(const Duration(milliseconds: 80));
      }
      await offerArrives();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsOneWidget);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );

  testWidgets(
    'SHEET DOWN a 1.5 s hold: online, no server call, an offer during it shows',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 300));
      await offerArrives();
      await frames(tester, const Duration(milliseconds: 1200));
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsOneWidget);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );
}

Map<String, Object?> _exclusiveOffer({
  Duration expiresIn = const Duration(minutes: 5),
}) => {
  'offerId': 'srv-offer-1',
  'tripId': 'srv-trip-1',
  'kind': 'exclusive',
  'status': 'open',
  'version': 1,
  'expiresAt': DateTime.now().toUtc().add(expiresIn).toIso8601String(),
  'fare': {'amountMinor': 6800, 'currency': 'SEK'},
  'driverEarnings': {'amountMinor': 5400, 'currency': 'SEK'},
  'priority': false,
  'source': 'system',
  'pickup': {'lat': 59.332, 'lng': 18.066, 'address': 'Vasagatan 1, Stockholm'},
  'dropoff': {
    'lat': 59.34,
    'lng': 18.08,
    'address': 'Kungsgatan 40, Stockholm',
  },
  'stops': <Object>[],
  'categoryId': 'economy',
  'paymentMethod': 'cash',
  'pickupEtaSeconds': 180,
  'pickupMeters': 900,
  'tripSeconds': 420,
  'tripMeters': 2100,
};

class _Gps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    accuracyMeters: 5,
    measuredAt: DateTime.now(),
  );

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

http.Response _setStatus(
  http.Request request,
  void Function(String) set,
  http.Response answer,
) {
  set((jsonDecode(request.body) as Map)['onlineStatus'] as String);
  return answer;
}
