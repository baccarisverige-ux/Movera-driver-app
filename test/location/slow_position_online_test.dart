// Owner's phone picture 2026-12-25: "Turn on location to go online" while the
// phone's location was on. The app was started again, and the first position
// was slow. Only the phone may say that location is off; else the app keeps
// looking, and the notice goes with the first position.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/home_reason_card.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

DriverLocation _place() => DriverLocation(
  point: const GeoPoint(59.3326, 18.0649),
  accuracyMeters: 5,
  measuredAt: DateTime.now(),
);

/// A phone whose reads fail with [error] until it is null, and whose stream
/// gives what the test adds.
class _Gps implements DriverLocationRepository {
  _Gps([this.error]);
  Object? error;
  final heard = StreamController<DriverLocation>.broadcast();
  @override
  Future<DriverLocation> getCurrentPosition() async =>
      error == null ? _place() : throw error!;
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      heard.stream;
}

/// geolocator_apple holds ONE answer for a one-shot read: a second question
/// takes its place, and the first is never answered.
class _IPhone extends GeolocatorPlatform {
  bool on = true;
  LocationAccuracyStatus accuracy = LocationAccuracyStatus.precise;
  int questions = 0;
  Completer<Position>? _waiting;

  void answer() {
    _waiting?.complete(
      Position(
        latitude: 59.3,
        longitude: 18,
        timestamp: DateTime.now(),
        accuracy: 8,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      ),
    );
    _waiting = null;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => on;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async => accuracy;
  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    questions++;
    return (_waiting = Completer<Position>()).future;
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      const Stream<Position>.empty();
}

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  /// The server; it holds the driver [status] and remembers what was sent.
  late List<String> sent;
  Future<http.Response> Function(http.Request) server(
    String status, {
    bool resumeOnline = false,
  }) {
    sent = [];
    var now = status;
    return (request) async {
      if (request.url.path == '/api/v1/driver/availability') {
        now = jsonDecode(request.body)['onlineStatus'] as String;
        sent.add(now);
      } else if (request.url.path != '/api/v1/driver/profile') {
        return http.Response('', 503);
      }
      return _json({
        'driverId': 'd1',
        'onlineStatus': now,
        'version': 3,
        'resumeOnline': resumeOnline && now == 'online',
      });
    };
  }

  LiveDriverServices services(
    Future<http.Response> Function(http.Request) answer,
    DriverLocationRepository gps,
  ) {
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient(answer);
    final origin = Uri.parse('https://api.test.movera.se');
    return LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: gps,
      locationEvery: const Duration(hours: 1),
    );
  }

  group('Go online', () {
    test('a slow first position is no refusal: it goes online with the '
        'first position of the stream', () async {
      final gps = _Gps(TimeoutException('no answer'));
      final live = services(server('offline'), gps);
      String? told = 'not answered';
      unawaited(live.presence.goOnline().then((t) => told = t));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(told, 'not answered');
      expect(sent, isEmpty);
      gps.heard.add(_place());
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(told, isNull);
      expect(sent, ['online']);
      await live.dispose();
    });

    test('while it looks, Go offline ends it and nothing is sent', () async {
      final gps = _Gps(TimeoutException('no answer'));
      final live = services(server('offline'), gps);
      var done = false;
      unawaited(live.presence.goOnline().then((_) => done = true));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(done, isFalse);
      expect(await live.presence.goOffline(), isNull);
      await pumpEventQueue();
      expect(done, isTrue);
      gps.heard.add(_place());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(sent, isEmpty);
      await live.dispose();
    });
  });

  group('the iPhone', () {
    late _IPhone phone;
    final before = GeolocatorPlatform.instance;
    setUp(() {
      DriverLocationService.resetForTesting();
      GeolocatorPlatform.instance = phone = _IPhone();
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      GeolocatorPlatform.instance = before;
      DriverLocationService.resetForTesting();
    });

    test(
      'Home and Go online ask at the same time: both get the answer',
      () async {
        const service = DriverLocationService();
        final got = <String>[];
        unawaited(service.getCurrentPosition().then((_) => got.add('home')));
        unawaited(service.getFreshPosition().then((_) => got.add('online')));
        await pumpEventQueue();
        phone.answer();
        await pumpEventQueue();
        expect(got, unorderedEquals(['home', 'online']));
        expect(phone.questions, 1);
      },
    );

    test('location off is told as off, approximate as approximate', () async {
      final live = services(server('offline'), const DriverLocationService());
      phone.on = false;
      expect(await live.presence.goOnline(), tr.locationRequired);
      phone
        ..on = true
        ..accuracy = LocationAccuracyStatus.reduced;
      expect(await live.presence.goOnline(), tr.preciseLocationOff);
      expect(sent, isEmpty);
      await live.dispose();
    });
  });

  group('Home', () {
    final previous = DriverRuntimeConfig.current;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      DriverStartPosition.clearMemory();
      IslandMessages.reset();
      ScheduledRideStore.reset();
      DriverAreaWatch.instance.reset();
      DriverSetOfflineNotice.instance.clear();
      DriverRuntimeConfig.current = const DriverRuntimeConfig(
        simulatedArrival: false,
        externalRouting: false,
        skipAccountActivation: true,
        liveMapTicker: false,
        reservationPopup: false,
        islandHint: false,
      );
    });
    tearDown(() {
      DriverRuntimeConfig.current = previous;
      LiveDriverServices.instance = null;
    });

    Future<void> frames(WidgetTester tester, int count) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<DriverSessionController> open(
      WidgetTester tester,
      DriverLocationRepository gps,
      Future<http.Response> Function(http.Request) answer,
    ) async {
      final live = LiveDriverServices.instance = services(answer, gps);
      final maps = GoogleMapsFlutterPlatform.instance;
      GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
      addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = DriverSessionController(initialOnline: false);
      await tester.pumpWidget(
        LayoutViewport(
          child: ScreenUtilInit(
            designSize: const Size(375, 812),
            minTextAdapt: true,
            splitScreenMode: true,
            useInheritedMediaQuery: true,
            builder: (_, _) => MaterialApp(
              home: DriverHome(
                sessionController: session,
                dispatchRepository: live.dispatch,
                initialOnline: false,
                locationRepository: gps,
                activeRideRepository: MemoryActiveRideRepository(),
              ),
            ),
          ),
        ),
      );
      await frames(tester, 20);
      return session;
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await LiveDriverServices.instance?.dispose();
      await frames(tester, 20);
    }

    Finder radar() => find.byType(HomeGoButton).last;
    final off = find.text('Turn on location to go online');

    testWidgets('Go online with a slow position: never "Turn on location"; '
        '"Location updating…", then online with the first position', (
      tester,
    ) async {
      final gps = _Gps(TimeoutException('no answer'));
      final session = await open(tester, gps, server('offline'));
      await tester.tap(radar());
      await frames(tester, 80);
      expect(off, findsNothing);
      expect(session.isGoingOnline, isTrue);
      expect(find.text('Location updating…'), findsOneWidget);
      expect(find.text('Starting the server…'), findsNothing);
      gps.error = null;
      gps.heard.add(_place());
      await frames(tester, 10);
      expect(session.isOnline, isTrue);
      expect(sent, ['online']);
      await leave(tester);
    });

    testWidgets('while it looks, a tap on the radar ends it', (tester) async {
      final gps = _Gps(TimeoutException('no answer'));
      final session = await open(tester, gps, server('offline'));
      await tester.tap(radar());
      await frames(tester, 80);
      expect(session.isGoingOnline, isTrue);
      await tester.tap(radar());
      await frames(tester, 20);
      expect(session.isGoingOnline, isFalse);
      expect(session.isOnline, isFalse);
      expect(off, findsNothing);
      expect(sent, isEmpty);
      await leave(tester);
    });

    testWidgets('the app started again while online, the position 15 s late: '
        'he stays online and nothing says that location is off', (
      tester,
    ) async {
      final gps = _Gps(TimeoutException('no answer'));
      final session = await open(
        tester,
        gps,
        server('online', resumeOnline: true),
      );
      // At no moment a notice, not on the map and not in the sheet.
      for (var i = 0; i < 130; i++) {
        await frames(tester, 1);
        expect(off, findsNothing);
        expect(find.byType(HomeReasonCard), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('home-reminder-phone')),
          findsNothing,
        );
        expect(session.isOnline, isFalse);
      }
      expect(sent, isEmpty);
      gps.error = null;
      gps.heard.add(_place());
      await frames(tester, 20);
      expect(session.isOnline, isTrue);
      expect(sent, isEmpty);
      await leave(tester);
    });

    testWidgets('the server\'s "no position" goes with the next position', (
      tester,
    ) async {
      final gps = _Gps();
      await open(tester, gps, (request) async {
        if (request.url.path != '/api/v1/driver/availability') {
          return server('offline')(request);
        }
        return http.Response(
          jsonEncode({
            'code': 'invalid_transition',
            'message': 'no position',
            'requestId': 'r',
            'retryable': false,
            'reason': 'location_required',
            'projection': {'onlineStatus': 'offline', 'version': 3},
          }),
          409,
          headers: {'content-type': 'application/json'},
        );
      });
      await tester.tap(radar());
      await frames(tester, 30);
      expect(off, findsOneWidget);
      gps.heard.add(_place());
      await frames(tester, 5);
      expect(off, findsNothing);
      await leave(tester);
    });

    testWidgets('location was off and is on again, the position still slow: '
        'the reminder goes', (tester) async {
      final gps = _Gps(
        const DriverLocationException('Location services are turned off.'),
      );
      await open(tester, gps, server('offline'));
      expect(off, findsOneWidget);
      gps.error = TimeoutException('no answer');
      await tester.tap(radar()); // reads again
      await frames(tester, 20);
      expect(off, findsNothing);
      await leave(tester);
    });

    testWidgets('one short error of the iPhone\'s location: no notice', (
      tester,
    ) async {
      final gps = _Gps();
      await open(tester, gps, server('offline'));
      gps.heard.addError(const PositionUpdateException('denied'));
      await frames(tester, 5);
      expect(off, findsNothing);
      await leave(tester);
    });
  });
}
