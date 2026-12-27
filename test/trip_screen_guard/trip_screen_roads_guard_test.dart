import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show GoogleMapsFlutterPlatform;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_location_share.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../../integration_test/staging/trip_steps.dart';
import '../movera_credit/_credit_harness.dart';

/// T21 / Fable D-3 (owner 27 Dec, "permanent solution"): every road to the
/// trip screen draws the SAME picture.
///
/// Roads: a trip just taken (live), the saved trip opened again after a
/// restart (reopen), and the next or queued trip opened after the last one
/// (next: the app opens a queued trip that way; AcceptRide.fromQueuedWaybill
/// has no caller in lib/).
/// Stages: heading to the pickup, arrived (waiting for the rider), on trip.
/// Live location: no live services (none), the zone says no (409), and the
/// server answers late (late: before and after its answer).
///
/// For each stage, case and sheet face the roads must draw the same image,
/// pixel for pixel; a road that draws another look is red. The pictures of
/// the "none" case are also stored (goldens/), one per stage and face: they
/// need the owner's yes (Fable plan, step 4).

const _size = Size(402, 874);

/// The trip, the same on every road.
PersistedActiveRide _ride(ActiveRideStage stage) => PersistedActiveRide(
  tripId: 'live-trip',
  stage: stage,
  waitSeconds: stage == ActiveRideStage.headingToPickup ? null : 0,
  riderName: 'Angelica',
  fare: '83,26 kr',
  category: 'Movera',
  matchedVia: WaybillRecord.moveraRadarSource,
  pickupAddress: 'Odlarvägen 22, Enhörna',
  pickupArea: 'Enhörna',
  dropoffAddress: 'T-Centralen, Stockholm',
  pickupLat: 59.3279,
  pickupLng: 18.0615,
  dropoffLat: 59.3326,
  dropoffLng: 18.0649,
);

enum _Road { live, reopen, next }

enum _Live { none, off, late }

const _stages = {
  'heading': ActiveRideStage.headingToPickup,
  'arrived': ActiveRideStage.waitingForRider,
  'on-trip': ActiveRideStage.onTrip,
};

const _wireStatus = {
  ActiveRideStage.headingToPickup: 'driver_to_pickup',
  ActiveRideStage.waitingForRider: 'arrived',
  ActiveRideStage.onTrip: 'in_trip',
};

Future<void> _fonts() async {
  for (final (family, dir, weights) in const [
    ('Inter', 'inter/Inter', [400, 500, 600]),
    ('Urbanist', 'urbanist/Urbanist', [500, 600, 800]),
  ]) {
    final loader = FontLoader(family);
    for (final weight in weights) {
      final file = File('assets/fonts/$dir-$weight.ttf');
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }
}

/// A dispatch with no offers: on trip the sample dispatch would raise a
/// next-trip offer over the sheet at its own time, which is not the road.
class _QuietDispatch implements DispatchRepository {
  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => const Stream<List<RideOffer>>.empty();

  @override
  Stream<List<RideOffer>> watchNextTripOffers() =>
      const Stream<List<RideOffer>>.empty();

  @override
  Future<ClaimResult> claimOffer(String offerId) async =>
      const ClaimResult.unavailable();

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
}

/// The server of the live-location cases.
class _Server {
  _Server(this.stage, this.live) {
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/events')) return http.Response('', 503);
      if (request.method == 'GET' && path == '/api/v1/trips/live-trip') {
        return _json(200, trip);
      }
      if (request.method == 'PUT' &&
          path == '/api/v1/trips/live-trip/live-location') {
        if (live == _Live.off) {
          return _json(409, {
            'code': 'conflict',
            'message': 'off',
            'reason': 'live_location_off',
          });
        }
        await answer.future;
        return _json(200, {'sharing': false, 'sendEverySeconds': 8});
      }
      return _json(404, {'code': 'not_found', 'message': 'No.'});
    });
    services = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
      ),
      location: NoGps(),
    );
    LiveDriverServices.instance = services;
    services.trips.observe(trip);
  }

  final ActiveRideStage stage;
  final _Live live;
  final answer = Completer<void>();
  late final LiveDriverServices services;

  Map<String, dynamic> get trip => {
    'tripId': 'live-trip',
    'status': _wireStatus[stage],
    'version': 3,
    'paymentMethod': 'card',
  };

  static http.Response _json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<void> dispose() async {
    if (!answer.isCompleted) answer.complete();
    LiveDriverServices.instance = null;
    await services.dispose();
  }
}

void main() {
  setUpAll(_fonts);
  final before = DriverRuntimeConfig.current;
  setUp(() {
    // Without a live server, the trip makes up a sample next trip on its
    // own (admin "Exclusive while driving"); it rises over the sheet at its
    // own time and is not the road, so it is off here.
    DriverOfferRules.current = const DriverOfferRules(
      exclusiveWhileDriving: false,
    );
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    LiveLocationHub.clear();
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      liveMapTicker: false,
    );
  });
  tearDown(() {
    DriverOfferRules.current = const DriverOfferRules();
    DriverRuntimeConfig.current = before;
    LiveDriverServices.instance = null;
  });

  const shot = ValueKey<String>('trip-road-shot');

  /// The trip screen of [road] at [stage], built the way the app builds it.
  Future<Widget> screen(
    _Road road,
    ActiveRideStage stage,
    DriverRealtime realtime,
  ) async {
    final repo = MemoryActiveRideRepository();
    final ride = _ride(stage);
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    final waybills = InMemoryWaybillRepository.instance;
    switch (road) {
      case _Road.live:
        return tripScreenFor(
          ride,
          start: TripScreenStart.accepted,
          locationRepository: NoGps(),
          activeRideRepository: repo,
          waybillRepository: waybills,
          sessionController: session,
          dispatchRepository: _QuietDispatch(),
          realtime: realtime,
        );
      case _Road.reopen:
      case _Road.next:
        await repo.save(ride);
        return tripScreenFor(
          ride,
          start: TripScreenStart.saved,
          justAccepted: road == _Road.next,
          locationRepository: NoGps(),
          activeRideRepository: repo,
          waybillRepository: waybills,
          sessionController: session,
          dispatchRepository: _QuietDispatch(),
          realtime: realtime,
        );
    }
  }

  /// TRIP_ROAD_SHOTS=<dir>: also writes each picture there (to look).
  final dump = Platform.environment['TRIP_ROAD_SHOTS'];

  Future<Uint8List> pixels(WidgetTester tester, [String? name]) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(shot),
    );
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      if (dump != null && name != null) {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dump/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      }
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  /// Opens [road] and takes one picture per face (and, for "late", before
  /// and after the server's answer).
  Future<Map<String, Uint8List>> pictures(
    WidgetTester tester,
    _Road road,
    ActiveRideStage stage,
    _Live live, {
    String? golden,
  }) async {
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Still pictures: what turns (the radar beam) stands still with
    // reduced motion, so two roads can be compared pixel for pixel.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final server = live == _Live.none ? null : _Server(stage, live);
    final realtime = MemoryDriverRealtime();
    final page = await screen(road, stage, realtime);
    // The waiting clock follows the phone's real clock, not the road: the
    // grey strip under the black top (the clock or who is waited for, turn
    // about) and the clock in the sheet's head. Both are covered by a flat
    // box in every picture.
    final cover = ValueNotifier<List<Rect>>(const []);
    addTearDown(cover.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: Stack(
          textDirection: TextDirection.ltr,
          children: [
            ScreenUtilInit(
              designSize: const Size(375, 812),
              builder: (_, _) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ThemeData(fontFamily: 'Inter'),
                home: page,
              ),
            ),
            ValueListenableBuilder<List<Rect>>(
              valueListenable: cover,
              builder: (_, rects, _) => Stack(
                textDirection: TextDirection.ltr,
                children: [
                  for (final rect in rects)
                    Positioned.fromRect(
                      rect: rect,
                      child: const ColoredBox(color: Color(0xFF8A8A8A)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await CreditHarness.frames(tester, 40);
    final out = <String, Uint8List>{};
    Future<void> take(String moment) async {
      for (final face in ['compact', 'middle']) {
        cover.value = const [];
        await openTripFace(tester, face);
        await CreditHarness.frames(tester, 20);
        cover.value = [
          for (final key in const ['ride-top-grey', 'ride-sheet-time'])
            for (final element in find.byKey(ValueKey<String>(key)).evaluate())
              tester.getRect(find.byElementPredicate((e) => e == element)),
        ];
        await tester.pump();
        out['$moment-$face'] = await pixels(
          tester,
          '${golden ?? ''}${stage.name}-${live.name}-${road.name}-$moment-$face',
        );
        expect(tripSheetFace(), face, reason: '$road $moment');
        if (golden != null && moment == 'open') {
          await expectLater(
            find.byKey(shot),
            matchesGoldenFile('goldens/$golden-$face.png'),
          );
        }
      }
    }

    // The Share my location switch (built even where the sheet does not
    // show it): only once the zone said yes, and only before the pickup.
    final switchRow = find.byKey(
      const ValueKey<String>('driver-share-location-switch'),
      skipOffstage: false,
    );
    await take('open');
    expect(switchRow, findsNothing, reason: '$road ${live.name}: open');
    if (live == _Live.late) {
      server!.answer.complete();
      await CreditHarness.frames(tester, 20);
      await take('answered');
      expect(
        switchRow,
        stage == ActiveRideStage.onTrip ? findsNothing : findsOneWidget,
        reason: '$road: after the late answer',
      );
    }
    expect(tester.takeException(), isNull, reason: '$road');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    realtime.dispose();
    await server?.dispose();
    return out;
  }

  for (final MapEntry(key: name, value: stage) in _stages.entries) {
    const roads = _Road.values;
    for (final live in _Live.values) {
      testWidgets('$name, live location ${live.name}: '
          '${roads.map((r) => r.name).join(', ')} draw one picture', (
        tester,
      ) async {
        // Pictures and icons load on the first screen of a test; one
        // screen first, not compared, so every road finds them loaded.
        await pictures(tester, _Road.reopen, stage, live);
        final first = await pictures(
          tester,
          roads.first,
          stage,
          live,
          golden: live == _Live.none ? name : null,
        );
        for (final road in roads.skip(1)) {
          final other = await pictures(tester, road, stage, live);
          expect(other.keys, first.keys, reason: road.name);
          for (final moment in first.keys) {
            expect(
              other[moment],
              first[moment],
              reason:
                  '${road.name} draws another picture than '
                  '${roads.first.name} at $name, $moment (live location '
                  '${live.name})',
            );
          }
        }
      });
    }
  }
}
