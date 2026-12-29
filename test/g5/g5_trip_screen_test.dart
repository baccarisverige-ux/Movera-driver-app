import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/ride/waiting_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/settings/navigation_app.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/settings/trip_settings.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/map_control_button.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';
import '../audit/phase5/live_fixture.dart';

import '../../integration_test/trip_options_way.dart';

/// Driver group 5 on the trip screen (contract v0.18.7 `pickupWaiting`,
/// Rules decisions/driver-g5.md): the rider's first name and rating chip
/// (Q1), the terms from the trip (EUR in Paris), the server's ETA (Q4),
/// the no-show amount in the confirm (Q6), the rider-cancel island with
/// the driver's share (decision 7), a moved pickup (status item 4), the
/// Google Maps / Waze choice (status item 3), the trip settings button and
/// the cancel reasons before arrival (re-check 2026-10-30), and the 10 s
/// poll only while the stream is down (`pickupWaiting.follow`).

const _trip = 'g5-trip';

Map<String, dynamic> _projection({
  String status = 'driver_to_pickup',
  int version = 2,
  Map<String, dynamic>? rider = const {'firstName': 'Camille', 'rating': 4.87},
  Map<String, dynamic>? eta = const {
    'etaSeconds': 215,
    'distanceMeters': 1249,
    'target': 'pickup',
    'at': '2026-10-31T09:01:00Z',
    'source': 'osrm',
  },
  Map<String, dynamic>? pickup = const {
    'lat': 59.3279,
    'lng': 18.0615,
    'address': 'Odlarvägen 22',
  },
  Map<String, dynamic>? waiting,
  Map<String, dynamic>? cancellation,
}) => {
  'tripId': _trip,
  'version': version,
  'status': status,
  'acceptedAt': '2026-10-31T09:00:00Z',
  'pickup': ?pickup,
  'dropoff': {'lat': 59.3326, 'lng': 18.0649, 'address': 'T-Centralen'},
  'rider': ?rider,
  'terms': {
    'currency': 'EUR',
    'freeWaitMin': 5,
    'waitPerMin': {'amountMinor': 110, 'currency': 'EUR'},
    'noShowAfterMin': 5,
    'noShowFee': {'amountMinor': 615, 'currency': 'EUR'},
    'noShowDriverSharePct': 80,
    'cancelRule': {
      'freeMin': 2,
      'type': 'fixed',
      'value': 350,
      'min': null,
      'max': null,
    },
    'cancelDriverSharePct': 80,
    'cancelAfterArrivedIsNoShow': true,
    'maxPickupMoveMeters': 200,
  },
  'eta': ?eta,
  'waiting': ?waiting,
  'cancellation': ?cancellation,
};

Future<void> _frames(WidgetTester tester, [int count = 16]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pumpTrip(
  WidgetTester tester, {
  required MemoryDriverRealtime realtime,
  ActiveRideStage stage = ActiveRideStage.headingToPickup,
  int waitSeconds = 0,
  Future<bool> Function(Uri)? launch,
  bool home = false,
  RouteRepository? routes,
}) async {
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final trip = AcceptRide(
    tripId: _trip,
    riderName: 'Angelica',
    initialStage: stage,
    initialWaitSeconds: waitSeconds,
    activeRideRepository: MemoryActiveRideRepository(),
    realtime: realtime,
    launchExternalMap: launch,
    routeRepository: routes,
    locationRepository: routes == null ? null : FixedGps(),
  );
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        home: home
            ? Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => trip),
                      ),
                      child: const Text('Home'),
                    ),
                  ),
                ),
              )
            : trip,
      ),
    ),
  );
  if (home) {
    await tester.tap(find.text('Home'));
  }
  await _frames(tester);
}

AdaptiveTripIsland _island(WidgetTester tester) =>
    tester.widget<AdaptiveTripIsland>(find.byType(AdaptiveTripIsland));

Future<void> _middle(WidgetTester tester) async {
  tester
      .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
      .last
      .controller!
      .animatePanelToSnapPoint();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 520));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    NavigationAppSetting.reset();
    DriverOfferRules.current = const DriverOfferRules();
    WaitingTerms.active = WaitingRules.current.base;
  });
  tearDown(() {
    NavigationAppSetting.reset();
    DriverOfferRules.current = const DriverOfferRules();
    WaitingTerms.active = WaitingRules.current.base;
    LiveDriverServices.instance = null;
  });

  testWidgets(
    'Q1 + Q4 + terms: first name, rating chip, server ETA, EUR terms',
    (tester) async {
      final realtime = MemoryDriverRealtime();
      addTearDown(realtime.dispose);
      await _pumpTrip(tester, realtime: realtime);
      expect(find.text('Pick up Angelica'), findsWidgets);

      realtime.emit(
        tripId: _trip,
        kind: DriverRealtimeKind.tripProjection,
        status: TripStatus.driverToPickup,
        projection: _projection(),
      );
      await _frames(tester);

      // The rider's first name everywhere the name is read.
      expect(find.text('Pick up Camille'), findsWidgets);
      expect(find.text('Pick up Angelica'), findsNothing);
      // The server's ETA on the island, not the app's own guess.
      final island = _island(tester);
      expect(island.eta, '4 min');
      expect(island.detail, 'Arrives in 4 min · 1.2 km');
      // The trip's own terms: a French trip is in euro.
      expect(WaitingTerms.active.perMinute.formatted, '1,10 €');
      expect(WaitingTerms.active.noShowFee.formatted, '6,15 €');
      expect(WaitingTerms.active.driverNoShowFee.formatted, '4,92 €');

      // The rating chip on the rider row, one decimal and a star.
      await _middle(tester);
      expect(
        find.byKey(const ValueKey<String>('active-ride-rider-rating')),
        findsOneWidget,
      );
      expect(find.text('4.9'), findsWidgets);
      expect(find.text('Contact Camille'), findsOneWidget);

      // The ETA tick every 30 s on a location event.
      realtime.emit(
        tripId: _trip,
        kind: DriverRealtimeKind.location,
        latitude: 59.33,
        longitude: 18.06,
        eta: const TripEta(
          etaSeconds: 95,
          distanceMeters: 480,
          target: 'pickup',
        ),
      );
      await _frames(tester);
      expect(_island(tester).eta, '2 min');
      expect(_island(tester).detail, 'Arrives in 2 min · 400 m');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('G5 live: the server ETA wins over the phone\'s failed route', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    final runtime = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      externalRouting: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      simulatedArrival: false,
      skipAccountActivation: false,
    );
    addTearDown(() => DriverRuntimeConfig.current = runtime);
    await _pumpTrip(tester, realtime: realtime, routes: _NoRoutes());
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.driverToPickup,
      projection: _projection(
        eta: {
          'etaSeconds': 303,
          'distanceMeters': 1863,
          'target': 'pickup',
          'at': '2026-10-31T09:01:00Z',
          'source': 'osrm',
        },
      ),
    );
    await _frames(tester, 40);
    final island = _island(tester);
    final failed = {
      tr.navRouteUnavailableRetry,
      tr.navRouteUnavailableLocation,
    };
    expect(failed, isNot(contains(island.status)));
    expect(failed, isNot(contains(island.navigationStatus)));
    expect(island.eta, '6 min');
    expect(island.detail, 'Arrives in 6 min · 1.8 km');
    // Live re-test: the header (the island's banner) says the server ETA,
    // never the phone's route fault or "Location updating…".
    final banner = island.banner;
    expect(banner, isNotNull);
    expect(banner!.status, isNull);
    expect(banner.distanceLabel, '6 min · 1.8 km');
    expect(
      find.descendant(
        of: find.byType(AdaptiveTripIsland),
        matching: find.textContaining(tr.navRouteUnavailableRetry),
      ),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('checker: a stale server ETA leaves the route warning shown', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    final runtime = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      externalRouting: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      simulatedArrival: false,
      skipAccountActivation: false,
    );
    addTearDown(() => DriverRuntimeConfig.current = runtime);
    await _pumpTrip(tester, realtime: realtime, routes: _NoRoutes());
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.driverToPickup,
      projection: _projection(
        eta: {
          'etaSeconds': 303,
          'distanceMeters': 1863,
          'target': 'pickup',
          'at': '2026-10-31T09:01:00Z',
          'source': 'stale',
        },
      ),
    );
    await _frames(tester, 40);
    final island = _island(tester);
    final failed = {
      tr.navRouteUnavailableRetry,
      tr.navRouteUnavailableLocation,
    };
    expect(failed, contains(island.status));
    expect(island.eta, 'Last known: 6 min');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Q1: no rating → no chip; the zone switch hides it too', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await _pumpTrip(tester, realtime: realtime);
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.driverToPickup,
      projection: _projection(rider: {'firstName': 'Rider'}),
    );
    await _frames(tester);
    await _middle(tester);
    expect(find.text('Contact Rider'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('active-ride-rider-rating')),
      findsNothing,
    );

    DriverOfferRules.current = DriverOfferRules.current.withOffers({
      'offerCard': {'riderRating': false},
    });
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.driverToPickup,
      projection: _projection(version: 3),
    );
    await _frames(tester);
    expect(find.text('Contact Camille'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('active-ride-rider-rating')),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('status item 4: pickup_moved re-points the trip and the island', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await _pumpTrip(tester, realtime: realtime);
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.driverToPickup,
      projection: _projection(),
    );
    await _frames(tester);
    expect(_island(tester).address, 'Odlarvägen 22');
    expect(_island(tester).noticeKey, 0);

    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.pickupMoved,
      status: TripStatus.driverToPickup,
      projection: _projection(
        version: 3,
        pickup: {'lat': 59.3291, 'lng': 18.0633, 'address': 'Odlarvägen 40'},
      ),
    );
    await _frames(tester);
    final island = _island(tester);
    expect(island.address, 'Odlarvägen 40');
    expect(island.notice, 'Pickup moved');
    expect(island.noticeKey, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  /// LIVE-11B: the driver is on his way when the rider moves the pickup.
  /// The road on the map, the distance and the time are the new answer's.
  /// L-LATE-OLD-ROAD: the old place's road, answered late, changes nothing.
  testWidgets('pickup_moved: the drawn road, the distance and the time change '
      'to the new place; a late old road is dropped', (tester) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    final runtime = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      externalRouting: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      simulatedArrival: false,
      skipAccountActivation: false,
    );
    addTearDown(() => DriverRuntimeConfig.current = runtime);
    final routes = _HeldRoutes();
    bool drawn(GeoPoint bend) => tester
        .widgetList<CustomGoogleMap>(find.byType(CustomGoogleMap))
        .expand((map) => map.polylines ?? const <Polyline>{})
        .expand((line) => line.points)
        .any(
          (p) =>
              (p.latitude - bend.latitude).abs() < 1e-4 &&
              (p.longitude - bend.longitude).abs() < 1e-4,
        );
    Future<void> say(
      DriverRealtimeKind kind,
      int version,
      GeoPoint pickup,
      int eta,
      int meters,
    ) async {
      realtime.emit(
        tripId: _trip,
        kind: kind,
        status: TripStatus.driverToPickup,
        projection: _projection(
          version: version,
          pickup: {
            'lat': pickup.latitude,
            'lng': pickup.longitude,
            'address': 'Odlarvägen $version',
          },
          eta: {
            'etaSeconds': eta,
            'distanceMeters': meters,
            'target': 'pickup',
            'at': DateTime.now().toUtc().toIso8601String(),
            'source': 'osrm',
          },
        ),
      );
      await _frames(tester);
    }

    const start = GeoPoint(59.3279, 18.0615);
    const second = GeoPoint(59.3311, 18.0733);
    const third = GeoPoint(59.3391, 18.0833);
    await _pumpTrip(tester, realtime: realtime, routes: routes);
    await say(DriverRealtimeKind.tripProjection, 2, start, 215, 1249);
    routes.answer(start, meters: 1249, seconds: 215);
    await _frames(tester, 30);
    expect(drawn(routes.bendOf(start)), isTrue);
    expect(_island(tester).eta, '4 min');

    // Moved once: the road there is asked, the answer is slow. Moved again.
    await say(DriverRealtimeKind.pickupMoved, 3, second, 400, 2500);
    expect(routes.asked.last, second);
    expect(
      drawn(routes.bendOf(start)),
      isFalse,
      reason: 'the old road is gone',
    );
    await say(DriverRealtimeKind.pickupMoved, 4, third, 600, 4300);
    expect(routes.asked.last, third);
    routes.answer(third, meters: 4300, seconds: 600);
    await _frames(tester, 30);
    void showsTheThird() {
      expect(drawn(routes.bendOf(third)), isTrue);
      expect(drawn(routes.bendOf(second)), isFalse);
      expect(drawn(routes.bendOf(start)), isFalse);
      expect(_island(tester).eta, '10 min');
      expect(_island(tester).detail, contains('4.3 km'));
      expect(_island(tester).address, 'Odlarvägen 4');
    }

    showsTheThird();
    // The answer for the second place lands after the newer one.
    routes.answer(second, meters: 2500, seconds: 400);
    await _frames(tester, 30);
    showsTheThird();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  /// Job 32 (L-MOVED-ETA-JUMP; the rider app had this fault, order M32):
  /// right after the pickup moves, before the new road answers, the
  /// driver sees no old time and no old distance.
  testWidgets('pickup_moved: no old time or distance until the new road '
      'answers', (tester) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    final runtime = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      externalRouting: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      simulatedArrival: false,
      skipAccountActivation: false,
    );
    addTearDown(() => DriverRuntimeConfig.current = runtime);
    final routes = _HeldRoutes();
    const start = GeoPoint(59.3279, 18.0615);
    const moved = GeoPoint(59.3391, 18.0833);
    await _pumpTrip(tester, realtime: realtime, routes: routes);
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.driverToPickup,
      projection: _projection(
        version: 2,
        pickup: {
          'lat': start.latitude,
          'lng': start.longitude,
          'address': 'Odlarvägen 2',
        },
        eta: {
          'etaSeconds': 215,
          'distanceMeters': 1249,
          'target': 'pickup',
          'at': DateTime.now().toUtc().toIso8601String(),
          'source': 'osrm',
        },
      ),
    );
    await _frames(tester);
    routes.answer(start, meters: 1249, seconds: 215);
    await _frames(tester, 30);
    expect(_island(tester).eta, '4 min');
    expect(_island(tester).detail, contains('1.2 km'));
    // The rider moves the pickup; the server has no new time yet and the
    // road there is slow to answer.
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.pickupMoved,
      status: TripStatus.driverToPickup,
      projection: _projection(
        version: 3,
        pickup: {
          'lat': moved.latitude,
          'lng': moved.longitude,
          'address': 'Odlarvägen 3',
        },
        eta: null,
      ),
    );
    await _frames(tester);
    expect(routes.asked.last, moved);
    final island = _island(tester);
    expect(island.address, 'Odlarvägen 3');
    expect(island.eta, isNot('4 min'), reason: 'the old time stays');
    expect(
      island.detail,
      isNot(contains('1.2 km')),
      reason: 'the old distance stays',
    );
    routes.answer(moved, meters: 4300, seconds: 600);
    await _frames(tester, 30);
    expect(_island(tester).eta, '10 min');
    expect(_island(tester).detail, isNot(contains('1.2 km')));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Q6: the no-show confirm says what the driver gets', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await _pumpTrip(
      tester,
      realtime: realtime,
      stage: ActiveRideStage.waitingForRider,
      waitSeconds: 6 * 60,
    );
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.arrived,
      projection: _projection(
        status: 'arrived',
        eta: null,
        waiting: {
          'arrivedAt': '2026-10-31T09:05:00Z',
          'freeUntil': '2026-10-31T09:10:00Z',
          'noShowAt': '2026-10-31T09:10:00Z',
          'chargedSeconds': 0,
          'noShowFee': {'amountMinor': 615, 'currency': 'EUR'},
          'noShowDriverShare': {'amountMinor': 492, 'currency': 'EUR'},
          'chargedSecondsNow': 60,
          'chargedSoFar': {'amountMinor': 110, 'currency': 'EUR'},
        },
      ),
    );
    await _frames(tester);
    // No ETA while arrived: the car is there.
    expect(_island(tester).eta, isNot('4 min'));

    // The island's waiting clock opens the pickup-wait sheet.
    _island(tester).onWait();
    await _frames(tester, 8);
    expect(
      find.byKey(const ValueKey<String>('waiting-time-sheet')),
      findsOneWidget,
    );
    // Q5 on the waiting sheet: the server's running cost.
    expect(find.text('Waiting charged so far: 1,10 €'), findsOneWidget);
    final sheetList = find.descendant(
      of: find.byKey(const ValueKey<String>('waiting-time-sheet')),
      matching: find.byType(Scrollable),
    );
    final rule = find.byKey(
      const ValueKey<String>('waiting-cancel-after-arrived'),
    );
    // The rule is not said on this page any more (owner 2026-12-24,
    // wwait9b.png); what it does stays.
    expect(rule, findsNothing);
    expect(
      find.text(
        'Cancelling after the driver has arrived and the free waiting is '
        'over counts as a no-show',
        skipOffstage: false,
      ),
      findsNothing,
    );
    final noShow = find.byKey(const ValueKey('waiting-no-show-cancel'));
    await tester.scrollUntilVisible(noShow, 120, scrollable: sheetList.first);
    await tester.tap(noShow);
    await _frames(tester, 8);
    expect(
      find.byKey(const ValueKey<String>('trip-cancellation-confirmation')),
      findsOneWidget,
    );
    expect(find.text('Mark as no-show?'), findsOneWidget);
    expect(find.text('4,92 €'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'decision 7 + Q6: rider cancelled after arrival → island with the share',
    (tester) async {
      final realtime = MemoryDriverRealtime();
      addTearDown(realtime.dispose);
      await _pumpTrip(
        tester,
        realtime: realtime,
        stage: ActiveRideStage.waitingForRider,
        waitSeconds: 6 * 60,
        home: true,
      );
      expect(find.byType(AcceptRide), findsOneWidget);
      realtime.emit(
        tripId: _trip,
        kind: DriverRealtimeKind.riderCancelled,
        status: TripStatus.cancelledByRider,
        // The rider's fee (never the driver's money) on the old field.
        cancelFee: Money(minorUnits: 615, currency: 'EUR'),
        projection: _projection(
          status: 'cancelled_by_rider',
          eta: null,
          cancellation: {
            'actor': 'rider',
            'reasonCode': 'plans_changed',
            'at': '2026-10-31T09:12:00Z',
            'fee': {'amountMinor': 615, 'currency': 'EUR'},
            'feeStatus': 'paid',
            'feeKind': 'no_show',
            'driverShare': {'amountMinor': 492, 'currency': 'EUR'},
          },
        ),
      );
      await _frames(tester, 30);
      expect(find.byType(AcceptRide), findsNothing);
      final message = IslandMessages.take();
      // New Year design 4: the words, and the share on a line under them.
      expect(message?.title, 'Rider cancelled');
      expect(message?.detail, '+4,92 €');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  for (final kind in [
    DriverRealtimeKind.tripProjection,
    DriverRealtimeKind.riderCancelled,
  ]) {
    testWidgets('item 12 (${kind.name}): a free rider cancel says "no fee" '
        '(server: cancellation.fee null, no driverShare)', (tester) async {
      final realtime = MemoryDriverRealtime();
      addTearDown(realtime.dispose);
      await _pumpTrip(tester, realtime: realtime, home: true);
      expect(find.byType(AcceptRide), findsOneWidget);
      realtime.emit(
        tripId: _trip,
        kind: kind,
        status: TripStatus.cancelledByRider,
        // movera-server src/trips/service.ts riderCancel: a cancel inside
        // the free minutes is { actor, reasonCode, at, fee: null }.
        projection: _projection(
          status: 'cancelled_by_rider',
          version: 3,
          cancellation: {
            'actor': 'rider',
            'reasonCode': 'plans_changed',
            'at': '2026-10-31T09:01:30Z',
            'fee': null,
          },
        ),
      );
      await _frames(tester, 30);
      expect(find.byType(AcceptRide), findsNothing);
      expect(IslandMessages.take()?.title, 'Rider cancelled · no fee');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('re-check: "Rider not at pickup" only once at the pickup', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await _pumpTrip(tester, realtime: realtime);
    tester.takeException();
    await openTripOptions(tester);
    await tester.pump(const Duration(milliseconds: 260));
    final cancel = find.byKey(
      const ValueKey<String>('active-ride-cancel-option'),
    );
    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pump(const Duration(milliseconds: 260));
    expect(
      find.byKey(const ValueKey<String>('trip-cancellation-reasons-sheet')),
      findsOneWidget,
    );
    expect(find.text('Rider asked to cancel'), findsOneWidget);
    expect(find.text('Rider not at pickup'), findsNothing);
    tester.takeException();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('re-check: the sheet button opens the trip settings', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await _pumpTrip(tester, realtime: realtime);
    await _middle(tester);
    await tester.tap(find.byTooltip('Trip settings'));
    await _frames(tester, 8);
    expect(find.byType(TripSettings), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('trip-settings-waze')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('status item 3: Waze chosen → the map button opens Waze', (
    tester,
  ) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await NavigationAppSetting.save(NavigationApp.waze, SettingsRepository());
    Uri? opened;
    await _pumpTrip(
      tester,
      realtime: realtime,
      launch: (uri) async {
        opened = uri;
        return true;
      },
    );
    final button = find.byKey(
      const ValueKey<String>('active-ride-navigation-button'),
    );
    expect(
      tester.widget<MapControlButton>(button).tooltip,
      'Navigate with Waze',
    );
    tester.widget<MapControlButton>(button).onTap();
    await _frames(tester, 4);
    expect(opened?.host, 'waze.com');
    expect(opened?.queryParameters['navigate'], 'yes');

    // Back to Google Maps: the same button, the Google Maps link.
    await NavigationAppSetting.save(
      NavigationApp.googleMaps,
      SettingsRepository(),
    );
    await _frames(tester, 4);
    expect(
      tester.widget<MapControlButton>(button).tooltip,
      'Navigate with Google Maps',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('status item 3: Trip settings saves the choice', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: TripSettings(repository: SettingsRepository())),
    );
    await _frames(tester, 4);
    expect(find.text('Google Maps'), findsOneWidget);
    expect(find.text('Waze'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('trip-settings-waze')));
    await _frames(tester, 4);
    expect(NavigationAppSetting.current.value, NavigationApp.waze);
    await SettingsRepository.settle();
    final saved = (await SharedPreferences.getInstance()).getString(
      '${SettingsRepository.sectionPrefix}trip',
    );
    expect(saved, contains('"navigationApp":"waze"'));
    NavigationAppSetting.reset();
    expect(
      await NavigationAppSetting.load(SettingsRepository()),
      NavigationApp.waze,
    );
  });

  testWidgets('checker M1: a reservation reached 8 min early → no-show only '
      'from waiting.noShowAt', (tester) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    // 10 min on the phone's own count: the local rule (5 + 5) would allow
    // the no-show, the server's moments do not (booked time + 5 min).
    await _pumpTrip(
      tester,
      realtime: realtime,
      stage: ActiveRideStage.waitingForRider,
      waitSeconds: 10 * 60,
    );
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.arrived,
      projection: _projection(
        status: 'arrived',
        eta: null,
        waiting: {
          'arrivedAt': '2026-10-31T09:52:00Z',
          // Booked 10:00, 5 free minutes after it.
          'freeUntil': '2026-10-31T10:05:00Z',
          'noShowAt': '2026-10-31T10:05:00Z',
          'chargedSeconds': 0,
          'noShowFee': {'amountMinor': 615, 'currency': 'EUR'},
          'noShowDriverShare': {'amountMinor': 492, 'currency': 'EUR'},
        },
      ),
    );
    await _frames(tester);
    expect(WaitingTerms.active.freeSeconds, 13 * 60);
    expect(WaitingTerms.active.noShowSeconds, 13 * 60);
    _island(tester).onWait();
    await _frames(tester, 8);
    expect(find.byKey(const ValueKey('waiting-no-show-cancel')), findsNothing);
    // Still in the free minutes on the island too.
    expect(_island(tester).paidWait, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('checker M2: a stale ETA without a local route says '
      '"last known"', (tester) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await _pumpTrip(tester, realtime: realtime);
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.driverToPickup,
      projection: _projection(
        eta: {
          'etaSeconds': 215,
          'distanceMeters': 1249,
          'target': 'pickup',
          'at': '2026-10-31T09:01:00Z',
          'source': 'stale',
        },
      ),
    );
    await _frames(tester);
    expect(_island(tester).eta, 'Last known: 4 min');
    expect(_island(tester).detail, 'Last known: Arrives in 4 min · 1.2 km');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (name, cancellation, title)
      in <(String, Map<String, dynamic>?, String)>[
        // Contract 0.18.6: no cancellation on the projection at all.
        ('0.18.6 server', null, 'Rider cancelled'),
        (
          'no driverShare',
          {
            'actor': 'rider',
            'reasonCode': 'plans_changed',
            'at': '2026-10-31T09:12:00Z',
            'fee': {'amountMinor': 615, 'currency': 'EUR'},
            'feeKind': 'no_show',
          },
          'Rider cancelled · No-show fee',
        ),
      ]) {
    testWidgets('checker M3: the rider\'s fee is never the driver\'s money '
        '($name)', (tester) async {
      final realtime = MemoryDriverRealtime();
      addTearDown(realtime.dispose);
      await _pumpTrip(
        tester,
        realtime: realtime,
        stage: ActiveRideStage.waitingForRider,
        waitSeconds: 6 * 60,
        home: true,
      );
      final projection = _projection(status: 'cancelled_by_rider', eta: null);
      if (cancellation != null) projection['cancellation'] = cancellation;
      realtime.emit(
        tripId: _trip,
        kind: DriverRealtimeKind.riderCancelled,
        status: TripStatus.cancelledByRider,
        cancelFee: Money(minorUnits: 615, currency: 'EUR'),
        projection: projection,
      );
      await _frames(tester, 30);
      final message = IslandMessages.take();
      expect(message?.title, title);
      expect(message?.title, isNot(contains('6,15')));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets(
    'owner G5-3: the nav button shows the Google Maps logo, or the Waze logo when Waze is chosen',
    (tester) async {
      final realtime = MemoryDriverRealtime();
      addTearDown(realtime.dispose);
      await _pumpTrip(tester, realtime: realtime);
      final google = find.byKey(
        const ValueKey<String>('active-ride-navigation-google-logo'),
      );
      final waze = find.byKey(
        const ValueKey<String>('active-ride-navigation-waze-logo'),
      );
      expect(google, findsOneWidget);
      expect(waze, findsNothing);
      await NavigationAppSetting.save(NavigationApp.waze, SettingsRepository());
      await _frames(tester, 4);
      expect(waze, findsOneWidget);
      expect(google, findsNothing);
      await NavigationAppSetting.save(
        NavigationApp.googleMaps,
        SettingsRepository(),
      );
      await _frames(tester, 4);
      expect(google, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('checker round 2: a reservation 20 min early → the no-show '
      'line says the server time', (tester) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await _pumpTrip(
      tester,
      realtime: realtime,
      stage: ActiveRideStage.waitingForRider,
      waitSeconds: 60,
    );
    final noShowAt = DateTime.utc(2026, 10, 31, 10, 5);
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.arrived,
      projection: _projection(
        status: 'arrived',
        eta: null,
        waiting: {
          'arrivedAt': '2026-10-31T09:40:00Z',
          'freeUntil': '2026-10-31T10:05:00Z',
          'noShowAt': noShowAt.toIso8601String(),
          'chargedSeconds': 0,
        },
      ),
    );
    await _frames(tester);
    _island(tester).onWait();
    await _frames(tester, 8);
    final local = noShowAt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    final time = '${two(local.hour)}:${two(local.minute)}';
    expect(
      find.text('Can be applied from $time if the rider has not arrived.'),
      findsOneWidget,
    );
    expect(find.textContaining('after 5 min'), findsNothing);
    expect(find.byKey(const ValueKey('waiting-no-show-cancel')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('follow: poll every 10 s only while the stream is down', (
    tester,
  ) async {
    var reads = 0;
    final live = installLive(
      answer: (http.Request request) {
        if (request.url.path == '/api/v1/trips/$_trip') {
          reads++;
          return _projection(
            eta: {
              'etaSeconds': 400,
              'distanceMeters': 3449,
              'target': 'pickup',
              'at': '2026-10-31T09:01:00Z',
              'source': 'estimate',
            },
          );
        }
        // The event stream never opens (503): the stream is down.
        return null;
      },
    );
    final realtime = live.realtime();
    addTearDown(() => LiveDriverServices.instance = null);
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: AcceptRide(
            tripId: _trip,
            activeRideRepository: MemoryActiveRideRepository(),
            realtime: realtime,
            locationRepository: FixedGps(),
          ),
        ),
      ),
    );
    await _frames(tester);
    // The first read is the stream's "what is known" check, not a poll.
    final before = reads;
    await tester.pump(const Duration(seconds: 9));
    await _frames(tester, 2);
    expect(reads, before, reason: 'never faster than 10 s');
    await tester.pump(const Duration(seconds: 1));
    await _frames(tester, 4);
    expect(reads, before + 1);
    expect(_island(tester).eta, '7 min');
    expect(_island(tester).detail, 'Arrives in 7 min · 3.4 km');
    await tester.pump(const Duration(seconds: 10));
    await _frames(tester, 4);
    expect(reads, before + 2);
    expect(
      jsonEncode(live.trips.projectionOf(_trip)?['eta']),
      contains('3449'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    // The driver's place is shared for the ride, not for its page: the next
    // try (the server answered 503) ends with the session, so the session
    // closes here, before the check for timers left behind.
    realtime.dispose();
    await live.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}

/// The phone's own route fetch fails (live test: GET /routes/driving…).
class _NoRoutes implements RouteRepository {
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async {
    throw StateError('route_unavailable');
  }
}

/// Every road question waits until the test answers it; each road has its
/// own bend, so the test sees which one is drawn.
class _HeldRoutes implements RouteRepository {
  final asked = <GeoPoint>[];
  final _open = <(GeoPoint, GeoPoint, Completer<RoadRoute>)>[];

  GeoPoint bendOf(GeoPoint to) =>
      GeoPoint(to.latitude + 0.002, to.longitude - 0.003);

  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) {
    asked.add(destination);
    final answer = Completer<RoadRoute>();
    _open.add((origin, destination, answer));
    return answer.future;
  }

  void answer(GeoPoint to, {required double meters, required double seconds}) {
    for (final (origin, destination, answer) in _open) {
      if (destination != to || answer.isCompleted) continue;
      answer.complete(
        RoadRoute(
          points: [origin, bendOf(to), to],
          distanceMeters: meters,
          durationSeconds: seconds,
        ),
      );
    }
  }
}
