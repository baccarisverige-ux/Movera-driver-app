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
/// end): live build, Home sheet up, the #712 1 s radar hold.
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

  final radar = find.byKey(const ValueKey<String>('home-radar-hold-off'));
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
    expect(radar, findsOneWidget);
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
    '(c) an offer that arrives during the 1 s hold is not shown; the hold completes: offline, never shown',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 300));
      await offerArrives();
      await frames(
        tester,
        const Duration(milliseconds: 600),
      ); // still holding (0.9 s)
      final sheetStill = radar.evaluate().length;
      final cardDuring = card.evaluate().length;
      await frames(tester, const Duration(milliseconds: 400)); // hold completes
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      // ignore: avoid_print
      print(
        'PROOF(c) sheetStillUp=$sheetStill cardDuringHold=$cardDuring cardAfter=${card.evaluate().length} offCalls=${offCalls().length}',
      );
      expect(
        sheetStill,
        1,
        reason:
            'the sheet (and the hold) must not be pulled away under the finger',
      );
      expect(
        cardDuring,
        0,
        reason: 'owner: from the hold start no new offer is shown',
      );
      expect(offCalls(), hasLength(1), reason: 'hold complete: offline');
      expect(
        card,
        findsNothing,
        reason: 'hold complete: the parked offer is never shown',
      );
      await leave(tester);
    },
  );

  testWidgets(
    '(c2) offer during a partial 0.9 s hold: sheet and hold stay; released: the offer shows, no server call',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 300));
      await offerArrives();
      await frames(tester, const Duration(milliseconds: 600));
      expect(radar, findsOneWidget);
      expect(card, findsNothing);
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsOneWidget);
      expect(offCalls(), isEmpty);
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
      final g = await tester.startGesture(tester.getCenter(radar));
      // The ring starts after the 100 ms tap-down delay and fills in 1 s.
      await frames(
        tester,
        const Duration(milliseconds: 1300),
      ); // hold completes
      await g.up();
      await frames(tester, const Duration(milliseconds: 300));
      expect(offCalls(), hasLength(1), reason: 'the hold sent offline');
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
    'MUST-1 release at 0.5 s with an offer arriving during it: the still-open offer shows, no server call',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 200));
      await offerArrives();
      await frames(tester, const Duration(milliseconds: 300));
      expect(card, findsNothing, reason: 'parked while the finger is down');
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsOneWidget);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );

  testWidgets('MUST-2 release, then a new offer 2 s later arrives normally', (
    tester,
  ) async {
    online200();
    openOffers = [];
    await goOnline(tester);
    await openSheet(tester);
    final g = await tester.startGesture(tester.getCenter(radar));
    await frames(tester, const Duration(milliseconds: 500));
    await g.up();
    await frames(tester, const Duration(seconds: 2));
    await offerArrives();
    await frames(tester, const Duration(seconds: 3));
    expect(card, findsOneWidget);
    expect(offCalls(), isEmpty);
    await leave(tester);
  });

  testWidgets('MUST-3 ten quick taps, then an offer arrives normally', (
    tester,
  ) async {
    online200();
    openOffers = [];
    await goOnline(tester);
    await openSheet(tester);
    for (var i = 0; i < 10; i++) {
      await tester.tap(radar);
      await tester.pump(const Duration(milliseconds: 80));
    }
    await offerArrives();
    await frames(tester, const Duration(seconds: 3));
    expect(card, findsOneWidget);
    expect(offCalls(), isEmpty);
    await leave(tester);
  });

  testWidgets(
    'MUST-4 app to background mid-hold, then back: online, the offer shows',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 400));
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await g.cancel();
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
    },
  );

  testWidgets(
    'MUST-5 a hold cancelled by the finger moving off the button: online, the offer shows',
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
      await frames(tester, const Duration(milliseconds: 900));
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsOneWidget);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );

  testWidgets(
    'NEW-8 offer during a partial hold that EXPIRES before release: not shown after release',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 200));
      openOffers = [
        _exclusiveOffer(expiresIn: const Duration(milliseconds: 600)),
      ];
      live.dispatch.refreshOffers();
      await frames(tester, const Duration(milliseconds: 200));
      // Real time passes: the server's expiresAt is now behind us.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)),
      );
      await frames(tester, const Duration(milliseconds: 100));
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsNothing);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );

  testWidgets(
    'NEW-8b offer withdrawn by the server during a partial hold: not shown after release',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      final g = await tester.startGesture(tester.getCenter(radar));
      await frames(tester, const Duration(milliseconds: 200));
      await offerArrives();
      await frames(tester, const Duration(milliseconds: 200));
      openOffers = [];
      live.dispatch.refreshOffers();
      await frames(tester, const Duration(milliseconds: 200));
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsNothing);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );

  testWidgets(
    'NEW-9 ten partial 0.5 s holds in a row, offer during the last: shows after release',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      await openSheet(tester);
      for (var i = 0; i < 10; i++) {
        final g = await tester.startGesture(tester.getCenter(radar));
        await frames(tester, const Duration(milliseconds: 200));
        if (i == 9) await offerArrives();
        await frames(tester, const Duration(milliseconds: 300));
        if (i == 9) expect(card, findsNothing);
        await g.up();
        await frames(tester, const Duration(milliseconds: 300));
      }
      await frames(tester, const Duration(seconds: 3));
      expect(card, findsOneWidget);
      expect(offCalls(), isEmpty);
      await leave(tester);
    },
  );

  final downRadar = find.byKey(
    const ValueKey<String>('home-radar-sheet-down-hold'),
  );

  testWidgets(
    'SHEET DOWN (c) offer during the 1 s hold not shown; hold completes: offline, never shown',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      expect(downRadar, findsOneWidget);
      final g = await tester.startGesture(tester.getCenter(downRadar));
      await frames(tester, const Duration(milliseconds: 300));
      await offerArrives();
      await frames(tester, const Duration(milliseconds: 600));
      expect(card, findsNothing);
      await frames(tester, const Duration(milliseconds: 400));
      await g.up();
      await frames(tester, const Duration(seconds: 3));
      expect(offCalls(), hasLength(1));
      expect(card, findsNothing);
      await leave(tester);
    },
  );

  testWidgets(
    'SHEET DOWN MUST-1 release at 0.5 s, offer during it: shows, no server call',
    (tester) async {
      online200();
      openOffers = [];
      await goOnline(tester);
      final g = await tester.startGesture(tester.getCenter(downRadar));
      await frames(tester, const Duration(milliseconds: 200));
      await offerArrives();
      await frames(tester, const Duration(milliseconds: 300));
      expect(card, findsNothing);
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
