// The real ride screen for the tests of the ride sheet (decision 319).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/next_trips_switch.dart';
import 'package:movera/core/live/offline_after_trips.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../widget/home_top_harness.dart';

/// Where the pictures go, and the letters of the drawings (local use).
const rideShots = String.fromEnvironment('RIDE_SHOTS');
const rideFonts = String.fromEnvironment('RIDE_FONTS');

Finder byKey(String key) => find.byKey(ValueKey<String>(key));

/// A car the test moves.
class RideCar implements DriverLocationRepository {
  RideCar(this.at);

  GeoPoint at;
  final _moves = ValueNotifier<int>(0);

  DriverLocation get fix => DriverLocation(
    point: at,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
    speedMetersPerSecond: 8,
  );

  @override
  Future<DriverLocation> getCurrentPosition() async => fix;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      Stream.multi((out) {
        void send() => out.add(fix);
        send();
        _moves.addListener(send);
        out.onCancel = () => _moves.removeListener(send);
      });

  void drive(GeoPoint to) {
    at = to;
    _moves.value++;
  }
}

class _Road implements RouteRepository {
  const _Road();

  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async => RoadRoute(
    points: [
      origin,
      GeoPoint(origin.latitude, destination.longitude),
      destination,
    ],
    distanceMeters: 2400,
    durationSeconds: 350,
    instructions: const [],
  );
}

const carStart = GeoPoint(59.3293, 18.0686);
const pickupPoint = LatLng(59.3400, 18.0686);
const stopPoint = LatLng(59.3450, 18.0686);
const dropPoint = LatLng(59.3500, 18.0686);

AcceptRide sheetRide({
  ActiveRideStage stage = ActiveRideStage.headingToPickup,
  RideCar? car,
  int stops = 0,
  int stopIndex = 0,
  bool stopWait = false,
  bool cash = false,
  String name = 'Anna',
  String? guest,
  double? rating,
  String? bookedTime,
  bool restored = false,
  bool? justAccepted,
  int waited = 134,
  DriverRealtime? realtime,
  DriverSessionController? session,
  WaybillRepository? waybills,
}) {
  final back = restored || stopWait || stopIndex > 0;
  return AcceptRide(
    tripId: 't1',
    initialStage: stage,
    riderName: name,
    guestName: guest,
    riderRating: rating,
    initialWaitSeconds: waited,
    bookedTime: bookedTime,
    paidByCash: cash,
    cashToCollect: cash ? '244,00 kr' : null,
    fare: '183,00 kr',
    locationRepository: car ?? RideCar(carStart),
    routeRepository: const _Road(),
    activeRideRepository: MemoryActiveRideRepository(),
    waybillRepository: waybills,
    sessionController: session,
    realtime: realtime,
    justAccepted: justAccepted,
    pickupAddress: 'Klockarvägen 37, 151 62 Södertälje, Sweden',
    pickupPosition: pickupPoint,
    dropoffAddress: 'Centralvägen 4, 151 73 Södertälje, Sweden',
    dropoffPosition: dropPoint,
    stopAddresses: [
      for (var i = 0; i < stops; i++)
        'Storgatan ${12 + i}, 151 72 Södertälje, Sweden',
    ],
    stopPositions: [
      for (var i = 0; i < stops; i++)
        LatLng(stopPoint.latitude + i * .002, stopPoint.longitude),
    ],
    restoredSnapshot: back
        ? PersistedActiveRide(
            tripId: 't1',
            stage: stage,
            stopIndex: stopIndex,
            paidStopWait: stopWait,
          )
        : null,
  );
}

/// The messages and the driver's switches of a live build, answered here.
class RideServer {
  RideServer({Map<String, String>? extraReply}) {
    final contract =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    replies = [
      if (extraReply != null)
        {
          'id': extraReply['id'],
          'text': {'en': extraReply['en']},
        },
      ...contract['configDefaults']['chat']['quickReplies']['driver'] as List,
    ];
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final client = MockClient(_answer);
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.invalid'),
      tokens: tokens,
    );
    services = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.invalid'),
      tokens: tokens,
      api: api,
      location: RideCar(carStart),
    );
    LiveDriverServices.instance = services;
  }

  late final List<Object?> replies;
  late final LiveDriverServices services;
  final List<http.Request> requests = [];
  bool refuse = false;

  Iterable<Map<String, dynamic>> sentTo(String path) => requests
      .where((r) => r.method == 'POST' && r.url.path == '/api/v1$path')
      .map((r) => jsonDecode(r.body) as Map<String, dynamic>);

  Future<http.Response> _answer(http.Request request) async {
    requests.add(request);
    http.Response json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    final path = request.url.path;
    if (path.endsWith('/messages/options')) {
      return json(200, {
        'quickReplies': replies,
        'quickRepliesOn': true,
        'sound': false,
        'sheetAutoOpen': 'new_message',
      });
    }
    if (refuse) {
      return json(500, {'code': 'internal', 'message': 'No.'});
    }
    if (path.endsWith('/messages') && request.method == 'POST') {
      return json(201, {
        'messageId': 's${requests.length}',
        'tripId': 't1',
        'from': 'driver',
        'text': 'ok',
        'at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    if (path.endsWith('/trips/t1/call')) {
      return json(200, {
        'tripId': 't1',
        'mode': 'in_app',
        'callId': 'cll_1',
        'ice': {'servers': <Object>[], 'ttlSeconds': 900},
        'ringSeconds': 30,
        'maxCallMin': 15,
        'expiresAt': '2026-12-25T12:15:00Z',
      });
    }
    if (path.endsWith('/live-location')) {
      return json(200, {'sendEverySeconds': 8});
    }
    if (path.endsWith('/driver/next-trips')) {
      final on = (jsonDecode(request.body) as Map)['on'] == true;
      return json(200, {
        'onlineStatus': 'on_trip',
        'nextTripsOff': !on,
        'offlineAfterTrip': !on,
        'version': 2,
      });
    }
    return json(404, {'code': 'not_found', 'message': 'No.'});
  }

  void riderWrites(String text) => services.chat.receive(
    't1',
    RealtimeMessage(
      messageId: 'r${text.hashCode}',
      from: 'rider',
      text: text,
      at: DateTime.now().toUtc(),
    ),
  );

  bool _closed = false;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    LiveDriverServices.instance = null;
    OfflineAfterTrips.pending.value = false;
    NextTripsSwitch.off.value = false;
    await services.dispose();
  }
}

/// What the phone vibrated, in order.
List<String> watchVibration(WidgetTester tester) {
  final felt = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        felt.add('${call.arguments}'.split('.').last);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return felt;
}

Future<DriverSessionController> pumpSheet(
  WidgetTester tester,
  AcceptRide Function(DriverSessionController session) ride, {
  Size size = const Size(402, 874),
  double top = 62,
  double bottom = 34,
  double text = 1,
  String language = 'en',
  bool offers = false,
  bool stillMotion = false,
  TextDirection direction = TextDirection.ltr,
}) async {
  DriverOfferRules.current = DriverOfferRules(exclusiveWhileDriving: offers);
  addTearDown(() => DriverOfferRules.current = const DriverOfferRules());
  final before = DriverRuntimeConfig.current;
  DriverRuntimeConfig.current = const DriverRuntimeConfig(
    simulatedArrival: false,
    externalRouting: true,
    skipAccountActivation: true,
    liveMapTicker: false,
    reservationPopup: false,
    islandHint: false,
    radarSound: false,
  );
  addTearDown(() => DriverRuntimeConfig.current = before);
  WaybillStore.reset();
  addTearDown(WaybillStore.reset);
  if (stillMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final session = DriverSessionController();
  addTearDown(session.dispose);
  session.setOnline(true);
  await pumpTop(
    tester,
    home: Directionality(textDirection: direction, child: ride(session)),
    size: size,
    top: top,
    bottom: bottom,
    text: text,
    language: language,
    settle: 2,
  );
  if (rideFonts.isNotEmpty) await _letters(tester);
  return session;
}

Future<void> _letters(WidgetTester tester) => tester.runAsync(() async {
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('$rideFonts/Inter-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
});

SlidingUpPanel sheetPanel(WidgetTester tester) =>
    tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel).last);

double sheetAt(WidgetTester tester) =>
    sheetPanel(tester).controller!.panelPosition;

double sheetTop(WidgetTester tester) =>
    tester.getTopLeft(byKey('active-ride-panel')).dy;

/// Opens the sheet with a touch on its head.
Future<void> openSheet(WidgetTester tester) async {
  if (sheetAt(tester) > .1) return;
  await tester.tap(byKey('ride-sheet-head'));
  await topFrames(tester, 12);
}

/// Pulls it higher, to the waybill.
Future<void> pullSheet(WidgetTester tester) async {
  await openSheet(tester);
  sheetPanel(tester).controller!.open();
  await topFrames(tester, 8);
}

/// Keeps a finger on [button] for [time].
Future<void> holdFor(
  WidgetTester tester,
  Finder button, [
  Duration time = const Duration(milliseconds: 1800),
]) async {
  final finger = await tester.startGesture(tester.getCenter(button));
  for (var t = Duration.zero; t < time; t += const Duration(milliseconds: 50)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await finger.up();
  await tester.pump();
}

Future<void> shoot(WidgetTester tester, String name) async {
  if (rideShots.isEmpty) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      if ((e.widget as Image).image case final AssetImage image) {
        await precacheImage(image, e);
      }
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final shot = tester.renderObject<RenderRepaintBoundary>(byKey('shot'));
    final image = await shot.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$rideShots/$name.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

/// For the pictures: real shadows.
void useShadows() {
  debugDisableShadows = false;
}
