import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/demo_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// Job 18: a route on Home, fitted by the app's own camera sum, drawn where
/// Google's projection puts it. The map is a stand-in. The file also runs on
/// main, to compare.
class _Map extends HeadlessMapPlatform {
  final look = ValueNotifier(0);
  EdgeInsets padding = EdgeInsets.zero;
  CameraPosition? camera;
  final lines = <PolylineId, Polyline>{};

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) {
    if (camera == null) {
      camera = widgetConfiguration.initialCameraPosition;
      padding = mapConfiguration.padding ?? padding;
    }
    super.buildView(
      creationId,
      onPlatformViewCreated,
      initialCameraPosition: widgetConfiguration.initialCameraPosition,
    );
    return CustomPaint(painter: _Paint(this), size: Size.infinite);
  }

  @override
  Future<void> updateMapConfiguration(
    MapConfiguration c, {
    required int mapId,
  }) async {
    padding = c.padding ?? padding;
    look.value++;
  }

  @override
  Future<void> updatePolylines(PolylineUpdates u, {required int mapId}) async {
    for (final line in {...u.polylinesToAdd, ...u.polylinesToChange}) {
      lines[line.polylineId] = line;
    }
    u.polylineIdsToRemove.forEach(lines.remove);
    look.value++;
  }

  @override
  Future<void> moveCamera(CameraUpdate u, {required int mapId}) async {
    if (u is CameraUpdateNewCameraPosition) camera = u.cameraPosition;
    look.value++;
  }

  @override
  Future<void> animateCamera(CameraUpdate u, {required int mapId}) =>
      moveCamera(u, mapId: mapId);

  Offset at(LatLng p, Size size) {
    Offset world(LatLng p) {
      final s = math.sin(p.latitude * math.pi / 180);
      return Offset(
        (p.longitude + 180) / 360,
        .5 - math.log((1 + s) / (1 - s)) / (4 * math.pi),
      );
    }

    final scale = 256 * math.pow(2, camera!.zoom).toDouble();
    return padding.deflateRect(Offset.zero & size).center +
        (world(p) - world(camera!.target)) * scale;
  }
}

class _Paint extends CustomPainter {
  _Paint(this.map) : super(repaint: map.look);
  final _Map map;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFFE9EEF1));
    for (final line in map.lines.values) {
      final points = [for (final p in line.points) map.at(p, size)];
      if (points.length < 2) continue;
      canvas.drawPath(
        Path()..addPolygon(points, false),
        Paint()
          ..color = line.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = line.width.toDouble(),
      );
    }
    if (_road.isNotEmpty) {
      for (final end in [map.at(_road.first, size), map.at(_road.last, size)]) {
        canvas
          ..drawCircle(end, 9, Paint()..color = Colors.white)
          ..drawCircle(end, 7, Paint()..color = const Color(0xFF111614));
      }
    }
    TextPainter(
        text: const TextSpan(
          text: 'Google',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 19,
            fontWeight: FontWeight.w500,
            color: Color(0xFF5F6368),
          ),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(
        canvas,
        Offset(map.padding.left + 5, size.height - map.padding.bottom - 28),
      );
  }

  @override
  bool shouldRepaint(_Paint old) => false;
}

List<LatLng> _road = const [];

class _Roads implements RouteRepository {
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async {
    final points = [
      for (var i = 0; i <= 40; i++)
        GeoPoint(
          origin.latitude +
              (destination.latitude - origin.latitude) * (i ~/ 8 * 8) / 40,
          origin.longitude +
              (destination.longitude - origin.longitude) * i / 40,
        ),
    ];
    _road = [for (final p in points) LatLng(p.latitude, p.longitude)];
    return RoadRoute(
      points: points,
      distanceMeters: 7900,
      durationSeconds: 840,
    );
  }
}

class _Gps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3254, 18.0597),
    headingDegrees: 0,
    speedMetersPerSecond: 0,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();
}

class _Dispatch implements DispatchRepository {
  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream.value([DemoAdminOffers.directAssign]);
  @override
  Stream<List<RideOffer>> watchNextTripOffers() => const Stream.empty();
  @override
  Stream<ReservationRequestPreview> watchAssignments() => const Stream.empty();
  @override
  Stream<OfferWithdrawal> watchWithdrawals() => const Stream.empty();
  @override
  void refreshOffers() {}
  @override
  void releaseReservation(String reservationId) {}
  @override
  Future<ClaimResult> claimOffer(String offerId) async =>
      const ClaimResult.unavailable();
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;
}

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['JOB18_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    loader.addFont(
      Future.value(
        ByteData.sublistView(File('$dir/Roboto-$w.ttf').readAsBytesSync()),
      ),
    );
  }
  await loader.load();
}

void main() {
  for (final size in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('a route on Home, ${size.width.round()} wide', (t) async {
      SharedPreferences.setMockInitialValues({});
      _road = const [];
      DriverStartPosition.clearMemory();
      await _fonts();
      final before = GoogleMapsFlutterPlatform.instance;
      final map = _Map();
      GoogleMapsFlutterPlatform.instance = map;
      addTearDown(() => GoogleMapsFlutterPlatform.instance = before);
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      final notch = size.width > 350;
      t.view.padding = FakeViewPadding(
        top: notch ? 94 : 40,
        bottom: notch ? 68 : 0,
      );
      addTearDown(t.view.reset);
      await t.pumpWidget(
        LayoutViewport(
          child: ScreenUtilInit(
            designSize: const Size(375, 812),
            minTextAdapt: true,
            splitScreenMode: true,
            useInheritedMediaQuery: true,
            builder: (_, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
              home: DriverHome(
                sessionController: DriverSessionController(),
                dispatchRepository: _Dispatch(),
                routeRepository: _Roads(),
                locationRepository: _Gps(),
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 500));
      t
          .widget<GestureDetector>(
            find.byKey(const ValueKey<String>('trip-radar-touch-target')),
          )
          .onTap!
          .call();
      final card = find.byType(ExclusiveRequestSheet);
      for (var i = 0; i < 300 && card.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      // The pins' pictures are made outside the test's clock.
      for (var i = 0; i < 40; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 100));
      }
      await _shot(t, 'route-${size.width.round()}');
      final places = [for (final p in _road) map.at(p, size)];
      final box = Rect.fromLTRB(
        places.map((p) => p.dx).reduce(math.min),
        places.map((p) => p.dy).reduce(math.min),
        places.map((p) => p.dx).reduce(math.max),
        places.map((p) => p.dy).reduce(math.max),
      );
      // ignore: avoid_print
      print(
        'ROUTE ${size.width}: $box, zoom ${map.camera!.zoom}, '
        'padding ${map.padding}, card ${t.getRect(card).top}',
      );
      expect(map.lines, isNotEmpty);
      expect(box.left, greaterThan(8));
      expect(box.right, lessThan(size.width - 8));
      expect(box.bottom, lessThan(t.getRect(card).top));
      await t.pumpWidget(const SizedBox());
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    });
  }
}
