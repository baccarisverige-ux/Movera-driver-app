import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_location_share.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/widgets/movera_vehicle_marker.dart';
import 'package:movera/widgets/route_mark_pins.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// Job 16 (owner 2026-12-22): the rider on the driver's trip map is a round
/// flat pin, BLUE at the rider while the rider shares the location. GREY when
/// there is no live location: it stays at the rider's last known place; with
/// no place at all it stands at the pickup, in place of the green pickup pin.
/// Pictures: `JOB16_SHOTS=<dir> flutter test <this file>`.
final String? _shots = Platform.environment['JOB16_SHOTS'];

const _pickup = LatLng(59.3279, 18.0615);
const _rider = LatLng(59.32885, 18.06385);
const _car = GeoPoint(59.3254, 18.0597);
const _trip = 'job16';
const _blue = 0xFF2F4FE0;
const _grey = 0xFFC3C7CE;

/// A map that keeps what the app sends it and draws it on a plain ground.
class _DrawnMap extends HeadlessMapPlatform {
  final changed = ValueNotifier<int>(0);
  final markers = <String, Marker>{};

  /// As the phone's map does it (google_maps_flutter, iPhone and Android): a
  /// marker added under an id that is there already is a second one, and
  /// nothing can take the first one off the map again.
  final left = <Marker>[];

  /// The markers of the map's last build (not those sent on their own).
  Set<String> built = {};
  Set<String> firstBuilt = {};
  final lines = <String, Polyline>{};
  final images = <BitmapDescriptor, (ui.Image, double)>{};
  int markerCalls = 0, markerBytes = 0, builds = 0;
  int? _seeded;

  @override
  Widget buildView(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required CameraPosition initialCameraPosition,
    Set<Marker> markers = const <Marker>{},
    Set<Polygon> polygons = const <Polygon>{},
    Set<Polyline> polylines = const <Polyline>{},
    Set<Circle> circles = const <Circle>{},
    Set<TileOverlay> tileOverlays = const <TileOverlay>{},
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers =
        const <Factory<OneSequenceGestureRecognizer>>{},
    Map<String, dynamic> mapOptions = const <String, dynamic>{},
  }) {
    builds++;
    built = {for (final m in markers) m.markerId.value};
    if (_seeded != creationId) {
      // A new map starts with what it is made with.
      _seeded = creationId;
      this.markers.clear();
      left.clear();
      firstBuilt = {for (final m in markers) m.markerId.value};
      for (final m in markers) {
        this.markers[m.markerId.value] = m;
      }
      for (final l in polylines) {
        lines[l.polylineId.value] = l;
      }
    }
    super.buildView(
      creationId,
      onPlatformViewCreated,
      initialCameraPosition: initialCameraPosition,
    );
    return CustomPaint(painter: _Ground(this), size: Size.infinite);
  }

  @override
  Future<void> updateMarkers(MarkerUpdates u, {required int mapId}) async {
    if (u.markersToAdd.isEmpty &&
        u.markersToChange.isEmpty &&
        u.markerIdsToRemove.isEmpty) {
      return;
    }
    markerCalls++;
    for (final m in u.markersToAdd) {
      if (markers[m.markerId.value] case final before?) left.add(before);
    }
    for (final m in {
      ...u.markersToAdd,
      // An unknown id is not drawn.
      for (final m in u.markersToChange)
        if (markers.containsKey(m.markerId.value)) m,
    }) {
      markers[m.markerId.value] = m;
      if (m.icon case final BytesMapBitmap icon) {
        markerBytes += icon.byteData.length;
      }
    }
    for (final id in u.markerIdsToRemove) {
      markers.remove(id.value);
    }
    changed.value++;
  }

  @override
  Future<void> updatePolylines(PolylineUpdates u, {required int mapId}) async {
    for (final l in {...u.polylinesToAdd, ...u.polylinesToChange}) {
      lines[l.polylineId.value] = l;
    }
    for (final id in u.polylineIdsToRemove) {
      lines.remove(id.value);
    }
    changed.value++;
  }

  /// The pictures of every marker on the map now (needs runAsync).
  Future<void> decode() async {
    for (final m in [...left, ...markers.values]) {
      final icon = m.icon;
      if (icon is! BytesMapBitmap || images.containsKey(icon)) continue;
      final codec = await ui.instantiateImageCodec(icon.byteData);
      images[icon] = ((await codec.getNextFrame()).image, icon.imagePixelRatio);
    }
    changed.value++;
  }
}

/// A plain ground with a few streets: NOT Google's map.
class _Ground extends CustomPainter {
  _Ground(this.map) : super(repaint: map.changed);
  final _DrawnMap map;

  static Offset _at(LatLng p, Size size) {
    const zoom = 15.9;
    Offset world(LatLng q) {
      final s = math.sin(q.latitude * math.pi / 180);
      return Offset(
            (q.longitude + 180) / 360,
            0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi),
          ) *
          (256 * math.pow(2, zoom)).toDouble();
    }

    return world(p) -
        world(const LatLng(59.3271, 18.0616)) +
        Offset(size.width / 2, size.height * 0.42);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(const Color(0xFFFAFBF9), BlendMode.src);
    final street = Paint()
      ..color = const Color(0xFFD5D9DD)
      ..strokeWidth = 9;
    for (var i = -3; i < 9; i++) {
      final y = i * 130.0;
      canvas
        ..drawLine(Offset(0, y), Offset(size.width, y + 70), street)
        ..drawLine(Offset(i * 110.0 + 60, 0), Offset(i * 110.0, 900), street);
    }
    for (final line in map.lines.values) {
      canvas.drawPoints(
        ui.PointMode.polygon,
        [for (final p in line.points) _at(p, size)],
        Paint()
          ..color = line.color
          ..strokeWidth = line.width.toDouble()
          ..strokeCap = StrokeCap.round,
      );
    }
    final sorted = [...map.left, ...map.markers.values]
      ..sort((a, b) => a.zIndexInt.compareTo(b.zIndexInt));
    for (final m in sorted) {
      final shown = map.images[m.icon];
      if (shown == null) continue;
      final (image, ratio) = shown;
      final w = image.width / ratio, h = image.height / ratio;
      final at = _at(m.position, size);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(m.rotation * math.pi / 180)
        ..drawImageRect(
          image,
          Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(-w * m.anchor.dx, -h * m.anchor.dy, w, h),
          Paint()..filterQuality = FilterQuality.high,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(covariant _Ground oldDelegate) => true;
}

class _Loc implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: _car,
    headingDegrees: 20,
    speedMetersPerSecond: 0,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

class _Routes implements RouteRepository {
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async => RoadRoute(
    points: [
      origin,
      GeoPoint(origin.latitude + 0.0012, origin.longitude + 0.0003),
      GeoPoint(destination.latitude - 0.0006, destination.longitude),
      destination,
    ],
    distanceMeters: 320,
    durationSeconds: 120,
  );
}

bool _frame({
  required bool sharing,
  String trip = _trip,
  DateTime? now,
  LatLng at = _rider,
}) => LiveLocationHub.offer({
  'tripId': trip,
  'side': 'rider',
  'sharing': sharing,
  if (sharing) 'lat': at.latitude,
  if (sharing) 'lng': at.longitude,
}, now: now);

void main() {
  final previous = DriverRuntimeConfig.current;
  final shotKey = GlobalKey();
  late _DrawnMap map;

  setUpAll(() async {
    if (_shots != null) await _loadFonts();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final original = GoogleMapsFlutterPlatform.instance;
    map = _DrawnMap();
    GoogleMapsFlutterPlatform.instance = map;
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: false,
      externalRouting: true,
      skipAccountActivation: true,
      reservationPopup: false,
      islandHint: false,
      radarSound: false,
    );
  });
  tearDown(() {
    DriverRuntimeConfig.current = previous;
    LiveLocationHub.clear();
  });

  Future<void> frames(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Pictures are painted off the test's fake clock.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await frames(tester, 150);
    }
    await tester.runAsync(map.decode);
    await tester.pump();
  }

  final navigator = GlobalKey<NavigatorState>();
  Future<void> openTrip(
    WidgetTester tester, {
    bool stillMotion = false,
    ActiveRideStage stage = ActiveRideStage.headingToPickup,
    DriverRealtime? realtime,
  }) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: navigator,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: stillMotion),
            child: RepaintBoundary(key: shotKey, child: child),
          ),
          home: AcceptRide(
            // The sheet stays down (it opens by itself after an accept).
            justAccepted: false,
            tripId: _trip,
            riderName: 'Sara',
            pickupAddress: 'Skeppsbron 10',
            pickupArea: 'Stockholm',
            pickupPosition: _pickup,
            locationRepository: _Loc(),
            routeRepository: _Routes(),
            initialStage: stage,
            realtime: realtime,
          ),
        ),
      ),
    );
    // The screen is built and quiet before any picture is painted.
    await frames(tester, 300);
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await frames(tester, 1000);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (_shots == null) return;
    await tester.runAsync(map.decode);
    await tester.pump();
    final box =
        shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  /// The colour of the disc of the rider's pin, 12 pt left of its centre.
  Future<int?> pinColour(WidgetTester tester) async {
    final icon = map.markers['rider-live']?.icon;
    if (icon is! BytesMapBitmap) return null;
    return tester.runAsync<int?>(() async {
      await map.decode();
      final (image, ratio) = map.images[icon]!;
      final data = (await image.toByteData())!;
      final x = image.width ~/ 2 - (12 * ratio).round();
      final o = (image.height ~/ 2 * image.width + x) * 4;
      return data.getUint8(o + 3) << 24 |
          data.getUint8(o) << 16 |
          data.getUint8(o + 1) << 8 |
          data.getUint8(o + 2);
    });
  }

  Future<void> expectBlue(WidgetTester tester) async {
    expect(map.markers['rider-live']?.position, _rider);
    expect(await pinColour(tester), _blue);
    expect(map.markers['pickup']?.position, _pickup, reason: 'green pin');
  }

  /// Grey where the rider was last, and the green pickup pin too.
  Future<void> expectGreyAt(WidgetTester tester, LatLng last) async {
    expect(map.markers['rider-live']?.position, last);
    expect(await pinColour(tester), _grey);
    expect(map.markers['rider-live']?.infoWindow, InfoWindow.noText);
    expect(map.markers['pickup']?.position, _pickup, reason: 'green pin');
  }

  /// Never a location: grey at the pickup.
  Future<void> expectGrey(WidgetTester tester) async {
    expect(map.markers['rider-live']?.position, _pickup);
    expect(await pinColour(tester), _grey);
    expect(map.markers, isNot(contains('pickup')), reason: 'one mark, not two');
  }

  // These two stand first: the pin's pictures are painted once, here, later
  // than the car's, so the pin comes on its own and not with a build.
  for (final (name, shared, rebuilt) in [
    ('nothing built since it came', true, false),
    ('built again since it came', false, true),
  ]) {
    testWidgets('the rider gets in: no pin and no wave left on the map '
        '($name)', (tester) async {
      final realtime = MemoryDriverRealtime();
      addTearDown(realtime.dispose);
      await tester.runAsync(() async {
        await MoveraVehicleMarker.createIcon();
        await MoveraVehicleMarker.createHaloIcon();
        for (final kind in RouteMarkKind.values) {
          await RouteMarkPins.pin(kind);
        }
      });
      // The rider's place is known before the trip screen opens.
      LiveLocationHub.rememberPlace(
        _trip,
        GeoPoint(_rider.latitude, _rider.longitude),
      );
      if (shared) _frame(sharing: true);
      await openTrip(tester, realtime: realtime);
      expect(map.markers['rider-live']?.position, _rider);
      expect(map.firstBuilt, isNot(contains('rider-live')), reason: 'later');
      if (rebuilt) {
        tester.view.physicalSize = const Size(390, 840) * 2;
        await frames(tester, 300);
        expect(map.built, contains('rider-live'));
        expect(map.left, isEmpty, reason: 'one pin, not two');
      }
      realtime.emit(
        tripId: _trip,
        kind: DriverRealtimeKind.tripProjection,
        status: TripStatus.inTrip,
      );
      await settle(tester);
      expect(map.markers, contains('dropoff'), reason: 'on the trip');
      await shot(tester, '4-rider-in-${rebuilt ? 'built-again' : 'not-built'}');
      expect(map.markers, isNot(contains('rider-live')));
      expect(map.markers, isNot(contains('rider-wave')));
      expect(map.left, isEmpty);
      await close(tester);
    });
  }

  testWidgets('another app and back: one pin and one wave, and none once the '
      'rider is in', (tester) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    _frame(sharing: true);
    await openTrip(tester, realtime: realtime);
    await expectBlue(tester);
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    // The map is built again with no wave.
    tester.view.physicalSize = const Size(390, 840) * 2;
    await frames(tester, 500);
    expect(map.markers, isNot(contains('rider-wave')));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await frames(tester, 500);
    expect(map.markers, contains('rider-wave'));
    tester.view.physicalSize = const Size(390, 844) * 2;
    await frames(tester, 500);
    expect(map.left, isEmpty, reason: 'one wave, not two');
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.tripProjection,
      status: TripStatus.inTrip,
    );
    await settle(tester);
    expect(map.markers, isNot(contains('rider-live')));
    expect(map.markers, isNot(contains('rider-wave')));
    expect(map.left, isEmpty);
    await close(tester);
  });

  testWidgets('never shared: grey at the pickup point, in place of the '
      'green pickup pin', (tester) async {
    await openTrip(tester);
    await expectGrey(tester);
    await shot(tester, '2-not-shared');
    await close(tester);
  });

  testWidgets('shared: blue at the rider, the pickup pin stays', (
    tester,
  ) async {
    await openTrip(tester);
    _frame(sharing: true);
    await settle(tester);
    await expectBlue(tester);
    await shot(tester, '1-shared');
    await close(tester);
  });

  testWidgets('sharing stops during the ride: grey at once, and it stays at '
      'the last known place; shared again: blue', (tester) async {
    await openTrip(tester);
    _frame(sharing: true);
    await settle(tester);
    await expectBlue(tester);
    await shot(tester, '3a-before-it-stops');
    _frame(sharing: false);
    await frames(tester, 200);
    await expectGreyAt(tester, _rider);
    await frames(tester, 60000);
    await expectGreyAt(tester, _rider);
    await shot(tester, '3b-after-it-stopped');
    _frame(sharing: true);
    await frames(tester, 200);
    await expectBlue(tester);
    await close(tester);
  });

  testWidgets('an old point (over 24 s) and the point of another trip are '
      'not "shared"', (tester) async {
    await openTrip(tester);
    _frame(
      sharing: true,
      now: DateTime.now().subtract(const Duration(seconds: 25)),
    );
    await frames(tester, 300);
    await expectGrey(tester);
    _frame(sharing: true, trip: 'another');
    await frames(tester, 300);
    await expectGrey(tester);
    await close(tester);
  });

  testWidgets('no new point for 24 s (no signal): grey at the last place', (
    tester,
  ) async {
    await openTrip(tester);
    _frame(
      sharing: true,
      now: DateTime.now().subtract(const Duration(seconds: 22)),
    );
    await settle(tester);
    await expectBlue(tester);
    // The age of a point is real time.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2200)),
    );
    await frames(tester, 3000);
    await expectGreyAt(tester, _rider);
    await close(tester);
  });

  testWidgets('the blue pin glides to each new place, no jump', (tester) async {
    await openTrip(tester);
    _frame(sharing: true);
    await settle(tester);
    final from = map.markers['rider-live']!.position;
    expect(from, _rider, reason: 'the first place: at once, not from pickup');
    const next = LatLng(59.32905, 18.0642);
    _frame(sharing: true, at: next);
    final seen = <double>[from.latitude];
    for (var t = 0; t < 4000; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      final pin = map.markers['rider-live']!;
      seen.add(pin.position.latitude);
      expect(map.markers['rider-wave']!.position, pin.position);
    }
    expect(map.markers['rider-live']!.position, next);
    final whole = next.latitude - from.latitude;
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i] - seen[i - 1], inInclusiveRange(0, whole / 5));
    }
    expect(seen.toSet().length, greaterThan(10));
    expect(await pinColour(tester), _blue);
    await close(tester);
  });

  testWidgets('the trip screen is built again after sharing stopped: grey '
      'still at the last known place, not at the pickup', (tester) async {
    await openTrip(tester);
    _frame(sharing: true);
    await settle(tester);
    await expectBlue(tester);
    _frame(sharing: false);
    await frames(tester, 200);
    await expectGreyAt(tester, _rider);
    // A new trip screen for the same ride (the old one is gone, the ride is
    // still on): the rider's last place is still known.
    await tester.pumpWidget(const SizedBox.shrink());
    await frames(tester, 200);
    map.markers.clear();
    await openTrip(tester);
    await expectGreyAt(tester, _rider);
    await close(tester);
  });

  testWidgets('the last place is forgotten when the ride screen closes', (
    tester,
  ) async {
    await openTrip(tester);
    _frame(sharing: true);
    await settle(tester);
    await close(tester);
    LiveLocationHub.clear();
    map.markers.clear();
    await openTrip(tester);
    await expectGrey(tester);
    await close(tester);
  });

  testWidgets('the rider cancels: the pin goes at once, still on the ride '
      'screen', (tester) async {
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await openTrip(tester, realtime: realtime);
    _frame(sharing: true);
    await settle(tester);
    await expectBlue(tester);
    realtime.emit(
      tripId: _trip,
      kind: DriverRealtimeKind.riderCancelled,
      status: TripStatus.cancelledByRider,
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(map.markers, isNot(contains('rider-live')));
    expect(map.markers, isNot(contains('rider-wave')));
    await close(tester);
  });

  testWidgets('on the trip there is no rider pin', (tester) async {
    await openTrip(tester, stage: ActiveRideStage.onTrip);
    _frame(sharing: true);
    await settle(tester);
    expect(map.markers, contains('dropoff'));
    expect(map.markers, isNot(contains('rider-live')));
    expect(map.markers, isNot(contains('rider-wave')));
    await close(tester);
  });

  testWidgets('the wave moves without a map rebuild; it stands still under '
      'another page and in the background', (tester) async {
    await openTrip(tester);
    expect(map.markers['rider-wave']?.position, _pickup);
    var builds = map.builds;
    map
      ..markerCalls = 0
      ..markerBytes = 0;
    await frames(tester, 10000);
    final calls = map.markerCalls;
    // ignore: avoid_print
    print(
      'job 16 wave: $calls marker messages in 10 s, '
      '${map.markerBytes ~/ 10240} KiB a second, '
      '${map.builds - builds} map rebuilds',
    );
    expect(map.builds, builds);
    expect(calls, inInclusiveRange(60, 101));
    expect(map.markerBytes ~/ 10, lessThan(80 * 1024), reason: 'heat');

    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      ),
    );
    await frames(tester, 1000);
    map.markerCalls = 0;
    await frames(tester, 3000);
    expect(map.markerCalls, 0, reason: 'covered');
    navigator.currentState!.pop();
    await frames(tester, 1000);
    map.markerCalls = 0;
    await frames(tester, 2000);
    expect(map.markerCalls, greaterThan(10), reason: 'back');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await frames(tester, 500);
    map.markerCalls = 0;
    await frames(tester, 3000);
    expect(map.markerCalls, 0, reason: 'in the background');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await frames(tester, 2000);
    expect(map.markerCalls, greaterThan(10), reason: 'on screen again');
    builds = map.builds;
    await close(tester);
  });

  testWidgets('reduced motion: the pin stands still, no wave', (tester) async {
    await openTrip(tester, stillMotion: true);
    await expectGrey(tester);
    expect(map.markers, isNot(contains('rider-wave')));
    map.markerCalls = 0;
    await frames(tester, 3000);
    expect(map.markerCalls, 0);
    await close(tester);
  });
}

/// Screenshots only: the app's fonts (tests otherwise draw boxes).
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final fonts = '$root/bin/cache/artifacts/material_fonts';
  await load('Urbanist', [
    for (final f in Directory('assets/fonts/urbanist').listSync())
      if (f.path.endsWith('.ttf')) f.path,
  ]);
  await load('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
  await load('Roboto', [
    '$fonts/Roboto-Regular.ttf',
    '$fonts/Roboto-Medium.ttf',
    '$fonts/Roboto-Bold.ttf',
    '$fonts/Roboto-Black.ttf',
  ]);
}
