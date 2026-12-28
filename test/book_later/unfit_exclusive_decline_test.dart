// W1-12: an Exclusive offer this phone does not show, because it does not
// fit the driver's next booked ride, is answered No at the server at once
// (`POST /offers/{id}/decline`), once, so the rider's search goes on. The
// driver sees and reads nothing. A Radar trip has no such answer.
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
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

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

const _exclusive = ValueKey<String>('home-radar-exclusive');
const _radar = ValueKey<String>('home-radar-accept');
const _decline = '/api/v1/offers/ofr_1/decline';

void main() {
  late List<Map<String, Object?>> accepted;
  late List<Map<String, Object?>> offers;
  late bool declineFails;
  late LiveDriverServices live;
  final posts = <String>[];

  /// His booked ride: its pickup is north of him.
  Map<String, Object?> booked(Duration ahead) => {
    'tripId': 'trp_booked',
    'version': 4,
    'scheduledAt': DateTime.now().toUtc().add(ahead).toIso8601String(),
    'categoryId': 'comfort',
    'rideType': 'normal',
    'pickup': {'address': 'Norr 1', 'lat': 59.40, 'lng': 18.065},
    'dropoff': {'address': 'Norr 2', 'lat': 59.42, 'lng': 18.065},
    'stops': 0,
    'distanceMeters': 3000,
    'durationSeconds': 600,
    'earnings': {'amountMinor': 10000, 'currency': 'SEK'},
    'status': 'accepted',
    'mustBeOnlineAt': DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 20))
        .toIso8601String(),
    'paymentMethod': 'card',
  };

  Map<String, Object?> offer({
    String kind = 'exclusive',
    bool toward = false,
    String source = 'system',
    Duration? bookedIn,
  }) => {
    'offerId': 'ofr_1',
    'tripId': 'trp_1',
    'kind': kind,
    'status': 'open',
    'version': 1,
    'expiresAt': DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 5))
        .toIso8601String(),
    'fare': {'amountMinor': 12675, 'currency': 'SEK'},
    'source': source,
    'scheduledAt': ?(bookedIn == null
        ? null
        : DateTime.now().toUtc().add(bookedIn).toIso8601String()),
    'pickup': {'address': 'Kungsgatan 1', 'lat': 59.334, 'lng': 18.06},
    'dropoff': toward
        ? {'address': 'Mot norr', 'lat': 59.36, 'lng': 18.065}
        : {'address': 'Mot syd', 'lat': 59.30, 'lng': 18.065},
    'categoryId': 'comfort',
    'paymentMethod': 'card',
    'pickupEtaSeconds': 60,
    'pickupMeters': 200,
    'tripSeconds': 300,
    'tripMeters': 3000,
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    ScheduledRideStore.reset();
    // As the live app runs: the real clock.
    final realNow = ScheduledClock.realNow;
    ScheduledClock.realNow = DateTime.now;
    ScheduledClock.instance = ScheduledClock();
    addTearDown(() {
      ScheduledClock.realNow = realNow;
      ScheduledClock.instance = ScheduledClock.fastDay();
    });
    posts.clear();
    offers = [];
    accepted = [booked(const Duration(minutes: 40))];
    declineFails = false;
    final client = MockClient.streaming((request, _) async {
      http.StreamedResponse json(Object body, [int status = 200]) =>
          http.StreamedResponse(
            Stream.value(utf8.encode(jsonEncode(body))),
            status,
            headers: {'content-type': 'application/json'},
          );
      final path = request.url.path;
      if (request.method == 'POST') posts.add(path);
      switch (path) {
        case '/api/v1/driver/profile':
          return json({
            'driverId': 'd1',
            'onlineStatus': 'online',
            'version': 1,
          });
        case '/api/v1/driver/reservations':
          return json({
            'items': request.url.queryParameters['scope'] == 'accepted'
                ? accepted
                : <Object>[],
            'nextCursor': null,
          });
        case '/api/v1/driver/offers':
          return json({'items': offers, 'nextCursor': null});
        case _decline:
          if (declineFails) break;
          final gone = {...offers.first, 'status': 'declined', 'version': 2};
          offers = [];
          return json(gone);
        case '/api/v1/driver/location':
          return json({'accepted': 1});
        case '/api/v1/driver/availability':
          return json({
            'driverId': 'd1',
            'onlineStatus': 'online',
            'version': 2,
          });
      }
      return json({'code': 'unavailable'}, 503);
    });
    final origin = Uri.parse('https://api.example.test');
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
  });
  tearDown(() {
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
  });

  Future<void> run(WidgetTester tester, int ms) async {
    for (var i = 0; i < ms; i += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> readOffers(WidgetTester tester) async {
    await tester.runAsync(() async {
      await live.dispatch.connect();
      live.dispatch.refreshOffers();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await run(tester, 2000);
  }

  /// Home, online, with his booked ride; then the offer comes.
  Future<void> send(WidgetTester tester, Map<String, Object?> sent) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    LiveDriverServices.instance = live;
    ScheduledRideStore.clearRides();
    final session = DriverSessionController();
    live.attach(session);
    await tester.runAsync(
      () => ScheduledRideStore.syncFromServer(live.reservations),
    );
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            navigatorObservers: [driverRouteObserver],
            home: DriverHome(
              sessionController: session,
              dispatchRepository: live.dispatch,
              locationRepository: _Gps(),
              activeRideRepository: MemoryActiveRideRepository(),
            ),
          ),
        ),
      ),
    );
    await run(tester, 2000);
    await tester.tap(find.byType(HomeGoButton).last);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await run(tester, 4500);
    IslandMessages.reset();
    offers = [sent];
    await readOffers(tester);
  }

  int declines() => posts.where((path) => path == _decline).length;

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await run(tester, 2000);
    await live.dispose();
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets('leads away from his booked ride: not shown, answered No at '
      'once and once, no words', (tester) async {
    await send(tester, offer());
    expect(find.byKey(_exclusive), findsNothing);
    expect(declines(), 1);
    expect(IslandMessages.posted, isEmpty);
    await readOffers(tester);
    expect(declines(), 1);
    await leave(tester);
  });

  testWidgets('the No is not taken by the server: not sent again', (
    tester,
  ) async {
    declineFails = true;
    await send(tester, offer());
    expect(declines(), 1);
    await readOffers(tester);
    await readOffers(tester);
    expect(declines(), 1);
    expect(find.byKey(_exclusive), findsNothing);
    await leave(tester);
  });

  testWidgets('leads toward it: shown, no answer from the phone', (
    tester,
  ) async {
    await send(tester, offer(toward: true));
    expect(find.byKey(_exclusive), findsOneWidget);
    expect(declines(), 0);
    await leave(tester);
  });

  testWidgets('his booked ride is far ahead: shown', (tester) async {
    accepted = [booked(const Duration(hours: 5))];
    await send(tester, offer());
    expect(find.byKey(_exclusive), findsOneWidget);
    expect(declines(), 0);
    await leave(tester);
  });

  testWidgets('no booked ride: shown', (tester) async {
    accepted = [];
    await send(tester, offer());
    expect(find.byKey(_exclusive), findsOneWidget);
    expect(declines(), 0);
    await leave(tester);
  });

  testWidgets('a Radar trip that leads away: not on the deck, no answer', (
    tester,
  ) async {
    await send(tester, offer(kind: 'radar'));
    expect(find.byKey(_radar), findsNothing);
    expect(declines(), 0);
    await leave(tester);
  });

  testWidgets('a booked ride an admin gives him for later: the phone gives '
      'no answer for him', (tester) async {
    await send(
      tester,
      offer(source: 'admin', bookedIn: const Duration(hours: 8)),
    );
    expect(declines(), 0);
    await leave(tester);
  });
}
