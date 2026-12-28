// DRIVER-BOOKED-POPUP-LIVE (owner 2026-12-24, 11:39 UTC): the booked ride
// pop-up on Home in the live app, against a fake server that answers as
// movera-server does. Its look is held by
// test/widget/reservation_look_test.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/scheduled/hidden_booked_popups.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/zones/zone_clock.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widget/home_top_harness.dart'
    show PaintedMap, topFonts, topFrames, topShots;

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

/// The booked rides and offers of the fake server, and what it was asked.
class _Server {
  final List<Map<String, Object?>> open = [];
  final List<Map<String, Object?>> accepted = [];
  final List<Map<String, Object?>> offers = [];

  /// The answer to an Accept of a booked ride: (reason or code, status);
  /// null gives him the ride.
  (Map<String, Object?>, int)? refuse;
  bool offline = false;
  void Function()? onAccept;
  final List<http.Request> posts = [];
  final List<String> asked = [];

  List<Object?> get accepts => [
    for (final post in posts)
      if (post.url.path.endsWith('/accept') &&
          post.url.path.contains('/reservations/'))
        (post.url.pathSegments[4], jsonDecode(post.body)['expectedVersion']),
  ];

  late final http.Client client = MockClient.streaming((request, body) async {
    http.StreamedResponse json(Object answer, [int status = 200]) =>
        http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(answer))),
          status,
          headers: {'content-type': 'application/json'},
        );
    final path = request.url.path;
    asked.add(path);
    if (request.method == 'POST') {
      posts.add(
        http.Request('POST', request.url)
          ..bodyBytes = await http.ByteStream(body).toBytes(),
      );
    }
    if (path.startsWith('/api/v1/driver/reservations/') &&
        path.endsWith('/accept')) {
      if (offline) throw http.ClientException('no network');
      onAccept?.call();
      if (refuse case (final answer, final status)?) {
        return json(answer, status);
      }
      final id = request.url.pathSegments[4];
      final ride = open.firstWhere((row) => row['tripId'] == id);
      open.remove(ride);
      accepted.add({...ride, 'status': 'accepted'});
      return json(accepted.last);
    }
    switch (path) {
      case '/api/v1/driver/profile':
        return json({'driverId': 'd1', 'onlineStatus': 'online', 'version': 1});
      case '/api/v1/driver/reservations':
        return json({
          'items': request.url.queryParameters['scope'] == 'open'
              ? open
              : accepted,
          'nextCursor': null,
        });
      case '/api/v1/driver/offers':
        return json({'items': offers, 'nextCursor': null});
      case '/api/v1/driver/location':
        return json({'accepted': 1});
      case '/api/v1/driver/availability':
        return json({'driverId': 'd1', 'onlineStatus': 'online', 'version': 2});
    }
    return json({'code': 'unavailable'}, 503);
  });
}

/// A row of `GET /driver/reservations` as movera-server sends it.
Map<String, Object?> _row(
  String id, {
  bool popup = true,
  Duration ahead = const Duration(hours: 2, minutes: 10),
  int version = 3,
  int money = 9506,
  Map<String, Object?> more = const {},
}) => {
  'tripId': id,
  'version': version,
  'scheduledAt': DateTime.now().toUtc().add(ahead).toIso8601String(),
  'categoryId': 'comfort',
  'rideType': 'normal',
  'pickup': {'address': 'Gamla vägen, Stockholm', 'lat': 59.33, 'lng': 18.06},
  'dropoff': {'address': 'Solna centrum, Solna', 'lat': 59.36, 'lng': 18.0},
  'stops': 0,
  'distanceMeters': 9400,
  'durationSeconds': 1140,
  'earnings': {'amountMinor': 1, 'currency': 'SEK'},
  'driverTotal': {'amountMinor': money, 'currency': 'SEK'},
  'status': 'requested',
  'mustBeOnlineAt': DateTime.now().toUtc().toIso8601String(),
  'canStartAt': DateTime.now().toUtc().toIso8601String(),
  'popup': popup,
  'paymentMethod': 'card',
  ...more,
};

Map<String, Object?> _offer(String kind) => {
  'offerId': 'ofr_$kind',
  'tripId': 'trp_$kind',
  'kind': kind,
  'status': 'open',
  'version': 1,
  'expiresAt': DateTime.now()
      .toUtc()
      .add(const Duration(seconds: 40))
      .toIso8601String(),
  'fare': {'amountMinor': 12675, 'currency': 'SEK'},
  'driverEarnings': {'amountMinor': 10000, 'currency': 'SEK'},
  'source': 'system',
  'pickup': {'address': 'Kungsgatan 1, Stockholm', 'lat': 59.334, 'lng': 18.06},
  'dropoff': {'address': 'Odenplan, Stockholm', 'lat': 59.343, 'lng': 18.05},
  'categoryId': 'comfort',
  'paymentMethod': 'card',
  'pickupEtaSeconds': 240,
  'pickupMeters': 1200,
  'tripSeconds': 600,
  'tripMeters': 3000,
};

Finder _key(String key) => find.byKey(ValueKey<String>(key));
final _sheet = _key('reservation-popup');
final _match = _key('home-radar-reserve');

void main() {
  late _Server server;
  late LiveDriverServices live;
  late DriverSessionController session;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    ScheduledRideStore.reset();
    HiddenBookedPopups.forget();
    server = _Server();
    // As the live app runs: the pop-up on, the real clock.
    final config = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = DriverRuntimeConfig(
      simulatedArrival: config.simulatedArrival,
      externalRouting: config.externalRouting,
      skipAccountActivation: config.skipAccountActivation,
      liveMapTicker: config.liveMapTicker,
      islandHint: config.islandHint,
      radarSound: config.radarSound,
    );
    addTearDown(() => DriverRuntimeConfig.current = config);
    final realNow = ScheduledClock.realNow;
    ScheduledClock.realNow = DateTime.now;
    ScheduledClock.instance = ScheduledClock();
    addTearDown(() {
      ScheduledClock.realNow = realNow;
      ScheduledClock.instance = ScheduledClock.fastDay();
    });
  });
  tearDown(() {
    LiveDriverServices.instance = null;
    ForegroundNotices.instance.onBookedRides = null;
    ScheduledRideStore.reset();
    debugZoneTimeZone = null;
  });

  Future<void> read(WidgetTester tester) async {
    await tester.runAsync(
      () => ScheduledRideStore.syncFromServer(live.reservations),
    );
    await tester.pump();
  }

  Future<void> openApp(
    WidgetTester tester, {
    bool online = true,
    Size size = const Size(402, 874),
    double text = 1,
    String language = 'en',
  }) async {
    await topFonts(tester);
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = size * 3
      ..padding = const FakeViewPadding(top: 186, bottom: 102)
      ..viewPadding = const FakeViewPadding(top: 186, bottom: 102);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    DriverAppTexts.language = language;
    addTearDown(() => DriverAppTexts.language = 'en');
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = PaintedMap(null);
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final origin = Uri.parse('https://api.example.test');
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
    session = DriverSessionController();
    live.attach(session);
    await read(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: LayoutViewport(
          child: ScreenUtilInit(
            designSize: const Size(375, 812),
            useInheritedMediaQuery: true,
            builder: (_, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              navigatorObservers: [driverRouteObserver],
              home: DriverHome(
                key: UniqueKey(),
                sessionController: session,
                dispatchRepository: live.dispatch,
                locationRepository: _Gps(),
                activeRideRepository: MemoryActiveRideRepository(),
              ),
            ),
          ),
        ),
      ),
    );
    await topFrames(tester, 20);
    // As in the app: it opens offline, then goes online.
    if (online) {
      await tester.tap(find.byType(HomeGoButton).last);
      await topFrames(tester, 5);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    await topFrames(tester, 50);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
    live.dispose();
    await tester.pump(const Duration(seconds: 30));
  }

  Future<void> readOffers(WidgetTester tester) => tester.runAsync(() async {
    await live.dispatch.connect();
    live.dispatch.refreshOffers();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  Future<void> sendOffer(WidgetTester tester, String kind) async {
    server.offers.add(_offer(kind));
    await readOffers(tester);
    await topFrames(tester, 30);
  }

  testWidgets('a ride the server marks rises with its own facts, and only '
      'then', (tester) async {
    server.open.add(_row('trp_1', popup: false));
    await openApp(tester);
    expect(_sheet, findsNothing);
    expect(ScheduledRideStore.isOpen('trp_1'), isTrue);

    server.open[0] = _row(
      'trp_1',
      more: {
        'paymentMethod': 'cash',
        'payInCarAmount': {'amountMinor': 15000, 'currency': 'SEK'},
        'stops': 2,
      },
    );
    await read(tester);
    await topFrames(tester, 30);
    expect(_sheet, findsOneWidget);
    Finder on(String text) => find.descendant(
      of: _sheet,
      matching: find.text(text, findRichText: true),
    );
    expect(on('95,06 kr'), findsOneWidget);
    expect(on('Comfort'), findsOneWidget);
    expect(on('In 2 h'), findsOneWidget);
    expect(on('Cash'), findsOneWidget);
    expect(on('2 stops'), findsOneWidget);
    expect(find.textContaining('Booked ride · '), findsOneWidget);
    expect(server.accepts, isEmpty);
    await closeApp(tester);
  });

  testWidgets('Match asks the server once with the version he saw; won, it is '
      'in Accepted and no trip opens', (tester) async {
    server.open.add(_row('trp_1'));
    await openApp(tester);
    await tester.tap(_match);
    await tester.tap(_match, warnIfMissed: false);
    await topFrames(tester, 30);
    expect(server.accepts, [('trp_1', 3)]);
    expect(_sheet, findsNothing);
    expect(ScheduledRideStore.isOpen('trp_1'), isFalse);
    expect(ScheduledRideStore.acceptedPriceOf('trp_1'), '95,06 kr');
    expect(find.byType(DriverHome), findsOneWidget);
    expect(session.activeTripId, isNull);
    await closeApp(tester);
  });

  for (final (name, answer, words) in [
    ('taken', ('reservation_taken', 409), 'No longer available'),
    ('gone', ('reservation_not_open', 404), 'No longer available'),
    (
      'clash',
      ('reservation_clash', 409),
      'This ride is too close to another booked ride you have.',
    ),
    (
      'sent out now',
      ('reservation_in_dispatch', 409),
      'This ride is being sent to drivers now. It may come to you as an '
          'offer.',
    ),
    (
      'switched off',
      ('reservations_off', 403),
      'Booked rides are switched off in your area.',
    ),
  ]) {
    testWidgets('refused, $name: said in the words of Scheduled rides, the '
        'pop-up goes and does not come back', (tester) async {
      server.open.add(_row('trp_1'));
      server.refuse = (
        {'code': 'conflict', 'reason': answer.$1, 'message': 'x'},
        answer.$2,
      );
      await openApp(tester);
      await tester.tap(_match);
      await topFrames(tester, 8);
      expect(
        find.text(words, findRichText: true),
        findsWidgets,
        reason: 'said on Home',
      );
      await topFrames(tester, 60);
      expect(_sheet, findsNothing);
      // The server still lists it (a clash): not asked again.
      await read(tester);
      await topFrames(tester, 30);
      expect(_sheet, findsNothing);
      expect(server.accepts, hasLength(1));
      await closeApp(tester);
    });
  }

  // The phone hid these two with the demo car's list.
  for (final category in ['xl', 'electric']) {
    testWidgets('$category: the booked ride rises, and an Exclusive and a '
        'Radar offer show their cards', (tester) async {
      server.open.add(_row('trp_1', more: {'categoryId': category}));
      await openApp(tester);
      expect(_sheet, findsOneWidget);
      server.open.clear();
      await read(tester);
      await topFrames(tester, 30);
      for (final kind in ['exclusive', 'radar']) {
        server.offers.add({..._offer(kind), 'categoryId': category});
        await readOffers(tester);
        await topFrames(tester, 30);
        expect(
          find.text('100,00 kr', findRichText: true),
          findsWidgets,
          reason: kind,
        );
        server.offers.clear();
        await readOffers(tester);
        await topFrames(tester, 90);
        expect(find.text('100,00 kr', findRichText: true), findsNothing);
      }
      await closeApp(tester);
    });
  }

  testWidgets('no network: nothing is decided, Match works again', (
    tester,
  ) async {
    server.open.add(_row('trp_1'));
    server.offline = true;
    await openApp(tester);
    await tester.tap(_match);
    await topFrames(tester, 12);
    expect(_sheet, findsOneWidget);
    // The island is away while the pop-up is up, but not for this.
    double island() =>
        tester.widget<AnimatedOpacity>(_key('home-island-away')).opacity;
    expect(island(), 1);
    await topFrames(tester, 60);
    expect(island(), 0);
    server.offline = false;
    await tester.tap(_match);
    await topFrames(tester, 30);
    expect(server.accepts.last, ('trp_1', 3));
    expect(ScheduledRideStore.acceptedPriceOf('trp_1'), isNotNull);
    await closeApp(tester);
  });

  testWidgets('the rider changed it: the new price shows with the words over '
      'the sheet, and the next Match sends the new version', (tester) async {
    server.open.add(_row('trp_1'));
    server.refuse = ({'code': 'version_mismatch', 'message': 'x'}, 409);
    server.onAccept = () =>
        server.open[0] = _row('trp_1', version: 4, money: 12000);
    await openApp(tester);
    await tester.tap(_match);
    await topFrames(tester, 12);
    expect(_sheet, findsOneWidget);
    expect(find.text('120,00 kr'), findsOneWidget);
    final words = find.textContaining('This ride changed: pickup');
    expect(words, findsOneWidget);
    expect(
      tester.getRect(words).bottom,
      lessThan(tester.getRect(_match).top),
      reason: 'never over Match',
    );
    server
      ..refuse = null
      ..onAccept = null;
    await tester.tap(_match);
    await topFrames(tester, 30);
    expect(server.accepts, [('trp_1', 3), ('trp_1', 4)]);
    await closeApp(tester);
  });

  testWidgets('X hides it, the ride stays in Scheduled rides; not again, also '
      'after the app was closed', (tester) async {
    server.open.add(_row('trp_1'));
    await openApp(tester);
    await tester.tap(_key('reservation-hide'));
    await topFrames(tester, 30);
    expect(_sheet, findsNothing);
    expect(ScheduledRideStore.isOpen('trp_1'), isTrue);
    expect(server.accepts, isEmpty);
    await read(tester);
    await topFrames(tester, 30);
    expect(_sheet, findsNothing);
    await closeApp(tester);

    HiddenBookedPopups.forget();
    await openApp(tester);
    expect(_sheet, findsNothing);
    await closeApp(tester);
  });

  testWidgets('app opened again: an open one shows, a taken one does not', (
    tester,
  ) async {
    server.open.add(_row('trp_1'));
    await openApp(tester);
    expect(_sheet, findsOneWidget);
    await closeApp(tester);
    await openApp(tester);
    expect(_sheet, findsOneWidget);
    await closeApp(tester);
    server.open.clear();
    await openApp(tester);
    expect(_sheet, findsNothing);
    await closeApp(tester);
  });

  testWidgets('taken by another driver while it is up: it goes', (
    tester,
  ) async {
    server.open.add(_row('trp_1'));
    await openApp(tester);
    server.open.clear();
    await read(tester);
    await topFrames(tester, 20);
    expect(_sheet, findsNothing);
    await closeApp(tester);
  });

  testWidgets('several: one at a time, the next after the first', (
    tester,
  ) async {
    server.open
      ..add(_row('trp_1', money: 10100))
      ..add(_row('trp_2', money: 20200));
    await openApp(tester);
    expect(_sheet, findsOneWidget);
    expect(find.text('101,00 kr'), findsOneWidget);
    expect(find.text('202,00 kr'), findsNothing);
    await tester.tap(_key('reservation-hide'));
    await topFrames(tester, 30);
    expect(find.text('202,00 kr'), findsOneWidget);
    expect(find.text('101,00 kr'), findsNothing);
    await tester.tap(_match);
    await topFrames(tester, 30);
    expect(server.accepts, [('trp_2', 3)]);
    expect(_sheet, findsNothing);
    await closeApp(tester);
  });

  testWidgets('offline: none; online again it comes', (tester) async {
    server.open.add(_row('trp_1'));
    await openApp(tester, online: false);
    expect(_sheet, findsNothing);
    session.setOnline(true);
    await topFrames(tester, 40);
    expect(_sheet, findsOneWidget);
    session.setOnline(false);
    await topFrames(tester, 20);
    expect(_sheet, findsNothing);
    await closeApp(tester);
  });

  testWidgets('a running ride: none', (tester) async {
    server.open.add(_row('trp_1'));
    await openApp(tester);
    session.beginTrip('trp_other');
    await topFrames(tester, 20);
    expect(_sheet, findsNothing);
    await closeApp(tester);
  });

  for (final kind in ['exclusive', 'radar']) {
    testWidgets('a $kind offer is never held back: it takes the place at '
        'once, and the pop-up is back after it', (tester) async {
      server.open.add(_row('trp_1'));
      await openApp(tester);
      expect(_sheet, findsOneWidget);
      await sendOffer(tester, kind);
      final card = _key('$kind-offer-card-ofr_$kind');
      expect(find.text('100,00 kr', findRichText: true), findsWidgets);
      expect(_sheet, findsNothing, reason: '$card');
      server.offers.clear();
      await readOffers(tester);
      await topFrames(tester, 90);
      expect(find.text('100,00 kr', findRichText: true), findsNothing);
      expect(_sheet, findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('a $kind offer is up: the pop-up waits for it', (tester) async {
      await openApp(tester);
      await sendOffer(tester, kind);
      server.open.add(_row('trp_1'));
      await read(tester);
      await topFrames(tester, 20);
      expect(find.text('100,00 kr', findRichText: true), findsWidgets);
      expect(_sheet, findsNothing);
      await closeApp(tester);
    });
  }

  testWidgets('close to pickup the server sends it out itself: no pop-up', (
    tester,
  ) async {
    server.open.add(_row('trp_1', ahead: const Duration(minutes: 20)));
    await openApp(tester);
    expect(_sheet, findsNothing);
    await closeApp(tester);
  });

  testWidgets('the map asks for no route', (tester) async {
    server.open.add(_row('trp_1'));
    await openApp(tester);
    expect(_sheet, findsOneWidget);
    expect(server.asked.where((path) => path.contains('route')), isEmpty);
    await closeApp(tester);
  });

  testWidgets('marked while the app was away, no push and no hint: the app '
      'back in front reads the list once and it rises', (tester) async {
    server.open.add(_row('trp_1', popup: false));
    await openApp(tester);
    var reads = 0;
    var reading = Future<void>.value();
    live.onReservationsStale = () {
      reads++;
      reading = ScheduledRideStore.syncFromServer(live.reservations);
    };
    server.open[0] = _row('trp_1');
    await tester.runAsync(() async {
      live
        ..signedIn()
        ..resumed();
      await reading;
    });
    expect(reads, 1);
    await topFrames(tester, 50);
    expect(_sheet, findsOneWidget);
    await closeApp(tester);
  });

  test('a booked ride push in the open app reads the list again', () {
    var reads = 0;
    ForegroundNotices.instance.onBookedRides = () => reads++;
    ForegroundNotices.instance.received({'kind': 'reservation_popup'});
    expect(reads, 1);
    ForegroundNotices.instance.received({'kind': 'trip_message'});
    expect(reads, 1);
  });

  test('closed by a driver: hidden at the next start too, before his profile '
      'is read, and still shown to another driver', () async {
    await HiddenBookedPopups.load();
    final legal = DriverLegal.instance..useAccount(driverId: 'd1');
    addTearDown(legal.signedOut);
    await HiddenBookedPopups.add('trp_1');
    legal.useAccount(driverId: 'd2');
    expect(HiddenBookedPopups.contains('trp_1'), isFalse);
    await legal.signedOut();
    expect(HiddenBookedPopups.contains('trp_1'), isTrue);
    expect(HiddenBookedPopups.contains('trp_2'), isFalse);
    legal.useAccount(driverId: 'd1');
    expect(HiddenBookedPopups.contains('trp_1'), isTrue);
  });

  for (final (language, size, text) in const [
    ('en', Size(402, 874), 1.0),
    ('sv', Size(320, 568), 1.0),
    ('fr', Size(320, 568), 2.0),
    ('fr', Size(402, 874), 3.12),
  ]) {
    testWidgets('whole and reachable: $language ${size.width.toInt()} at '
        '$text', (tester) async {
      server.open.add(_row('trp_1', more: {'stops': 1}));
      await openApp(tester, size: size, text: text, language: language);
      expect(_sheet, findsOneWidget);
      if (topShots.isNotEmpty) {
        final shot = tester.renderObject<RenderRepaintBoundary>(_key('shot'));
        await tester.runAsync(() async {
          final image = await shot.toImage(pixelRatio: 3);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File(
            '$topShots/live-$language-${size.width.toInt()}-'
            '${(text * 100).round()}.png',
          ).writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      expect(tester.takeException(), isNull);
      await tester.tap(_match);
      await topFrames(tester, 20);
      expect(server.accepts, hasLength(1));
      await closeApp(tester);
    });
  }
}
