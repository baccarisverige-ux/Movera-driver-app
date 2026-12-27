// W1-14 (contract v0.18.286, contract.json#bookLater.driver.start): an
// accepted booked ride the server keeps for later is in Scheduled rides,
// with the words that say so. It never opens the trip page and never sends
// head-to-pickup by itself. A booked ride that starts now opens as before.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_error_message.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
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

enum _Answer {
  /// Booked for later, its search has not started: kept.
  kept,

  /// A booked ride taken from its search: it starts now.
  bookedNow,

  /// An ordinary ride.
  live,
}

void main() {
  final now = DateTime.now().toUtc();
  final pickupAt = now.add(const Duration(hours: 3));

  Map<String, Object?> projection(_Answer answer) => {
    'tripId': 'trp_1',
    'status': 'accepted',
    'version': 4,
    'kind': answer == _Answer.live ? 'now' : 'scheduled',
    'categoryId': 'comfort',
    'paymentMethod': 'card',
    'updatedAt': now.toIso8601String(),
    'pickup': {'address': 'Kungsgatan 1', 'lat': 59.334, 'lng': 18.06},
    'dropoff': {'address': 'Odenplan', 'lat': 59.343, 'lng': 18.05},
    'fare': {'amountMinor': 12675, 'currency': 'SEK'},
    'driverEarnings': {'amountMinor': 10000, 'currency': 'SEK'},
    if (answer != _Answer.live) ...{
      'scheduledAt': pickupAt.toIso8601String(),
      'reservation': {
        'mode': 'list',
        'dispatchAt':
            (answer == _Answer.kept
                    ? pickupAt.subtract(const Duration(minutes: 30))
                    : now.subtract(const Duration(minutes: 1)))
                .toIso8601String(),
        'freeChangeUntil': now.toIso8601String(),
        'noDriver': false,
        // Stays on the ride when a driver gives it back, so it says
        // nothing about whether this one is kept.
        'mustBeOnlineAt': now.toIso8601String(),
      },
    },
  };

  Map<String, Object?> offer(String kind, _Answer answer) => {
    'offerId': 'ofr_1',
    'tripId': 'trp_1',
    'kind': kind,
    'status': 'open',
    'version': 1,
    'expiresAt': now.add(const Duration(minutes: 5)).toIso8601String(),
    'fare': {'amountMinor': 12675, 'currency': 'SEK'},
    'driverEarnings': {'amountMinor': 10000, 'currency': 'SEK'},
    'source': 'system',
    if (answer != _Answer.live) 'scheduledAt': pickupAt.toIso8601String(),
    'pickup': {'address': 'Kungsgatan 1', 'lat': 59.334, 'lng': 18.06},
    'dropoff': {'address': 'Odenplan', 'lat': 59.343, 'lng': 18.05},
    'categoryId': 'comfort',
    'paymentMethod': 'card',
    'pickupEtaSeconds': 240,
    'pickupMeters': 1200,
    'tripSeconds': 600,
    'tripMeters': 3000,
  };

  Map<String, Object?> row() => {
    'tripId': 'trp_1',
    'version': 4,
    'scheduledAt': pickupAt.toIso8601String(),
    'categoryId': 'comfort',
    'rideType': 'normal',
    'pickup': {'address': 'Kungsgatan 1', 'lat': 59.334, 'lng': 18.06},
    'dropoff': {'address': 'Odenplan', 'lat': 59.343, 'lng': 18.05},
    'stops': 0,
    'distanceMeters': 3000,
    'durationSeconds': 600,
    'earnings': {'amountMinor': 10000, 'currency': 'SEK'},
    'driverTotal': {'amountMinor': 10000, 'currency': 'SEK'},
    'status': 'accepted',
    'mustBeOnlineAt': now.toIso8601String(),
    'paymentMethod': 'card',
  };

  final posts = <String>[];
  late List<Map<String, Object?>> offers;
  late bool won;

  /// The Accept's own answer is lost; the check after it says it is his.
  late bool answerLost;
  late LiveDriverServices live;

  /// The server's reason for refusing head-to-pickup; null accepts it.
  late String? refusedFor;
  late DriverSessionController driver;
  late MemoryActiveRideRepository savedTrip;

  LiveDriverServices services(_Answer answer) {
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
            'items': [
              if (won &&
                  (answer == _Answer.kept || refusedFor != null) &&
                  request.url.queryParameters['scope'] == 'accepted')
                row(),
            ],
            'nextCursor': null,
          });
        case '/api/v1/driver/offers':
          return json({'items': offers, 'nextCursor': null});
        case '/api/v1/driver/offers/ofr_1':
          return json({
            'offer': {...offers.first, 'status': 'claimed'},
            'trip': projection(answer),
          });
        case '/api/v1/offers/ofr_1/accept':
          won = true;
          if (answerLost) throw http.ClientException('dropped');
          offers = [];
          return json(projection(answer));
        case '/api/v1/trips/trp_1/head-to-pickup' when refusedFor != null:
          return json({
            'code': 'conflict',
            'reason': refusedFor,
            'message': 'no',
            // Only the too early answer carries the trip.
            if (refusedFor == 'reservation_too_early')
              'projection': projection(answer),
          }, 409);
        case '/api/v1/trips/trp_1':
          return json(projection(answer));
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
    return LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    ScheduledRideStore.reset();
    posts.clear();
    offers = [];
    won = answerLost = false;
    refusedFor = null;
    savedTrip = MemoryActiveRideRepository();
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

  Future<void> mount(
    WidgetTester tester,
    Widget Function(DriverSessionController session) page,
  ) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    LiveDriverServices.instance = live;
    ScheduledRideStore.clearRides();
    final session = driver = DriverSessionController();
    live.attach(session);
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            navigatorObservers: [driverRouteObserver],
            home: page(session),
          ),
        ),
      ),
    );
    await run(tester, 1000);
  }

  Future<void> network(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await run(tester, 300);
  }

  Future<void> readOffers(WidgetTester tester) async {
    await tester.runAsync(() async {
      await live.dispatch.connect();
      live.dispatch.refreshOffers();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await run(tester, 3000);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await run(tester, 2000);
    await live.dispose();
    await tester.pump(const Duration(seconds: 30));
  }

  final saved = HomeIslandNotices.reservationAcceptedAt(
    ServerReservation.clockOf(pickupAt),
  ).title;
  final trip = find.byType(AcceptRide, skipOffstage: false);
  bool headed() => posts.any((path) => path.endsWith('/head-to-pickup'));

  void isKept() {
    expect(posts, contains('/api/v1/offers/ofr_1/accept'));
    expect(trip, findsNothing, reason: 'no trip page');
    expect(headed(), isFalse, reason: 'nothing is started');
    expect(ScheduledRideStore.acceptedPriceOf('trp_1'), isNotNull);
  }

  void isOpen() {
    expect(trip, findsOneWidget);
    expect(headed(), isTrue);
    expect(IslandMessages.posted.map((m) => m.title), isNot(contains(saved)));
  }

  Future<void> acceptOnHome(
    WidgetTester tester,
    String kind,
    _Answer answer,
  ) async {
    live = services(answer);
    await mount(
      tester,
      (session) => DriverHome(
        sessionController: session,
        dispatchRepository: live.dispatch,
        locationRepository: _Gps(),
        activeRideRepository: savedTrip,
      ),
    );
    await run(tester, 1000);
    await tester.tap(find.byType(HomeGoButton).last);
    await network(tester);
    await run(tester, 4000);
    offers = [offer(kind, answer)];
    await readOffers(tester);
    await tester.tap(
      kind == 'exclusive'
          ? find.byKey(const ValueKey<String>('home-radar-exclusive'))
          : find.text('Match').last,
    );
    await network(tester);
    await run(tester, 4000);
    await network(tester);
  }

  for (final kind in ['exclusive', 'radar']) {
    testWidgets('$kind on Home, kept for later: Scheduled rides and its words, '
        'no trip page', (tester) async {
      await acceptOnHome(tester, kind, _Answer.kept);
      isKept();
      expect(IslandMessages.posted.map((m) => m.title), contains(saved));
      expect(
        find.byKey(const ValueKey<String>('home-radar-exclusive')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('home-radar-accept')),
        findsNothing,
      );
      await leave(tester);
    });

    for (final answer in [_Answer.bookedNow, _Answer.live]) {
      testWidgets('$kind on Home, ${answer.name}: the trip opens and heads to '
          'the pickup', (tester) async {
        await acceptOnHome(tester, kind, answer);
        isOpen();
        await leave(tester);
      });
    }
  }

  testWidgets('its answer is lost and the check says it is his: kept too', (
    tester,
  ) async {
    answerLost = true;
    await acceptOnHome(tester, 'exclusive', _Answer.kept);
    isKept();
    expect(IslandMessages.posted.map((m) => m.title), contains(saved));
    await leave(tester);
  });

  /// On Scheduled rides with the ride in his list, and Home behind it.
  Future<void> isInScheduledRides(WidgetTester tester) async {
    expect(trip, findsNothing, reason: 'no trip page');
    expect(find.byType(ScheduledRidesScreen), findsOneWidget);
    expect(find.textContaining('Odenplan'), findsWidgets);
    expect(driver.activeTripId, isNull);
    expect(await savedTrip.read(), isNull);
    Navigator.of(tester.element(find.byType(ScheduledRidesScreen))).pop();
    await run(tester, 1000);
    await network(tester);
    await run(tester, 3000);
    expect(find.byType(DriverHome), findsOneWidget);
    expect(trip, findsNothing, reason: 'it does not come back');
  }

  for (final (reason, words) in [
    ('reservation_too_early', () => tr.schedStartTooEarly),
    ('driver_on_trip', () => tr.schedStartOnTrip),
    ('driver_not_available', () => tr.schedStartOffline),
  ]) {
    testWidgets('the server refuses the start of a booked ride, $reason: '
        'Scheduled rides, and why', (tester) async {
      refusedFor = reason;
      await acceptOnHome(tester, 'exclusive', _Answer.bookedNow);
      expect(headed(), isTrue);
      expect(find.text(words()), findsOneWidget);
      await isInScheduledRides(tester);
      await leave(tester);
    });
  }

  testWidgets('the start of an ordinary ride is refused: its page stays', (
    tester,
  ) async {
    refusedFor = 'driver_not_available';
    await acceptOnHome(tester, 'exclusive', _Answer.live);
    expect(headed(), isTrue);
    expect(trip, findsOneWidget);
    expect(find.byType(ScheduledRidesScreen), findsNothing);
    await leave(tester);
  });

  testWidgets('a saved trip page of a ride kept for later opens Scheduled '
      'rides, nothing is started', (tester) async {
    won = true;
    await savedTrip.save(
      PersistedActiveRide(
        tripId: 'trp_1',
        stage: ActiveRideStage.headingToPickup,
        pickupAddress: 'Kungsgatan 1',
        dropoffAddress: 'Odenplan',
        pickupLat: 59.334,
        pickupLng: 18.06,
        dropoffLat: 59.343,
        dropoffLng: 18.05,
        savedAt: DateTime.now(),
      ),
    );
    live = services(_Answer.kept);
    await mount(
      tester,
      (session) => DriverHome(
        sessionController: session,
        dispatchRepository: live.dispatch,
        locationRepository: _Gps(),
        activeRideRepository: savedTrip,
      ),
    );
    await network(tester);
    await run(tester, 3000);
    await network(tester);
    expect(headed(), isFalse);
    await isInScheduledRides(tester);
    await leave(tester);
  });

  Future<void> matchOnList(WidgetTester tester, _Answer answer) async {
    live = services(answer);
    offers = [offer('radar', answer)];
    // The list shows what dispatch has when it opens.
    await readOffers(tester);
    await mount(
      tester,
      (_) => RideRequests(
        dispatchRepository: live.dispatch,
        locationRepository: _Gps(),
        activeRideRepository: MemoryActiveRideRepository(),
      ),
    );
    final match = find.byKey(const ValueKey<String>('radar-match-ofr_1'));
    await tester.ensureVisible(match);
    await tester.tap(match);
    await network(tester);
    await run(tester, 1000);
    await network(tester);
  }

  testWidgets('the Radar list, kept for later: said there, no trip page', (
    tester,
  ) async {
    await matchOnList(tester, _Answer.kept);
    isKept();
    expect(find.text(saved), findsOneWidget);
    await run(tester, 3500);
    expect(find.text(saved), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('radar-match-ofr_1')),
      findsNothing,
    );
    await leave(tester);
  });

  testWidgets('the Radar list, a booked ride that starts now: it opens', (
    tester,
  ) async {
    await matchOnList(tester, _Answer.bookedNow);
    isOpen();
    await leave(tester);
  });

  group('the trip steps', () {
    Future<(LiveTripOutcome, List<String>)> step(
      _Answer answer,
      Future<LiveTripOutcome> Function(LiveTripCommands trips) ask, {
      http.Response? says,
    }) async {
      final asked = <String>[];
      final client = MockClient((request) async {
        asked.add(request.url.path);
        return says ??
            http.Response(
              jsonEncode({
                ...projection(answer),
                'status': 'driver_to_pickup',
                'version': 5,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
      });
      final trips = LiveTripCommands(
        api: ApiClient(
          client: client,
          baseUri: Uri.parse('https://api.example.test'),
          tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
        ),
        lastFix: () => null,
      )..observe(Map<String, dynamic>.from(projection(answer)));
      final outcome = await ask(trips);
      return (outcome, asked);
    }

    test('kept for later: the page sends no head-to-pickup', () async {
      final (outcome, asked) = await step(
        _Answer.kept,
        (trips) => trips.begin('trp_1'),
      );
      expect(outcome.ok, isTrue);
      expect(asked, isEmpty);
    });

    for (final answer in [_Answer.bookedNow, _Answer.live]) {
      test('${answer.name}: it still does', () async {
        final (outcome, asked) = await step(
          answer,
          (trips) => trips.begin('trp_1'),
        );
        expect(outcome.ok, isTrue);
        expect(asked, ['/api/v1/trips/trp_1/head-to-pickup']);
      });
    }

    test("the driver's own Arrived asks the server and he reads why "
        'not', () async {
      final (outcome, asked) = await step(
        _Answer.kept,
        (trips) => trips.arrive('trp_1'),
        says: http.Response(
          jsonEncode({
            'code': 'conflict',
            'reason': 'reservation_too_early',
            'message': 'It is too early to start this ride.',
          }),
          409,
          headers: {'content-type': 'application/json'},
        ),
      );
      expect(asked, ['/api/v1/trips/trp_1/head-to-pickup']);
      expect(outcome.ok, isFalse);
      expect(outcome.message, tr.schedStartTooEarly);
    });

    for (final (reason, words) in [
      ('reservation_too_early', () => tr.schedStartTooEarly),
      ('driver_on_trip', () => tr.schedStartOnTrip),
      ('driver_not_available', () => tr.schedStartOffline),
    ]) {
      test('$reason has the words of Start in Scheduled rides', () {
        expect(
          liveTripErrorMessage(
            ApiError(
              statusCode: 409,
              code: 'conflict',
              message: 'x',
              reason: reason,
            ),
          ),
          words(),
        );
      });
    }
  });
}
