// Decision 274 (owner): he closes the app, opens it later somewhere else
// and the car stays where he closed it.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/auth/phone_country_default.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/home_place.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/movera_vehicle_marker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

class _Gps implements DriverLocationRepository {
  Future<DriverLocation> Function() oneShot = () =>
      Completer<DriverLocation>().future;
  final updates = StreamController<DriverLocation>.broadcast();
  int streamsOpened = 0;
  @override
  Future<DriverLocation> getCurrentPosition() => oneShot();
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) {
    streamsOpened++;
    return updates.stream;
  }
}

class _Map extends HeadlessMapPlatform {
  LatLng? camera;
  void _seen(CameraUpdate update) {
    if (update is CameraUpdateNewCameraPosition) {
      camera = update.cameraPosition.target;
    }
  }

  @override
  Future<void> moveCamera(CameraUpdate u, {required int mapId}) async =>
      _seen(u);
  @override
  Future<void> animateCamera(CameraUpdate u, {required int mapId}) async =>
      _seen(u);
}

Marker _marker(WidgetTester tester) => tester
    .widgetList<GoogleMap>(find.byType(GoogleMap))
    .first
    .markers
    .singleWhere((m) => m.markerId.value == 'driver_location');
LatLng _car(WidgetTester tester) => _marker(tester).position;
bool _halo(WidgetTester tester) => tester
    .widgetList<GoogleMap>(find.byType(GoogleMap))
    .first
    .markers
    .any((m) => m.markerId.value == MoveraVehicleMarker.haloId);
final _words = find.text('Location updating…');

DriverLocation _fix(GeoPoint at, {double wide = 8, Duration? age}) =>
    DriverLocation(
      point: at,
      measuredAt: DateTime.now().subtract(age ?? Duration.zero),
      accuracyMeters: wide,
    );

/// Long enough for the island to be awake and for its words.
Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The app goes away and comes back; [meanwhile] happens between.
Future<void> _away(WidgetTester tester, void Function() meanwhile) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await _settle(tester);
  meanwhile();
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await _settle(tester);
}

void main() {
  setUp(() {
    DriverStartPosition.clearMemory();
    StartCountryHints.reset();
  });

  const closedAt = LatLng(59.6519, 17.9186); // where the app was closed
  const nowAt = GeoPoint(59.3326, 18.0649); // 36 km away, where the phone is

  late _Map map;

  Future<_Gps> open(
    WidgetTester tester,
    Future<DriverLocation> Function() first, {
    DriverSessionController? session,
  }) async {
    SharedPreferences.setMockInitialValues({
      DriverStartPosition.key: jsonEncode({
        'lat': closedAt.latitude,
        'lng': closedAt.longitude,
      }),
    });
    await tester.runAsync(MoveraVehicleMarker.createHaloIcon);
    final gps = _Gps()..oneShot = first;
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = map = _Map();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: DriverHome(locationRepository: gps, sessionController: session),
        ),
      ),
    );
    await _settle(tester);
    return gps;
  }

  const closedPoint = GeoPoint(59.6519, 17.9186);

  // Owner 2026-12-24: offline the app asks the phone for nothing more exact
  // than before, so Home uses the medium places it already gets.
  testWidgets('opened elsewhere, offline, only medium places come: the car '
      'leaves the old place and stands at the newest one', (tester) async {
    final gps = await open(
      tester,
      () async => throw TimeoutException('no fix'),
    );
    expect(_car(tester), closedAt);
    expect(_marker(tester).alpha, lessThan(1), reason: 'not the live car');
    expect(_halo(tester), isFalse, reason: 'the halo is the live car');
    await _wait(tester);
    expect(_words, findsOneWidget);

    gps.updates.add(_fix(nowAt, wide: 100));
    await _wait(tester);
    expect(_car(tester), LatLng(nowAt.latitude, nowAt.longitude));
    expect(_marker(tester).alpha, 1);
    expect(_words, findsNothing);
    expect(map.camera?.latitude, closeTo(nowAt.latitude, .002));

    // He drives on, still offline: about 1 km north.
    const later = GeoPoint(59.3416, 18.0649);
    gps.updates.add(_fix(later, wide: 100));
    await _wait(tester);
    expect(_car(tester), LatLng(later.latitude, later.longitude));
    expect(map.camera?.latitude, closeTo(later.latitude, .002));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('put away and taken up elsewhere, offline: the old answer never '
      'passes for the live car; a medium place moves car and camera', (
    tester,
  ) async {
    final gps = await open(tester, () async => _fix(closedPoint));
    await _wait(tester);
    expect(_marker(tester).alpha, 1);
    await _away(tester, () {
      gps.oneShot = () async =>
          _fix(closedPoint, age: const Duration(minutes: 20));
    });
    await _wait(tester);
    expect(_car(tester), closedAt);
    expect(_marker(tester).alpha, lessThan(1));
    expect(_words, findsOneWidget);

    gps.updates.add(_fix(nowAt, wide: 100));
    await _wait(tester);
    expect(_car(tester), LatLng(nowAt.latitude, nowAt.longitude));
    expect(_marker(tester).alpha, 1);
    expect(_words, findsNothing);
    expect(map.camera?.latitude, closeTo(nowAt.latitude, .002));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('offline, a medium place that may be the same place, or one '
      'older than what the car shows: the car does not jump', (tester) async {
    final gps = await open(tester, () async => _fix(nowAt));
    await _wait(tester);
    final stands = LatLng(nowAt.latitude, nowAt.longitude);
    // About 70 m away and 100 m wide.
    gps.updates.add(_fix(const GeoPoint(59.33323, 18.0649), wide: 100));
    await _wait(tester);
    expect(_car(tester), stands);
    expect(_marker(tester).alpha, 1);
    // Farther away, but measured before the place he stands on.
    gps.updates.add(
      _fix(closedPoint, wide: 100, age: const Duration(seconds: 90)),
    );
    await _wait(tester);
    expect(_car(tester), stands);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('offline, only a very wide place comes: the car goes there, but '
      'faded, and Home says so', (tester) async {
    final gps = await open(
      tester,
      () async => throw TimeoutException('no fix'),
    );
    gps.updates.add(_fix(nowAt, wide: 1500));
    await _wait(tester);
    expect(_car(tester), LatLng(nowAt.latitude, nowAt.longitude));
    expect(_marker(tester).alpha, lessThan(1));
    expect(_words, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the car stands on a medium place and he goes online: a medium '
      'place no longer moves it, the first exact one does', (tester) async {
    final session = DriverSessionController();
    addTearDown(session.dispose);
    final gps = await open(
      tester,
      () async => throw TimeoutException('no fix'),
      session: session,
    );
    gps.updates.add(_fix(nowAt, wide: 100));
    await _wait(tester);
    session.setOnline(true);
    await _wait(tester);
    const later = GeoPoint(59.3416, 18.0649);
    gps.updates.add(_fix(later, wide: 100));
    await _wait(tester);
    expect(_car(tester), LatLng(nowAt.latitude, nowAt.longitude));
    expect(_marker(tester).alpha, lessThan(1));

    gps.updates.add(_fix(later));
    await _wait(tester);
    expect(_car(tester), LatLng(later.latitude, later.longitude));
    expect(_marker(tester).alpha, 1);
    expect(map.camera?.latitude, closeTo(later.latitude, .002));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a good position at once: no fading, no words', (tester) async {
    final gps = await open(tester, () async => _fix(nowAt));
    expect(_marker(tester).alpha, 1);
    // One rough fix that agrees with the place changes nothing.
    gps.updates.add(_fix(nowAt, wide: 65));
    await _wait(tester);
    expect(_marker(tester).alpha, 1);
    expect(_words, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('location not allowed: the card says it, not "updating"', (
    tester,
  ) async {
    await open(
      tester,
      () async => throw const LocationPermissionDeniedException(),
    );
    await _wait(tester);
    expect(_marker(tester).alpha, lessThan(1));
    expect(_words, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('only bad fixes for 10 s: the place is old, whatever they say', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 23, 12);
    final place = HomePlace(onChanged: () {}, now: () => now)..good(nowAt);
    place.bad();
    expect(place.old, isFalse);
    now = now.add(HomePlace.goodFor);
    await tester.pump(HomePlace.goodFor);
    expect(place.old, isTrue);
    expect(place.tells, isFalse);
    await tester.pump(HomePlace.wordsAfter);
    expect(place.tells, isTrue);
    place.good(nowAt);
    expect((place.old, place.tells), (false, false));
    place.dispose();
  });
}
