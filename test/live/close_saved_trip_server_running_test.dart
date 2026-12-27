// "Close trip" on an old saved trip (home_recovery.dart _closeSavedTrip)
// while the server still has that trip running with this driver: the trip
// must open again and be saved, so that its next steps work.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/prefs_active_ride_repository.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';
import '../../integration_test/hold_ride_button.dart';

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

/// The server: trp_1 runs with this driver in [status].
class _Server {
  _Server(this.status);
  String status;

  /// The trip the server has with this driver; null = none.
  String? active = 'trp_1';

  /// The trip can be read, but a place is missing.
  bool noPlaces = false;
  bool down = false;
  final calls = <String>[];
  Iterable<String> get tripSteps =>
      calls.where((c) => c.startsWith('POST /api/v1/trips/'));

  late final http.Client client = MockClient.streaming((request, _) async {
    http.StreamedResponse json(Object body, [int code = 200]) =>
        http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(body))),
          code,
          headers: {'content-type': 'application/json'},
        );
    final path = request.url.path;
    calls.add('${request.method} $path');
    if (down) throw http.ClientException('no network');
    if (path.endsWith('/complete-preview')) {
      return json({'code': 'not_found'}, 404);
    }
    if (path == '/api/v1/trips/trp_1/complete') {
      status = 'completed';
      active = null;
    }
    return switch (path) {
      '/api/v1/trips/trp_1' ||
      '/api/v1/trips/trp_2' ||
      '/api/v1/trips/trp_1/complete' => json({
        'tripId': path.split('/')[4],
        'status': status,
        'version': status == 'completed' ? 7 : 6,
        'kind': 'live',
        if (!noPlaces)
          'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Sergels torg'},
        'dropoff': {'lat': 59.31, 'lng': 18.07, 'address': 'Medborgarplatsen'},
        'fare': {'amountMinor': 14943, 'currency': 'SEK'},
        'driverEarnings': {'amountMinor': 14943, 'currency': 'SEK'},
        'paymentMethod': 'card',
        'categoryId': 'economy',
        'rider': {'firstName': 'Alva', 'rating': 4.9},
      }),
      '/api/v1/driver/profile' => json({
        'driverId': 'd1',
        'onlineStatus': active == null ? 'offline' : 'on_trip',
        'version': 1,
        'activeTripId': ?active,
      }),
      '/api/v1/driver/availability' => json({
        'driverId': 'd1',
        'onlineStatus': 'online',
        'version': 2,
      }),
      '/api/v1/driver/reservations' || '/api/v1/driver/offers' => json({
        'items': <Object>[],
        'nextCursor': null,
      }),
      '/api/v1/driver/location' => json({'accepted': 1}),
      _ => json({'code': 'unavailable'}, 503),
    };
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    InMemoryWaybillRepository.instance.reset();
  });

  Future<void> frames(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  late LiveDriverServices live;
  late DriverSessionController session;

  /// The app starts on this phone.
  Future<void> open(WidgetTester tester, _Server server) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final origin = Uri.parse('https://api.test.movera.se');
    final api = ApiClient(
      client: server.client,
      baseUri: origin,
      tokens: tokens,
    );
    live = LiveDriverServices(
      client: server.client,
      origin: origin,
      tokens: tokens,
      api: api,
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    session = DriverSessionController();
    live.attach(session);
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            navigatorObservers: [driverRouteObserver],
            // The account scope, as in the live app.
            home: DriverRuntimeScope(
              session: session,
              account: DriverAccountSession(
                repository: DriverAccountRepository(api),
              ),
              homeBuilder: () => const SizedBox(),
              child: DriverHome(
                sessionController: session,
                dispatchRepository: live.dispatch,
                locationRepository: _Gps(),
                activeRideRepository: PrefsActiveRideRepository(),
              ),
            ),
          ),
        ),
      ),
    );
    await frames(tester, 30);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    LiveDriverServices.instance = null;
    await frames(tester, 20);
  }

  Future<void> oldSavedTrip(ActiveRideStage stage) async {
    final ride = PersistedActiveRide(
      tripId: 'trp_1',
      stage: stage,
      savedAt: DateTime.now().subtract(const Duration(hours: 7)),
      pickupLat: 59.33,
      pickupLng: 18.06,
      dropoffLat: 59.31,
      dropoffLng: 18.07,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      PrefsActiveRideRepository.key,
      jsonEncode(ride.toJson()),
    );
  }

  for (final (stage, status) in [
    (ActiveRideStage.headingToPickup, 'driver_to_pickup'),
    (ActiveRideStage.waitingForRider, 'arrived'),
    (ActiveRideStage.onTrip, 'in_trip'),
  ]) {
    Future<_Server> closeIt(WidgetTester tester) async {
      final server = _Server(status);
      await oldSavedTrip(stage);
      await open(tester, server);
      expect(find.text('Unresolved trip'), findsOneWidget);
      await tester.tap(find.text('Close trip'));
      await frames(tester, 40);
      expect(find.text('Unresolved trip'), findsNothing);
      // The phone alone closed it: nothing ended it on the server.
      expect(server.tripSteps, isEmpty);
      return server;
    }

    testWidgets('$status: after "Close trip" the trip the server still has '
        'opens', (tester) async {
      await closeIt(tester);
      expect(find.byType(AcceptRide), findsOneWidget);
      await close(tester);
    });

    testWidgets('$status: at the next start the trip opens and can be saved', (
      tester,
    ) async {
      final server = await closeIt(tester);
      await close(tester);
      await open(tester, server);
      await frames(tester, 30);
      expect(find.byType(AcceptRide), findsOneWidget);
      expect(find.text('Trip storage is unavailable'), findsNothing);
      final saved = await tester.runAsync(PrefsActiveRideRepository().read);
      expect(saved?.tripId, 'trp_1');
      await close(tester);
    });
  }

  PrefsActiveRideRepository phone() => PrefsActiveRideRepository();

  Future<void> tapCloseTrip(WidgetTester tester) async {
    expect(find.text('Unresolved trip'), findsOneWidget);
    await tester.tap(find.text('Close trip'));
    await frames(tester, 40);
  }

  Future<void> tapOnline(WidgetTester tester) async {
    await tester.tap(find.byType(HomeGoButton));
    await frames(tester, 5);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await frames(tester, 40);
  }

  testWidgets('the server has no trip with him: closed on the phone, and he '
      'can go online', (tester) async {
    final server = _Server('in_trip')..active = null;
    await oldSavedTrip(ActiveRideStage.onTrip);
    await open(tester, server);
    await tapCloseTrip(tester);
    expect(find.byType(AcceptRide), findsNothing);
    expect(find.text('Unresolved trip'), findsNothing);
    expect(await tester.runAsync(phone().read), isNull);
    await tapOnline(tester);
    expect(session.isOnline, isTrue);
    await close(tester);
  });

  testWidgets('another trip of his runs: the old one closes, that one opens', (
    tester,
  ) async {
    final server = _Server('in_trip')..active = 'trp_2';
    await oldSavedTrip(ActiveRideStage.onTrip);
    await open(tester, server);
    await tapCloseTrip(tester);
    expect(tester.widget<AcceptRide>(find.byType(AcceptRide)).tripId, 'trp_2');
    expect((await tester.runAsync(phone().read))?.tripId, 'trp_2');
    await close(tester);
  });

  testWidgets('still his on the server, but a place is missing there: not '
      'closed', (tester) async {
    final server = _Server('in_trip')..noPlaces = true;
    await oldSavedTrip(ActiveRideStage.onTrip);
    await open(tester, server);
    await tapCloseTrip(tester);
    expect(find.text('The saved trip could not be closed.'), findsOneWidget);
    expect((await tester.runAsync(phone().read))?.tripId, 'trp_1');
    await close(tester);
  });

  testWidgets('no answer: nothing is closed, he is told, Retry asks again and '
      'then the trip opens', (tester) async {
    final server = _Server('in_trip');
    await oldSavedTrip(ActiveRideStage.onTrip);
    server.down = true;
    await open(tester, server);
    await tapCloseTrip(tester);
    expect(find.byType(AcceptRide), findsNothing);
    expect(find.text('The saved trip could not be closed.'), findsOneWidget);
    expect((await tester.runAsync(phone().read))?.tripId, 'trp_1');
    expect(session.isOnline || session.isGoingOnline, isFalse);
    server.down = false;
    await tester.tap(find.text('Retry'));
    await frames(tester, 20);
    await tapCloseTrip(tester);
    expect(find.byType(AcceptRide), findsOneWidget);
    await close(tester);
  });

  testWidgets('a phone that already closed it by mistake on board: the trip '
      'opens at the next Home, is saved, and can be finished', (tester) async {
    final server = _Server('in_trip');
    await oldSavedTrip(ActiveRideStage.onTrip);
    // What "Close trip" of the app before left.
    await tester.runAsync(() async {
      await phone().markTerminal('trp_1', TripStatus.cancelledByDriver);
      await phone().clearForTrip('trp_1');
    });
    await open(tester, server);
    await frames(tester, 20);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect((await tester.runAsync(phone().read))?.tripId, 'trp_1');
    tester
        .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .last
        .controller!
        .animatePanelToSnapPoint();
    await frames(tester, 16);
    final action = find.byKey(
      const ValueKey<String>('active-ride-primary-action'),
    );
    await tester.ensureVisible(action);
    await holdRideButton(tester, action);
    await frames(tester, 20);
    final collect = find.byKey(const ValueKey<String>('cash-complete-ride'));
    if (collect.evaluate().isNotEmpty) {
      await tester.tap(collect);
      await frames(tester, 40);
    }
    expect(server.tripSteps, ['POST /api/v1/trips/trp_1/complete']);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    expect(find.text('Trip storage is unavailable'), findsNothing);
    expect(await tester.runAsync(phone().read), isNull);
    // Finished for good.
    await tester.runAsync(() => phone().reopen('trp_1'));
    await expectLater(
      tester.runAsync(
        () => phone().save(
          const PersistedActiveRide(
            tripId: 'trp_1',
            stage: ActiveRideStage.onTrip,
          ),
        ),
      ),
      completes,
    );
    expect(tester.takeException(), isA<StateError>());
    await close(tester);
  });

  test('a trip he cancelled himself, with its reason, stays over', () async {
    const ride = PersistedActiveRide(
      tripId: 'trp_1',
      stage: ActiveRideStage.onTrip,
    );
    for (final status in [TripStatus.cancelledByDriver, TripStatus.searching]) {
      await phone().markTerminal(
        'trp_1',
        status,
        reasonCode: 'other',
        actor: 'driver',
        authoritative: true,
      );
      await phone().reopen('trp_1');
      await expectLater(phone().save(ride), throwsStateError);
    }
  });

  testWidgets('no answer at the start, then Go online while the server has '
      'him on a trip: the trip opens, he never goes online without it', (
    tester,
  ) async {
    final server = _Server('in_trip')..down = true;
    await open(tester, server);
    expect(find.byType(AcceptRide), findsNothing);
    server.down = false;
    await tapOnline(tester);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(server.calls, isNot(contains('POST /api/v1/driver/availability')));
    await close(tester);
  });

  testWidgets('no answer at the start and no trip on the server: Go online '
      'works as before', (tester) async {
    final server = _Server('in_trip')
      ..active = null
      ..down = true;
    await open(tester, server);
    server.down = false;
    await tapOnline(tester);
    expect(find.byType(AcceptRide), findsNothing);
    expect(session.isOnline, isTrue);
    await close(tester);
  });

  testWidgets('still no answer at Go online: he stays offline and is told', (
    tester,
  ) async {
    final server = _Server('in_trip')..down = true;
    await open(tester, server);
    await tapOnline(tester);
    expect(session.isOnline || session.isGoingOnline, isFalse);
    await close(tester);
  });
}
