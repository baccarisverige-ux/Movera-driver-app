// Owner 2026-12-24: "No, when he's offline, we don't need his location."
// #837 lets Home use the medium places it already gets while offline. They
// move the car on his own map only: no request may carry a place before he
// goes online, and the first one that does is the fresh, exact place.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/widgets/movera_vehicle_marker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// The phone's own GPS, under the app's real location service.
class _Phone extends GeolocatorPlatform {
  /// The answer to "where am I", and to the same question asked again.
  Position Function() answer = () => throw TimeoutException('no fix');
  Position Function()? again;
  int reads = 0;
  final streams = StreamController<Position>.broadcast();

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async =>
      LocationAccuracyStatus.precise;
  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    reads++;
    // The service asks again within what is left of its 8 s.
    final limit = locationSettings?.timeLimit;
    final asksAgain =
        limit != null && limit < DriverLocationService.oneShotLimit;
    return (asksAgain ? again ?? answer : answer)();
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      streams.stream;
}

Position _place(
  double lat, {
  required double wide,
  Duration age = Duration.zero,
}) => Position(
  latitude: lat,
  longitude: 18.0649,
  timestamp: DateTime.now().subtract(age),
  accuracy: wide,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// The body without its clock times: "20:56:59.341Z" is no latitude 59.341.
String _withoutTimes(http.Request request) => request.body.replaceAll(
  RegExp(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z?'),
  '',
);

/// Whether a request names a place: in its address or anywhere in its body.
bool _hasPlace(http.Request request) {
  final url = Uri.decodeComponent(request.url.toString());
  final body = _withoutTimes(request);
  return request.url.path.endsWith('/driver/location') ||
      RegExp(
        r'\b(lat|lng|latitude|longitude|near|origin)\b',
        caseSensitive: false,
      ).hasMatch('$url $body') ||
      RegExp(r'\b(59|18)\.\d{2,}').hasMatch('$url $body');
}

void main() {
  late _Phone phone;
  late List<http.Request> seen;
  late LiveDriverServices live;
  final before = GeolocatorPlatform.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverStartPosition.clearMemory();
    IslandMessages.reset();
    DriverLocationService.resetForTesting();
    GeolocatorPlatform.instance = phone = _Phone();
  });
  tearDown(() {
    LiveDriverServices.instance = null;
    GeolocatorPlatform.instance = before;
    DriverLocationService.resetForTesting();
  });

  http.Response json(Object body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json'},
  );

  void makeLive() {
    seen = [];
    var status = 'offline';
    final client = MockClient((request) async {
      seen.add(request);
      if (request.url.path == '/api/v1/driver/availability') {
        status = (jsonDecode(request.body) as Map)['onlineStatus'] as String;
      }
      return switch (request.url.path) {
        '/api/v1/driver/profile' || '/api/v1/driver/availability' => json({
          'driverId': 'd1',
          'onlineStatus': status,
          'version': 1,
        }),
        '/api/v1/driver/location' => json({'accepted': 1}),
        '/api/v1/driver/offers' => json({'items': [], 'nextCursor': null}),
        _ => http.Response('', 503),
      };
    });
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final origin = Uri.parse('https://api.test.movera.se');
    LiveDriverServices.instance = live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: const DriverLocationService(),
      locationEvery: const Duration(hours: 1),
    );
  }

  Future<void> frames(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void lifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  Marker car(WidgetTester tester) => tester
      .widgetList<GoogleMap>(find.byType(GoogleMap))
      .first
      .markers
      .singleWhere((m) => m.markerId.value == 'driver_location');

  // The age of the rough place the phone first answers going online with.
  for (final (platform, age) in const [
    (TargetPlatform.iOS, Duration(minutes: 1)),
    (TargetPlatform.iOS, Duration(seconds: 2)),
    (TargetPlatform.android, Duration(seconds: 2)),
  ]) {
    testWidgets(
      '$platform, $age: no place leaves the phone while he is offline; '
      'going online sends the fresh exact one first',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        makeLive();
        final maps = GoogleMapsFlutterPlatform.instance;
        GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
        addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
        await tester.binding.setSurfaceSize(const Size(375, 812));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.runAsync(MoveraVehicleMarker.createHaloIcon);
        phone.answer = () => _place(59.3301, wide: 100);
        final session = DriverSessionController();
        live.attach(session);
        await tester.pumpWidget(
          LayoutViewport(
            child: ScreenUtilInit(
              designSize: const Size(375, 812),
              builder: (_, _) => MaterialApp(
                navigatorObservers: [driverRouteObserver],
                home: DriverHome(
                  sessionController: session,
                  dispatchRepository: live.dispatch,
                  locationRepository: const DriverLocationService(),
                ),
              ),
            ),
          ),
        );
        await frames(tester, 20);
        expect(phone.reads, greaterThan(0));
        expect(phone.streams.hasListener, isTrue, reason: 'Home listens');

        // Offline and driving: medium places, then a very wide one.
        for (final (lat, wide) in const [
          (59.3401, 100.0),
          (59.3501, 80.0),
          (59.3601, 65.0),
          (59.4201, 1500.0),
        ]) {
          phone.streams.add(_place(lat, wide: wide));
          await frames(tester, 10);
          expect(car(tester).position.latitude, closeTo(lat, .00001));
        }

        lifecycle(tester, const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]);
        await frames(tester, 10);
        phone.streams.add(_place(59.4301, wide: 100));
        await frames(tester, 10);
        lifecycle(tester, const [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]);
        await frames(tester, 10);
        phone.streams.add(_place(59.4401, wide: 100));
        await frames(tester, 20);
        expect(car(tester).position.latitude, closeTo(59.4401, .00001));

        expect(session.status, DriverOnlineStatus.offline);
        expect(
          seen,
          isNotEmpty,
          reason: 'the server was asked, without a place',
        );
        expect([
          for (final r in seen)
            if (_hasPlace(r)) '${r.method} ${r.url} ${r.body}',
        ], isEmpty);

        // He goes online. The phone first answers with the rough place it
        // still had; asked again it gives the exact one.
        phone
          ..answer = (() => _place(59.4401, wide: 100, age: age))
          ..again = () => _place(59.4499, wide: 6);
        final offline = seen.length;
        tester
            .widget<GestureDetector>(
              find.byKey(const ValueKey<String>('trip-radar-touch-target')),
            )
            .onTap!
            .call();
        await frames(tester, 30);
        expect(session.status, DriverOnlineStatus.online);
        final sent = seen.skip(offline).where(_hasPlace).toList();
        expect(sent.first.url.path, '/api/v1/driver/availability');
        final first =
            (jsonDecode(sent.first.body) as Map)['location']
                as Map<String, Object?>;
        expect((first['lat'], first['accuracy']), (59.4499, 6.0));
        final location = sent.firstWhere(
          (r) => r.url.path == '/api/v1/driver/location',
        );
        final fixes = (jsonDecode(location.body) as Map)['fixes'] as List;
        expect([for (final f in fixes) (f as Map)['lat']], [59.4499]);
        for (final rough in ['59.3', '59.42', '59.43', '59.4401']) {
          for (final r in sent) {
            expect(_withoutTimes(r), isNot(contains(rough)));
          }
        }

        // The first exact place on the map: the car, its halo, no fading.
        phone.streams.add(_place(59.4499, wide: 6));
        await frames(tester, 10);
        expect(car(tester).position.latitude, closeTo(59.4499, .00001));
        expect(car(tester).alpha, 1);
        expect(
          tester
              .widgetList<GoogleMap>(find.byType(GoogleMap))
              .first
              .markers
              .any((m) => m.markerId.value == MoveraVehicleMarker.haloId),
          isTrue,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await live.dispose();
        await frames(tester, 20);
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }
}
