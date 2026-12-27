// The route of an Exclusive or Radar offer on the Home map (owner 24 Dec:
// his own picture of build 97, and wres3 for the look): the offer's own
// road at once and without a route call, the pills whole on the screen, no
// false line when no road is known.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show CameraUpdateNewCameraPosition;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/route_camera_fit.dart';
import 'package:movera/core/routing/offer_routes.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:movera/widgets/offer_pill_sides.dart';
import 'package:movera/widgets/offer_route_line.dart';
import 'package:movera/widgets/offer_route_marks.dart';
import 'package:movera/widgets/route_mark_pins.dart';

import '../support/encode_polyline.dart';
import 'home_top_harness.dart';

class _Dispatch implements DispatchRepository {
  final offers = StreamController<List<RideOffer>>.broadcast(sync: true);
  List<RideOffer> now = const [];

  void send(List<RideOffer> next) => offers.add(now = next);

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream<List<RideOffer>>.multi((sink) {
    sink.addSync(now);
    offers.stream.listen(sink.addSync);
  });

  @override
  Stream<List<RideOffer>> watchNextTripOffers() =>
      Stream.value(const <RideOffer>[]);

  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;

  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();

  @override
  void refreshOffers() {}

  @override
  void releaseReservation(String reservationId) {}

  @override
  Stream<ReservationRequestPreview> watchAssignments() =>
      const Stream<ReservationRequestPreview>.empty();

  @override
  Future<ClaimResult> claimOffer(String offerId) async =>
      const ClaimResult.unavailable();
}

/// As the app's: an offer's kept road first, then a call. The call answers
/// 200 with an estimate without points, as the server did for the owner.
class _Routes implements RouteRepository {
  int calls = 0;

  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async {
    final kept = OfferRoutes.leg(origin, destination);
    if (kept != null) return kept;
    calls++;
    return const RoadRoute(
      points: [],
      distanceMeters: 40000,
      durationSeconds: 2400,
      source: 'estimate',
      approximate: true,
    );
  }
}

const _car = GeoPoint(59.3326, 18.0649);

class _Gps implements DriverLocationRepository {
  final fixes = StreamController<DriverLocation>.broadcast();

  DriverLocation at(GeoPoint point) => DriverLocation(
    point: point,
    accuracyMeters: 5,
    measuredAt: DateTime.now(),
  );

  @override
  Future<DriverLocation> getCurrentPosition() async => at(_car);

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      fixes.stream;
}

/// Keeps where the app last put the camera.
class _Map extends PaintedMap {
  _Map(super.picture);

  CameraPosition? camera;

  @override
  Future<void> moveCamera(
    CameraUpdate cameraUpdate, {
    required int mapId,
  }) async {
    if (cameraUpdate case final CameraUpdateNewCameraPosition to) {
      camera = to.cameraPosition;
    }
  }
}

/// Says yes to going online and has nothing else.
final http.Client _server = MockClient.streaming((request, body) async {
  final path = request.url.path;
  if (path.endsWith('/stream')) {
    return http.StreamedResponse(
      StreamController<List<int>>().stream,
      200,
      headers: {'content-type': 'text/event-stream'},
    );
  }
  Object answer(int version) => {
    'driverId': 'd1',
    'onlineStatus': 'online',
    'version': version,
    'accepted': 1,
    'items': <Object?>[],
  };
  final known = [
    '/driver/profile',
    '/driver/location',
    '/driver/availability',
    '/driver/offers',
    '/driver/reservations',
  ].any(path.endsWith);
  return http.StreamedResponse(
    Stream.value(
      utf8.encode(jsonEncode(known ? answer(2) : {'code': 'unavailable'})),
    ),
    known ? 200 : 503,
    headers: {'content-type': 'application/json'},
  );
});

// Far left and low; the drop-off far right: the wide word had no room.
const _pickup = GeoPoint(59.3300, 17.9900);
const _dropoff = GeoPoint(59.3400, 18.6000);
const _road = <GeoPoint>[
  _pickup,
  GeoPoint(59.3460, 18.0700),
  GeoPoint(59.3380, 18.2100),
  GeoPoint(59.3520, 18.3300),
  GeoPoint(59.3490, 18.4700),
  _dropoff,
];

RideOffer _offer({
  String kind = 'exclusive',
  String? road,
  int version = 1,
  int pickupSeconds = 60,
  List<GeoPoint> way = _road,
}) => OfferWire.parse({
  'offerId': 'ofr_1',
  'tripId': 'trp_1',
  'kind': kind,
  'status': 'open',
  'version': version,
  'expiresAt': DateTime.now()
      .toUtc()
      .add(const Duration(seconds: 40))
      .toIso8601String(),
  'fare': {'amountMinor': 52675, 'currency': 'SEK'},
  'driverEarnings': {'amountMinor': 42000, 'currency': 'SEK'},
  'source': 'system',
  'pickup': {
    'address': 'Storgatan 1, Stockholm',
    'lat': way.first.latitude,
    'lng': way.first.longitude,
  },
  'dropoff': {
    'address': 'Hamngatan 2, Stockholm',
    'lat': way.last.latitude,
    'lng': way.last.longitude,
  },
  'categoryId': 'comfort',
  'paymentMethod': 'card',
  'pickupEtaSeconds': pickupSeconds,
  'pickupMeters': 400,
  'tripSeconds': 2400,
  'tripMeters': 40000,
  'routePolyline': ?road,
});

/// The side [marker]'s pill was painted on: its anchor says it.
PillSide _sideOf(
  Marker marker,
  RouteMarkKind kind,
  String value,
) => PillSide.values.firstWhere(
  (side) =>
      (OfferRouteMarks.pinAnchor(kind, value, side) - marker.anchor).distance <
      1e-6,
);

void main() {
  late _Dispatch dispatch;
  late _Routes routes;
  late _Map map;
  late _Gps gps;
  late DriverSessionController session;

  setUp(() {
    OfferRoutes.clear();
    OfferRouteMarks.debugClearCache();
    dispatch = _Dispatch();
    routes = _Routes();
    gps = _Gps();
  });

  /// Lets real time pass too: the camera's flight and the pins' pictures.
  Future<void> live(WidgetTester tester, [int steps = 12]) async {
    for (var i = 0; i < steps; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  Future<void> online(
    WidgetTester tester, {
    Size size = const Size(402, 874),
    String language = 'fr',
  }) async {
    session = DriverSessionController();
    addTearDown(session.dispose);
    // A live build: an offer comes up when it is sent, no demo trips.
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final origin = Uri.parse('https://api.example.test');
    LiveDriverServices.instance = LiveDriverServices(
      client: _server,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: _server, baseUri: origin, tokens: tokens),
      location: gps,
      locationEvery: const Duration(hours: 1),
    )..attach(session);
    addTearDown(() => LiveDriverServices.instance = null);
    await pumpTop(
      tester,
      size: size,
      top: size.width > 390 ? 62 : 20,
      bottom: size.width > 390 ? 34 : 0,
      language: language,
      map: (picture) => map = _Map(picture),
      home: Builder(
        builder: (context) => DriverHome(
          sessionController: session,
          dispatchRepository: dispatch,
          routeRepository: routes,
          locationRepository: gps,
        ),
      ),
    );
    RouteMarkPins.debugFontFamily = 'Roboto';
    addTearDown(() => RouteMarkPins.debugFontFamily = null);
    await tester.tap(find.byType(HomeGoButton));
    await live(tester, 24);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
    unawaited(LiveDriverServices.instance!.dispose());
    await tester.pump(const Duration(seconds: 30));
  }

  CustomGoogleMap shown(WidgetTester tester) =>
      tester.widget<CustomGoogleMap>(find.byType(CustomGoogleMap));
  Iterable<Polyline> lines(WidgetTester tester) => shown(
    tester,
  ).polylines!.where((l) => l.polylineId.value.startsWith('direct_offer'));
  Marker marker(WidgetTester tester, String id) =>
      shown(tester).markers!.firstWhere((m) => m.markerId.value == id);

  /// Where [id]'s picture stands on the screen, with the map's own camera
  /// and padding.
  Offset onScreen(WidgetTester tester, LatLng point) {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final camera = map.camera!;
    return routeFitProject(
      RouteCameraFit(
        GeoPoint(camera.target.latitude, camera.target.longitude),
        camera.zoom,
      ),
      shown(tester).livePadding!.value.deflateRect(Offset.zero & size).center,
      GeoPoint(point.latitude, point.longitude),
    );
  }

  Rect place(WidgetTester tester, String id, RouteMarkKind kind, String value) {
    final at = onScreen(tester, marker(tester, id).position);
    final side = _sideOf(marker(tester, id), kind, value);
    final picture = OfferRouteMarks.pinSize(kind, value, side);
    final anchor = OfferRouteMarks.pinAnchor(kind, value, side);
    return Rect.fromLTWH(
      at.dx - picture.width * anchor.dx,
      at.dy - picture.height * anchor.dy,
      picture.width,
      picture.height,
    );
  }

  void whole(WidgetTester tester) {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final padding = shown(tester).livePadding!.value;
    for (final pin in [
      place(tester, 'radar_pickup', RouteMarkKind.pickup, '1 min'),
      place(tester, 'radar_dropoff', RouteMarkKind.dropoff, '40 min'),
    ]) {
      expect(pin.left, greaterThanOrEqualTo(8), reason: '$pin');
      expect(pin.right, lessThanOrEqualTo(size.width - 8), reason: '$pin');
      expect(pin.top, greaterThanOrEqualTo(40), reason: '$pin');
      expect(
        pin.bottom,
        lessThanOrEqualTo(size.height - padding.bottom + 20),
        reason: '$pin',
      );
    }
  }

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(402, 874),
    String language = 'fr',
  }) async {
    await online(tester, size: size, language: language);
  }

  /// The pills stand free: off the line, the other mark and each other.
  void free(WidgetTester tester) {
    final line = lines(tester).singleWhere(OfferRouteLine.isCore).points;
    final pills = [
      for (final (id, kind, value) in [
        ('radar_pickup', RouteMarkKind.pickup, '1 min'),
        ('radar_dropoff', RouteMarkKind.dropoff, '40 min'),
      ])
        OfferRouteMarks.pillAt(
          kind,
          value,
          _sideOf(marker(tester, id), kind, value),
        ).shift(onScreen(tester, marker(tester, id).position)),
    ];
    for (final pill in pills) {
      for (var i = 1; i < line.length; i++) {
        expect(
          OfferPillPlaces.lengthInside(
            // The line with its white edge is 9 wide.
            pill.inflate(4),
            onScreen(tester, line[i - 1]),
            onScreen(tester, line[i]),
          ),
          0,
          reason: '$pill, piece $i',
        );
      }
    }
    expect(pills[0].overlaps(pills[1]), isFalse);
  }

  for (final (to, side, north, east) in const [
    ('right', PillSide.left, .0, 1.0),
    ('left', PillSide.right, .0, -1.0),
    ('up', PillSide.right, 1.0, .0),
    ('down', PillSide.right, -1.0, .0),
  ]) {
    for (final kind in ['exclusive', 'radar']) {
      testWidgets('$kind: the road goes $to: both pills stand free', (
        tester,
      ) async {
        final way = [
          for (final (along, aside) in const [
            (.0, .0),
            (.03, .001),
            (.07, -.002),
            (.12, .001),
            (.16, .0),
          ])
            GeoPoint(
              59.33 + (north * along + east.abs() * aside) / 2,
              18.06 + east * along + north.abs() * aside,
            ),
        ];
        await start(tester);
        dispatch.send([
          _offer(kind: kind, road: encodePolyline(way), way: way),
        ]);
        await live(tester, 30);
        whole(tester);
        free(tester);
        expect(
          _sideOf(
            marker(tester, 'radar_pickup'),
            RouteMarkKind.pickup,
            '1 min',
          ),
          side,
        );
        await closeApp(tester);
      });
    }
  }

  for (final kind in ['exclusive', 'radar']) {
    testWidgets("$kind: the offer's own road, at once, no route call", (
      tester,
    ) async {
      await start(tester);
      dispatch.send([_offer(kind: kind, road: encodePolyline(_road))]);
      await live(tester, 30);
      final line = lines(tester).singleWhere(OfferRouteLine.isCore);
      expect(line.points, hasLength(_road.length));
      expect(line.color, const Color(0xFF22262B));
      final edge = lines(tester).singleWhere(OfferRouteLine.isEdge);
      expect(edge.color, const Color(0xFFFFFFFF));
      expect(edge.width, greaterThan(line.width));
      expect(edge.zIndex, lessThan(line.zIndex));
      expect(routes.calls, 0);
      whole(tester);
      free(tester);
      // The words are for the screen reader only.
      expect(
        marker(tester, 'radar_pickup').infoWindow.title,
        'Lieu de prise en charge 1 min',
      );
      await closeApp(tester);
    });

    testWidgets('$kind: no road from the offer and an empty answer: no line, '
        'no crash; the road of a newer offer comes with its motion', (
      tester,
    ) async {
      await start(tester);
      dispatch.send([_offer(kind: kind)]);
      await live(tester, 30);
      expect(routes.calls, 1);
      expect(lines(tester), isEmpty);
      expect(marker(tester, 'radar_pickup').position.latitude, 59.33);
      whole(tester);

      dispatch.send([
        _offer(kind: kind, road: encodePolyline(_road), version: 2),
      ]);
      await live(tester, 6);
      expect(lines(tester).where(OfferRouteLine.isCore), hasLength(1));
      expect(routes.calls, 1);
      var moving = false;
      for (var i = 0; i < 12 && !moving; i++) {
        await live(tester, 2);
        moving = shown(tester).polylines!.any(OfferRouteLine.isBand);
      }
      expect(moving, isTrue);
      whole(tester);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    // Before its camera left, and with the camera on its way.
    for (final away in kind == 'radar' ? [2, 6] : [8, 12]) {
      testWidgets('$kind: the app goes to the back while the offer comes, and '
          'to the front again: the pills are whole $away', (tester) async {
        await start(tester);
        dispatch.send([_offer(kind: kind)]);
        await live(tester, away);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await live(tester, 10);
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        gps.fixes.add(gps.at(_car));
        await live(tester, 25);
        whole(tester);
        await closeApp(tester);
      });
    }
  }

  for (final (language, size) in const [
    ('en', Size(393, 852)),
    ('fr', Size(393, 852)),
    ('en', Size(320, 568)),
    ('fr', Size(320, 568)),
  ]) {
    testWidgets('line, marks and pills fit: $language ${size.width.toInt()}', (
      tester,
    ) async {
      await start(tester, size: size, language: language);
      dispatch.send([_offer(road: encodePolyline(_road))]);
      await live(tester, 30);
      whole(tester);
      free(tester);
      await _shot(
        tester,
        'offer-map-$language-${size.width.toInt()}',
        shown(tester),
        map.camera!,
      );
      await closeApp(tester);
    });
  }
}

/// A picture of the screen (local use), with the map's own line and marks
/// painted where its camera and padding put them.
Future<void> _shot(
  WidgetTester tester,
  String name,
  CustomGoogleMap map,
  CameraPosition camera,
) async {
  if (topShots.isEmpty) return;
  final screen = tester.view.physicalSize / 3;
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot')),
  );
  Offset at(LatLng point) => routeFitProject(
    RouteCameraFit(
      GeoPoint(camera.target.latitude, camera.target.longitude),
      camera.zoom,
    ),
    map.livePadding!.value.deflateRect(Offset.zero & screen).center,
    GeoPoint(point.latitude, point.longitude),
  );
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawImage(await box.toImage(pixelRatio: 3), Offset.zero, Paint())
      ..scale(3);
    final lines = map.polylines!.toList()
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));
    for (final line in lines) {
      canvas.drawPath(
        Path()..addPolygon(line.points.map(at).toList(), false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = line.width.toDouble()
          ..color = line.color,
      );
    }
    for (final (id, kind, value) in [
      ('radar_pickup', RouteMarkKind.pickup, '1 min'),
      ('radar_dropoff', RouteMarkKind.dropoff, '40 min'),
    ]) {
      final marker = map.markers!.firstWhere((m) => m.markerId.value == id);
      final side = _sideOf(marker, kind, value);
      final size = OfferRouteMarks.pinSize(kind, value, side);
      final corner =
          at(marker.position) -
          Offset(size.width * marker.anchor.dx, size.height * marker.anchor.dy);
      canvas
        ..save()
        ..translate(corner.dx, corner.dy);
      OfferRouteMarks.paintPin(canvas, kind, value, side);
      canvas.restore();
    }
    final image = await recorder.endRecording().toImage(
      (screen.width * 3).round(),
      (screen.height * 3).round(),
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
