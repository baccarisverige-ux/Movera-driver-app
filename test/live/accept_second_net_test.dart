// L-ACCEPT-HANG-4S, the second net: after any end of an Accept that is not a
// clear "yours", Home asks the server for his current trip and opens it.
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
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

void main() {
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Map<String, Object?> projection(String status) => {
    'tripId': 'srv-trip-9',
    'status': status,
    'version': 4,
    'categoryId': 'economy',
    'paymentMethod': 'card',
    'acceptedAt': '2026-10-26T10:00:00Z',
    'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Drottninggatan 1'},
    'dropoff': {'lat': 59.35, 'lng': 18.07, 'address': 'Odenplan'},
    'fare': {'amountMinor': 15000, 'currency': 'SEK'},
    'driverEarnings': {'amountMinor': 12000, 'currency': 'SEK'},
    'pickupPay': {'amountMinor': 155, 'currency': 'SEK'},
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
  });
  tearDown(() => LiveDriverServices.instance = null);

  /// What the server says now.
  late String? activeTripId;
  late int profileStatus;
  late int profileReads;

  /// The server answers this many reads of the profile (the trip), then
  /// none; -1 = every one.
  late int profileAnswers;
  late int tripAnswers;
  late _Storage saved;
  late FutureOr<http.Response> Function() acceptAnswer;

  Map<String, Object?> offer(String status) => {
    'offerId': 'o1',
    'tripId': 'srv-trip-9',
    'kind': 'radar',
    'status': status,
    'version': 1,
    'expiresAt': DateTime.now()
        .add(const Duration(minutes: 5))
        .toUtc()
        .toIso8601String(),
    'fare': {'amountMinor': 15000, 'currency': 'SEK'},
    'source': 'system',
    'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Drottninggatan 1'},
    'dropoff': {'lat': 59.35, 'lng': 18.07, 'address': 'Odenplan'},
    'categoryId': 'economy',
    'paymentMethod': 'card',
    'pickupEtaSeconds': 180,
    'pickupMeters': 900,
    'tripSeconds': 720,
    'tripMeters': 5200,
  };

  Future<void> run(WidgetTester tester, Duration time) async {
    for (var i = 0; i < time.inMilliseconds; i += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<LiveDriverServices> pumpHome(WidgetTester tester) async {
    activeTripId = null;
    profileStatus = 200;
    profileReads = 0;
    profileAnswers = tripAnswers = -1;
    saved = _Storage();
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/api/v1/driver/profile':
          profileReads++;
          if (profileAnswers == 0) return http.Response('', 503);
          if (profileAnswers > 0) profileAnswers--;
          return json(profileStatus, {
            'driverId': 'd1',
            'onlineStatus': 'offline',
            'version': 3,
            'activeTripId': ?activeTripId,
          });
        case '/api/v1/trips/srv-trip-9':
          if (tripAnswers == 0) return http.Response('', 503);
          if (tripAnswers > 0) tripAnswers--;
          return json(200, projection('accepted'));
        case '/api/v1/driver/offers':
          return json(200, {
            'items': [offer('open')],
            'nextCursor': null,
          });
        case '/api/v1/offers/o1/accept':
          return acceptAnswer();
      }
      return http.Response('', 503);
    });
    final live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
      ),
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, __) => MaterialApp(
            home: DriverHome(
              sessionController: DriverSessionController(),
              dispatchRepository: live.dispatch,
              locationRepository: _Gps(),
              activeRideRepository: saved,
            ),
          ),
        ),
      ),
    );
    await run(tester, const Duration(seconds: 2));
    live.dispatch.ingest({
      'sequence': 1,
      'kind': 'offer_created',
      'offer': offer('open'),
    });
    await run(tester, const Duration(milliseconds: 200));
    expect(find.byType(AcceptRide), findsNothing);
    profileReads = 0;
    return live;
  }

  /// The Accept, up to its end.
  Future<ClaimResult> accept(
    WidgetTester tester,
    LiveDriverServices live,
  ) async {
    ClaimResult? result;
    live.dispatch.claimOffer('o1').then((r) => result = r).ignore();
    for (var i = 0; i < 300 && result == null; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return result!;
  }

  Future<void> leave(WidgetTester tester, LiveDriverServices live) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    await run(tester, const Duration(seconds: 2));
  }

  http.Response gone() =>
      json(409, {'code': 'conflict', 'projection': offer('withdrawn')});
  http.Response dropped() => throw http.ClientException('dropped');

  void opened(WidgetTester tester) {
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(
      tester.widget<AcceptRide>(find.byType(AcceptRide)).tripId,
      'srv-trip-9',
    );
  }

  testWidgets('told "gone", but the server holds the trip for him: it opens', (
    tester,
  ) async {
    final live = await pumpHome(tester);
    acceptAnswer = gone;
    activeTripId = 'srv-trip-9';
    final result = await accept(tester, live);
    expect(result.outcome, ClaimOutcome.alreadyClaimed);
    await run(tester, const Duration(seconds: 2));
    opened(tester);
    await leave(tester, live);
  });

  testWidgets('"No connection", and the Accept lands a moment later: the '
      'second ask opens the trip', (tester) async {
    final live = await pumpHome(tester);
    acceptAnswer = dropped;
    final result = await accept(tester, live);
    expect(result.outcome, ClaimOutcome.networkError);
    await run(tester, const Duration(seconds: 1));
    expect(find.byType(AcceptRide), findsNothing);
    activeTripId = 'srv-trip-9';
    await run(tester, const Duration(seconds: 6));
    opened(tester);
    await leave(tester, live);
  });

  testWidgets('the line is still down: the ask that got no answer is made '
      'again until the server answers', (tester) async {
    final live = await pumpHome(tester);
    acceptAnswer = dropped;
    await accept(tester, live);
    activeTripId = 'srv-trip-9';
    profileStatus = 503;
    await run(tester, const Duration(seconds: 10));
    expect(find.byType(AcceptRide), findsNothing);
    profileStatus = 200;
    await run(tester, const Duration(seconds: 20));
    opened(tester);
    await leave(tester, live);
  });

  testWidgets('no trip at the server: asked twice, then never again', (
    tester,
  ) async {
    final live = await pumpHome(tester);
    acceptAnswer = gone;
    await accept(tester, live);
    await run(tester, const Duration(seconds: 40));
    expect(find.byType(AcceptRide), findsNothing);
    expect(profileReads, 2);
    await leave(tester, live);
  });

  testWidgets('a clear "yours": the server is not asked', (tester) async {
    final live = await pumpHome(tester);
    acceptAnswer = () => json(200, projection('accepted'));
    final result = await accept(tester, live);
    expect(result.isSuccess, isTrue);
    await run(tester, const Duration(seconds: 10));
    expect(profileReads, 0);
    await leave(tester, live);
  });

  testWidgets('a second Accept is on its way, then won: it opens its trip '
      'itself, the net does not open it as well', (tester) async {
    final live = await pumpHome(tester);
    acceptAnswer = dropped;
    await accept(tester, live);
    final answer = Completer<http.Response>();
    acceptAnswer = () => answer.future;
    activeTripId = 'srv-trip-9';
    ClaimResult? second;
    live.dispatch.claimOffer('o1').then((r) => second = r).ignore();
    await run(tester, const Duration(seconds: 6));
    expect(second, isNull);
    expect(find.byType(AcceptRide), findsNothing);
    answer.complete(json(200, projection('accepted')));
    await run(tester, const Duration(seconds: 10));
    expect(second!.isSuccess, isTrue);
    expect(find.byType(AcceptRide), findsNothing);
    await leave(tester, live);
  });

  // The supervisor 2026-12-23: the trip was read a second time to open it,
  // and when that read failed nothing opened and nobody asked again.
  Route<void> page() => MaterialPageRoute<void>(
    builder: (_) => const Scaffold(body: Text('list')),
  );
  for (final covered in [false, true]) {
    for (final what in ['trip', 'profile']) {
      testWidgets('${covered ? 'a page over Home' : 'Home on top'}: the $what '
          'is read once and the line drops: his trip opens', (tester) async {
        final live = await pumpHome(tester);
        if (covered) {
          unawaited(
            Navigator.of(tester.element(find.byType(DriverHome))).push(page()),
          );
        }
        await run(tester, const Duration(seconds: 1));
        acceptAnswer = gone;
        activeTripId = 'srv-trip-9';
        if (what == 'trip') tripAnswers = 1;
        if (what == 'profile') profileAnswers = 1;
        await accept(tester, live);
        await run(tester, const Duration(seconds: 60));
        opened(tester);
        await leave(tester, live);
      });
    }
  }

  testWidgets("the phone's own storage does not answer: the trip opens", (
    tester,
  ) async {
    final live = await pumpHome(tester);
    saved.broken = true;
    acceptAnswer = gone;
    activeTripId = 'srv-trip-9';
    await accept(tester, live);
    await run(tester, const Duration(seconds: 60));
    opened(tester);
    await leave(tester, live);
  });

  testWidgets('a page is just sliding in over Home: it closes and the trip '
      'opens, once', (tester) async {
    final live = await pumpHome(tester);
    acceptAnswer = gone;
    activeTripId = 'srv-trip-9';
    live.dispatch.claimOffer('o1').ignore();
    unawaited(pushSingle(tester.element(find.byType(DriverHome)), page()));
    await run(tester, const Duration(seconds: 10));
    expect(find.byType(AcceptRide, skipOffstage: false), findsOneWidget);
    expect(find.text('list', skipOffstage: false), findsNothing);
    await leave(tester, live);
  });

  void feed(
    LiveDriverServices live,
    int sequence,
    String kind,
    String status,
  ) => live.dispatch.ingest({
    'sequence': sequence,
    'kind': kind,
    'offer': offer(status),
  });

  testWidgets('the feed says "claimed" (by him) long after "No connection": '
      'the server is asked again and the trip opens', (tester) async {
    final live = await pumpHome(tester);
    acceptAnswer = dropped;
    await accept(tester, live);
    await run(tester, const Duration(seconds: 20));
    expect(profileReads, 2);
    activeTripId = 'srv-trip-9';
    final gone = <OfferGoneReason>[];
    live.dispatch.watchWithdrawals().listen((g) => gone.add(g.reason));
    feed(live, 2, 'offer_updated', 'claimed');
    await run(tester, const Duration(seconds: 2));
    opened(tester);
    expect(gone, isNot(contains(OfferGoneReason.claimedElsewhere)));
    await leave(tester, live);
  });

  testWidgets('the same word after a clear "yours", or while the Accept is '
      'on its way: nothing is asked', (tester) async {
    final live = await pumpHome(tester);
    final answer = Completer<http.Response>();
    acceptAnswer = () => answer.future;
    ClaimResult? result;
    live.dispatch.claimOffer('o1').then((r) => result = r).ignore();
    await run(tester, const Duration(seconds: 1));
    feed(live, 2, 'offer_updated', 'claimed');
    await run(tester, const Duration(seconds: 1));
    answer.complete(json(200, projection('accepted')));
    await run(tester, const Duration(seconds: 1));
    expect(result!.isSuccess, isTrue);
    feed(live, 3, 'offer_updated', 'claimed');
    await run(tester, const Duration(seconds: 10));
    expect(profileReads, 0);
    await leave(tester, live);
  });

  // `offer_withdrawn, claimed`: no known server sends it; it keeps the
  // meaning it had.
  for (final status in ['claimed_elsewhere', 'claimed']) {
    testWidgets('another driver took it ("offer_withdrawn, $status"): still '
        '"taken", nothing is asked', (tester) async {
      final live = await pumpHome(tester);
      final gone = <OfferGoneReason>[];
      live.dispatch.watchWithdrawals().listen((g) => gone.add(g.reason));
      feed(live, 2, 'offer_withdrawn', status);
      await run(tester, const Duration(seconds: 6));
      expect(gone, [OfferGoneReason.claimedElsewhere]);
      expect(profileReads, 0);
      await leave(tester, live);
    });
  }

  testWidgets('a page is open over Home: it closes and the trip opens', (
    tester,
  ) async {
    final live = await pumpHome(tester);
    Navigator.of(tester.element(find.byType(DriverHome))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('list')),
      ),
    );
    await run(tester, const Duration(seconds: 1));
    expect(find.text('list'), findsOneWidget);
    acceptAnswer = gone;
    activeTripId = 'srv-trip-9';
    await accept(tester, live);
    await run(tester, const Duration(seconds: 3));
    opened(tester);
    expect(find.text('list', skipOffstage: false), findsNothing);
    await leave(tester, live);
  });
}

/// The saved trip's storage, which the test can break.
class _Storage extends MemoryActiveRideRepository {
  bool broken = false;
  @override
  Future<PersistedActiveRide?> read() async =>
      broken ? throw ActiveRideStorageUnavailable('test') : await super.read();
}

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
