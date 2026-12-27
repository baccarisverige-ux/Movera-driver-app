// W1-4 and W1-10 (full application check 2026-12-25): in the live app only
// the server takes a booked ride from its driver. The phone's own clock
// never ends one, never takes one out of the list, and a ride the phone
// once marked as given back opens again when the server says it is his.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/prefs_active_ride_repository.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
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

/// movera-server: `driverReservations` lists every accepted ride whatever
/// its time; `startReservation` has no upper time limit.
class _Server {
  /// Trip id -> (pickup, leaveAt or none).
  final rides = <String, (DateTime, DateTime?)>{};
  String? started;
  final posts = <String>[];

  /// Runs while a start is being answered.
  Future<void> Function()? duringStart;

  Map<String, Object?> _trip(String id) => {
    'tripId': id,
    'status': started == id ? 'driver_to_pickup' : 'accepted',
    'version': started == id ? 6 : 5,
    'kind': 'scheduled',
    'scheduledAt': rides[id]!.$1.toUtc().toIso8601String(),
    'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Sergels torg'},
    'dropoff': {'lat': 59.31, 'lng': 18.07, 'address': 'Medborgarplatsen'},
    'fare': {'amountMinor': 14943, 'currency': 'SEK'},
    'driverEarnings': {'amountMinor': 14943, 'currency': 'SEK'},
    'paymentMethod': 'card',
    'categoryId': 'economy',
    'rider': {'firstName': 'Alva', 'rating': 4.9},
  };

  Map<String, Object?> _row(String id) {
    final (pickup, leave) = rides[id]!;
    final from = pickup.subtract(const Duration(hours: 1)).toUtc();
    return {
      ..._trip(id),
      'rideType': 'normal',
      'stops': 0,
      'distanceMeters': 8000,
      'durationSeconds': 1080,
      'earnings': {'amountMinor': 14943, 'currency': 'SEK'},
      'mustBeOnlineAt': from.toIso8601String(),
      'canStartAt': from.toIso8601String(),
      'reservation': {
        if (leave != null) 'leaveAt': leave.toUtc().toIso8601String(),
        if (leave != null) 'driveSeconds': 600,
      },
    };
  }

  late final http.Client client = MockClient.streaming((request, _) async {
    http.StreamedResponse json(Object body, [int status = 200]) =>
        http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(body))),
          status,
          headers: {'content-type': 'application/json'},
        );
    final path = request.url.path;
    if (request.method == 'POST') posts.add(path);
    final parts = request.url.pathSegments;
    if (path.contains('/driver/reservations/') && parts.last == 'start') {
      final id = parts[parts.length - 2];
      started = id;
      await duringStart?.call();
      return json(_trip(id));
    }
    if (path == '/api/v1/trips/${parts.last}' &&
        rides.containsKey(parts.last)) {
      return json(_trip(parts.last));
    }
    return switch (path) {
      '/api/v1/driver/profile' => json({
        'driverId': 'd1',
        'onlineStatus': started == null ? 'online' : 'on_trip',
        'version': 1,
        if (started != null) 'activeTripId': started,
      }),
      '/api/v1/driver/reservations' => json({
        'items': [
          if (request.url.queryParameters['scope'] == 'accepted')
            for (final id in rides.keys)
              if (id != started) _row(id),
        ],
        'nextCursor': null,
      }),
      '/api/v1/driver/offers' => json({
        'items': <Object>[],
        'nextCursor': null,
      }),
      '/api/v1/driver/location' => json({'accepted': 1}),
      '/api/v1/driver/availability' => json({
        'driverId': 'd1',
        'onlineStatus': 'online',
        'version': 2,
      }),
      _ => json({'code': 'unavailable'}, 503),
    };
  });

  List<String> get starts => [
    for (final post in posts)
      if (post.endsWith('/start')) post.split('/').reversed.elementAt(1),
  ];
}

void main() {
  late _Server server;
  late LiveDriverServices live;
  late ActiveRideRepository phone;
  late DateTime now;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    InMemoryWaybillRepository.instance.reset();
    ScheduledRideStore.reset();
    ScheduledRideRules.current = const ScheduledRideRules();
    server = _Server();
    phone = PrefsActiveRideRepository();
    // The live app runs on the real clock.
    final realNow = ScheduledClock.realNow;
    ScheduledClock.realNow = DateTime.now;
    ScheduledClock.instance = ScheduledClock();
    addTearDown(() {
      ScheduledClock.realNow = realNow;
      ScheduledClock.instance = ScheduledClock.fastDay();
      ScheduledRideRules.current = const ScheduledRideRules();
    });
    now = DateTime.now();
  });

  Future<void> frames(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> read(WidgetTester tester) async {
    await tester.runAsync(
      () => ScheduledRideStore.syncFromServer(live.reservations),
    );
    await frames(tester, 10);
  }

  Future<void> open(WidgetTester tester, {bool online = true}) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final origin = Uri.parse('https://api.test.movera.se');
    live = LiveDriverServices(
      client: server.client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: server.client, baseUri: origin, tokens: tokens),
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
    ScheduledRideStore.clearRides();
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = DriverSessionController();
    live.attach(session);
    await tester.runAsync(
      () => ScheduledRideStore.syncFromServer(live.reservations),
    );
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            navigatorObservers: [driverRouteObserver],
            home: DriverHome(
              sessionController: session,
              dispatchRepository: live.dispatch,
              locationRepository: _Gps(),
              activeRideRepository: phone,
            ),
          ),
        ),
      ),
    );
    await frames(tester, 30);
    // As in the app: it opens offline, then he goes online.
    if (!online || server.started != null) return;
    await tester.tap(find.byType(HomeGoButton));
    await frames(tester, 5);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await frames(tester, 40);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
    await frames(tester, 20);
  }

  List<String?> held() => [
    for (final ride in ScheduledRideStore.upcoming) ride.id,
  ];
  void nothingGiven() {
    expect(ScheduledRideStore.backupNote.value, isNull);
    expect(
      IslandMessages.posted.map((m) => m.title),
      isNot(contains('Given to backup driver')),
    );
  }

  Future<void> openDetails(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(DriverHome))).push(
      MaterialPageRoute<void>(builder: (_) => const ScheduledRidesScreen()),
    );
    await frames(tester, 10);
    await tester.tap(find.text('Accepted').first);
    await frames(tester, 6);
    await tester.tap(find.textContaining('Sergels torg').first);
    await frames(tester, 10);
  }

  final banner = find.byKey(
    const ValueKey<String>('scheduled-leave-countdown'),
  );
  final startSheet = find.byKey(const ValueKey<String>('booked-start-sheet'));

  for (final withLeave in [true, false]) {
    testWidgets('pickup time passed (${withLeave ? 'with' : 'without'} the '
        "server's time to leave): the ride stays, says it is late, and "
        'starts by hand', (tester) async {
      final pickup = now.subtract(const Duration(minutes: 20));
      server.rides['trp_late'] = (
        pickup,
        withLeave ? pickup.subtract(const Duration(minutes: 15)) : null,
      );
      await open(tester);
      expect(held(), ['trp_late']);
      nothingGiven();
      expect(find.byType(AcceptRide), findsNothing, reason: 'not by itself');
      expect(ScheduledRideStore.reminder.value, startsWith('Head to your '));
      final said = IslandMessages.posted.length;

      // Every new read of the list keeps it, and it is said once.
      await read(tester);
      await read(tester);
      expect(held(), ['trp_late']);
      expect(IslandMessages.posted, hasLength(said));
      nothingGiven();

      await openDetails(tester);
      expect(banner, findsOneWidget);
      expect(find.textContaining('The pickup time was '), findsOneWidget);
      expect(find.textContaining('Arrive '), findsNothing);
      await tester.tap(banner);
      await frames(tester, 40);
      expect(server.starts, ['trp_late']);
      expect(find.byType(AcceptRide), findsOneWidget);
      expect(
        tester.widget<AcceptRide>(find.byType(AcceptRide)).tripId,
        'trp_late',
      );
      await close(tester);
    });
  }

  testWidgets('offline and late, the backup minutes over: the ride stays; the '
      'server alone decides', (tester) async {
    ScheduledRideRules.current = const ScheduledRideRules(
      backupAfterMinutes: 0,
    );
    server.rides['trp_late'] = (
      now.add(const Duration(minutes: 10)),
      now.subtract(const Duration(minutes: 5)),
    );
    await open(tester, online: false);
    await frames(tester, 20);
    expect(held(), ['trp_late']);
    nothingGiven();
    expect(server.starts, isEmpty);
    await close(tester);
  });

  testWidgets('a late ride does not stop the next one: that one starts at its '
      'time', (tester) async {
    server.rides['trp_late'] = (now.subtract(const Duration(hours: 3)), null);
    server.rides['trp_next'] = (
      now.add(const Duration(minutes: 20)),
      now.subtract(const Duration(minutes: 1)),
    );
    var sheet = false;
    await open(tester);
    for (var i = 0; i < 30; i++) {
      await frames(tester, 1);
      sheet |= startSheet.evaluate().isNotEmpty;
    }
    expect(server.starts, ['trp_next']);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(sheet, isTrue, reason: 'the start sheet came over the ride');
    expect(held(), contains('trp_late'));
    nothingGiven();
    await close(tester);
  });

  testWidgets('the list read again while the server starts the ride: the trip '
      'opens all the same', (tester) async {
    server.duringStart = () =>
        ScheduledRideStore.syncFromServer(live.reservations);
    server.rides['trp_next'] = (
      now.add(const Duration(minutes: 20)),
      now.subtract(const Duration(minutes: 1)),
    );
    var sheet = false;
    await open(tester);
    for (var i = 0; i < 60; i++) {
      sheet |= startSheet.evaluate().isNotEmpty;
      await frames(tester, 1);
    }
    expect(server.starts, ['trp_next']);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(sheet, isTrue, reason: 'also when it opens as the current trip');
    await close(tester);
  });

  testWidgets('marked as given back on this phone, still his on the server: '
      'it opens and can be saved', (tester) async {
    server.rides['trp_late'] = (now.subtract(const Duration(minutes: 4)), null);
    server.started = 'trp_late';
    await tester.runAsync(
      () => (phone as TerminalRideRepository).markTerminal(
        'trp_late',
        TripStatus.requested,
      ),
    );
    await open(tester);
    await frames(tester, 30);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(find.text('Trip storage is unavailable'), findsNothing);
    final saved = await tester.runAsync(phone.read);
    expect(saved?.tripId, 'trp_late', reason: 'Arrived and Start save here');
    await close(tester);
  });

  for (final on in [true, false]) {
    testWidgets(
      'pickup time passed while the app was closed, late warning '
      '${on ? 'on: he is told, once for each ride' : 'off: nothing is said'}',
      (tester) async {
        ScheduledRideRules.current = ScheduledRideRules(lateWarning: on);
        server.rides['trp_late'] = (
          now.subtract(const Duration(minutes: 20)),
          null,
        );
        server.rides['trp_older'] = (
          now.subtract(const Duration(hours: 2)),
          null,
        );
        List<String> told() => [
          for (final message in IslandMessages.posted)
            if (message.title.startsWith('Head to your ')) message.title,
        ];
        await open(tester, online: false);
        expect(told().toSet(), hasLength(on ? 2 : 0));
        expect(told(), hasLength(on ? 2 : 0));
        expect(
          ScheduledRideStore.reminder.value,
          on ? startsWith('Head to your ') : isNull,
        );
        await read(tester);
        await read(tester);
        expect(told(), hasLength(on ? 2 : 0));
        expect(held(), ['trp_older', 'trp_late'], reason: 'they stay his');
        await close(tester);
      },
    );
  }

  testWidgets('started from the server, gone from the list, back with him '
      'later in the same run: the next start reaches the server too', (
    tester,
  ) async {
    server.duringStart = () =>
        ScheduledRideStore.syncFromServer(live.reservations);
    server.rides['trp_back'] = (
      now.add(const Duration(minutes: 20)),
      now.subtract(const Duration(minutes: 1)),
    );
    await open(tester);
    await frames(tester, 60);
    expect(server.starts, ['trp_back']);
    await close(tester);

    // It was given back, and the server gives it to him again.
    server
      ..started = null
      ..duringStart = null;
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    phone = PrefsActiveRideRepository();
    await open(tester);
    await frames(tester, 60);
    expect(server.starts, ['trp_back', 'trp_back']);
    expect(find.byType(AcceptRide), findsOneWidget);
    await close(tester);
  });
}
