// RED PROOF (audit 2027-01-01, fault 1). The server has started a booked ride
// and its answer is lost on a bad line. SAFE: the driver's trip screen
// (AcceptRide) opens for that trip. Each test notes what is on screen at every
// step and compares it once, at the end.
//
// The booked-ride clock is a fixed day that moves only with the test's fake
// time, so neither today's date nor the real clock decides anything.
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
  bool lose = false;

  /// The Start never reaches the server.
  bool down = false;

  /// The server's own rule (src/http/idempotency.ts): the same key sent
  /// again gets the first answer, so a repair that replays is allowed.
  final _answered = <String, Object>{};
  final posts = <String>[];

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
      if (down) throw http.ClientException('no connection');
      final id = parts[parts.length - 2];
      final key = request.headers.entries
          .where((h) => h.key.toLowerCase() == 'idempotency-key')
          .map((h) => h.value)
          .firstOrNull;
      if (_answered[key] case final Object first) return json(first);
      if (started != null) {
        return json({
          'code': 'conflict',
          'reason': 'driver_on_trip',
          'message': 'x',
        }, 409);
      }
      started = id;
      if (key != null) _answered[key] = _trip(id);
      if (lose) throw http.ClientException('answer lost');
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
  // Long past on purpose: the "Start now" button alone asks the phone's own
  // clock whether the start time has come (scheduled_rides_keep.dart,
  // LeaveCountdown), and for a past day that is always yes.
  final day = DateTime(2024, 5, 14, 12);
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
    // A fixed day; only the test's fake time moves it.
    final realNow = ScheduledClock.realNow;
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    DateTime? zero;
    ScheduledClock.realNow = () {
      if (!binding.inTest) return day;
      final fake = binding.clock.now();
      return day.add(fake.difference(zero ??= fake));
    };
    ScheduledClock.instance = ScheduledClock();
    addTearDown(() {
      ScheduledClock.realNow = realNow;
      ScheduledClock.instance = ScheduledClock.fastDay();
      ScheduledRideRules.current = const ScheduledRideRules();
    });
    now = day;
  });

  Future<void> frames(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> read(WidgetTester tester) async {
    var done = false;
    unawaited(
      ScheduledRideStore.syncFromServer(
        live.reservations,
      ).whenComplete(() => done = true),
    );
    await frames(tester, 10);
    expect(done, isTrue, reason: 'the list was read');
  }

  Future<void> open(WidgetTester tester) async {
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
    await read(tester);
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
    if (server.started != null) return;
    await tester.tap(find.byType(HomeGoButton));
    await frames(tester, 45);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
    await frames(tester, 20);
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

  /// The trip screens now, by trip id.
  List<String> shown() => [
    for (final e in find.byType(AcceptRide, skipOffstage: false).evaluate())
      (e.widget as AcceptRide).tripId,
  ];

  void life(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  Future<void> backgroundAndBack(WidgetTester tester) async {
    life(tester, const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    await frames(tester, 20);
    life(tester, const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await frames(tester, 100);
  }

  const open90 = 'within 90 s';
  const openRead = 'after the list is read again';
  const openBack = 'after background and back';
  const safe = {
    open90: ['trp_b'],
    openRead: ['trp_b'],
    openBack: ['trp_b'],
  };

  /// Starts the booked ride and notes the trip screens at every step.
  Future<Map<String, List<String>>> startAndWatch(
    WidgetTester tester, {
    required bool byHand,
    required bool lose,
  }) async {
    ScheduledRideRules.current = const ScheduledRideRules(
      backupAfterMinutes: 1,
    );
    server.lose = lose;
    server.rides['trp_b'] = byHand
        ? (now.subtract(const Duration(minutes: 5)), null)
        : (
            now.add(const Duration(minutes: 20)),
            now.subtract(const Duration(minutes: 1)),
          );
    await open(tester);
    if (byHand) {
      await openDetails(tester);
      expect(server.starts, isEmpty, reason: 'only his tap starts it');
      await tester.tap(banner);
    }
    await frames(tester, 40);
    // The scene is right: this trip is his on the server.
    expect(server.starts, isNotEmpty);
    expect(server.started, 'trp_b');

    final seen = <String, List<String>>{};
    await frames(tester, 860);
    seen[open90] = shown();
    // As he would: back to Home when the ride's details are still on top.
    if (shown().isEmpty) {
      Navigator.of(
        tester.element(find.byType(DriverHome, skipOffstage: false)),
      ).popUntil((r) => r.isFirst);
      await frames(tester, 30);
    }
    await read(tester);
    await frames(tester, 50);
    seen[openRead] = shown();
    await backgroundAndBack(tester);
    seen[openBack] = shown();
    await close(tester);
    return seen;
  }

  for (final byHand in [false, true]) {
    final how = byHand ? 'by "Start now"' : 'by itself at leave time';
    testWidgets('CONTROL booked ride started $how, answer received: '
        'the trip screen opens', (tester) async {
      expect(await startAndWatch(tester, byHand: byHand, lose: false), safe);
    });
    testWidgets('booked ride started $how, ANSWER LOST: '
        'the trip screen still opens', (tester) async {
      expect(await startAndWatch(tester, byHand: byHand, lose: true), safe);
    });
  }

  testWidgets('SOFTENER answer lost, then the app is closed and opened: '
      'the trip screen opens', (tester) async {
    await startAndWatch(tester, byHand: false, lose: true);
    server.lose = false;
    CompletionJournal.resetForTesting();
    phone = PrefsActiveRideRepository();
    await open(tester);
    await frames(tester, 40);
    expect(shown(), ['trp_b']);
    await close(tester);
  });

  /// The details of trp_b, past its pickup: only his tap starts it.
  Future<void> detailsOpen(WidgetTester tester) async {
    server.rides['trp_b'] = (now.subtract(const Duration(minutes: 5)), null);
    await open(tester);
    await openDetails(tester);
    expect(server.starts, isEmpty, reason: 'only his tap starts it');
  }

  testWidgets('NEIGHBOUR "Start now" refused because he is on a trip, and '
      'that trip is this very ride: it opens, no refusal', (tester) async {
    await detailsOpen(tester);
    server.started = 'trp_b';
    await tester.tap(banner);
    await frames(tester, 50);
    final seen = shown();
    final refusal = find.textContaining('Finish your current').evaluate();
    await close(tester);
    expect(seen, ['trp_b']);
    expect(refusal, isEmpty);
  });

  testWidgets('NEIGHBOUR "Start now" never arrived: no trip opens; pressed '
      'again on a good line, it does', (tester) async {
    await detailsOpen(tester);
    server.down = true;
    await tester.tap(banner);
    await frames(tester, 400);
    expect(server.started, isNull);
    expect(shown(), isEmpty);
    server.down = false;
    await tester.tap(banner);
    await frames(tester, 50);
    final seen = shown();
    await close(tester);
    expect(server.started, 'trp_b');
    expect(seen, ['trp_b']);
  });
}
