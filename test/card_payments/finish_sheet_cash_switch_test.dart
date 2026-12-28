import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_active_trip.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';

/// Contract v0.18.223 `cardPayments.switchMethod`: in the finish step, a
/// ride paid in the car NOW (the server's newest trip data) with no cash
/// confirmed always goes to the cash collect step, never to a `complete`
/// without `cashCollected`. Covers the two sheets the finish can ask
/// first, "far from the drop-off" (RideCheck) and "Finish so soon?", when
/// a wallet → cash switch arrives while the sheet is open.
///
/// The REAL flow: the server's trip read by LiveActiveTrip, opened with
/// AcceptRide.fromPersisted, driven with the trip's own slide, sheets and
/// buttons against a mocked server.
void main() {
  const dropoff = GeoPoint(59.3380, 18.0700);
  late LiveDriverServices live;
  late ApiClient api;
  late List<http.Request> requests;
  late String method;
  late int cashMinor;
  late int version;
  late String status;
  late DriverRuntimeConfig previousConfig;
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  http.Response json(int code, Object body) => http.Response(
    jsonEncode(body),
    code,
    headers: {'content-type': 'application/json'},
  );
  Map<String, dynamic> trip() => {
    'tripId': 'pay-trip',
    'status': status,
    'version': version,
    'paymentMethod': method,
    'paymentStatus': 'pending',
    'categoryId': 'economy',
    'rider': {'firstName': 'Sara', 'rating': 4.9},
    'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Sergels torg'},
    'dropoff': {
      'lat': dropoff.latitude,
      'lng': dropoff.longitude,
      'address': 'Odengatan 1',
    },
    'fare': money(25000),
    'driverTotal': money(20000),
    'driverEarnings': money(20000),
    'cashToCollect': money(cashMinor),
  };
  List<Map> completeBodies() => [
    for (final r in requests.where((r) => r.url.path.endsWith('/complete')))
      jsonDecode(r.body) as Map,
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    InMemoryWaybillRepository.instance.reset();
    previousConfig = DriverRuntimeConfig.current;
    // Real GPS (no simulated arrival), so the finish can be "far".
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: false,
      externalRouting: false,
      skipAccountActivation: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
    );
    requests = [];
    version = 8;
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add(request);
      if (path.endsWith('/events')) return http.Response('', 503);
      if (request.method == 'GET' && path == '/api/v1/driver/profile') {
        return json(200, {
          'driverId': 'drv_1',
          'accountStatus': 'active',
          'version': 4,
          'firstName': 'Test',
          'lastName': 'Driver',
          'activeTripId': 'pay-trip',
        });
      }
      if (request.method == 'GET' && path == '/api/v1/trips/pay-trip') {
        return json(200, trip());
      }
      if (request.method == 'GET' &&
          path == '/api/v1/driver/trips/pay-trip/complete-preview') {
        return json(200, {
          'previewId': 'cpv_$version',
          'tripId': 'pay-trip',
          'total': money(25000),
          'cashDue': money(cashMinor),
          'driverEarnings': money(20000),
          'driverTotal': money(20000),
          'earlyEnd': false,
          'fareLines': const [],
        });
      }
      if (request.method == 'POST' && path == '/api/v1/trips/pay-trip/board') {
        status = 'rider_onboard';
        version += 1;
        return json(200, trip());
      }
      if (request.method == 'POST' && path == '/api/v1/trips/pay-trip/start') {
        status = 'in_trip';
        version += 1;
        return json(200, trip());
      }
      if (request.method == 'POST' &&
          path == '/api/v1/trips/pay-trip/complete') {
        status = 'completed';
        version += 1;
        return json(200, {...trip(), 'paymentStatus': 'captured'});
      }
      return json(404, {'code': 'not_found', 'message': 'No.'});
    });
    api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    );
    live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: api,
      location: _Gps(dropoff),
    );
    LiveDriverServices.instance = live;
  });
  tearDown(() async {
    LiveDriverServices.instance = null;
    DriverRuntimeConfig.current = previousConfig;
    DriverAppTexts.reset();
    await live.dispose();
  });

  Future<void> frames(WidgetTester tester, [int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> middle(WidgetTester tester) async {
    tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await frames(tester, 16);
  }

  Future<void> open(
    WidgetTester tester,
    ApiDriverRealtime rt,
    DriverLocationRepository gps,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    final found = await tester.runAsync(() => LiveActiveTrip(api: api).fetch());
    expect(found, isNotNull);
    live.trips.observe(found!.projection);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: AcceptRide.fromPersisted(
            found.ride,
            locationRepository: gps,
            activeRideRepository: MemoryActiveRideRepository(),
            sessionController: session,
            waybillRepository: InMemoryWaybillRepository.instance,
            realtime: rt,
          ),
        ),
      ),
    );
    await frames(tester, 20);
    await middle(tester);
  }

  // The rider switches the wallet ride to pay in the car.
  void pushCashSwitch(ApiDriverRealtime rt) {
    method = 'cash';
    cashMinor = 12000;
    version += 1;
    rt.ingest({
      'eventId': 'pay-$version',
      'tripId': 'pay-trip',
      'sequence': version,
      'version': version,
      'kind': 'payment_updated',
      'occurredAt': '2026-12-15T10:00:00Z',
      'serverTime': '2026-12-15T10:00:00Z',
      'projection': trip(),
    });
  }

  Future<void> slide(WidgetTester tester) async {
    final action = find.byKey(
      const ValueKey<String>('active-ride-primary-action'),
    );
    await tester.ensureVisible(action);
    await holdRideButton(tester, action);
    await frames(tester, 30);
  }

  Future<void> tapCompleteOnSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    for (
      var i = 0;
      i < 80 && find.byType(DriverRideCompleted).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    await tester.pump(const Duration(milliseconds: 1200));
  }

  Future<void> close(WidgetTester tester, ApiDriverRealtime rt) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    rt.dispose();
  }

  final sheet = find.byKey(const ValueKey<String>('cash-collect-sheet'));
  final cashCase = find.byKey(const ValueKey<String>('cash-collect-case'));
  final serverCash = const Money(minorUnits: 12000, currency: 'SEK').formatted;

  // The driver confirmed the sheet: the collect step, nothing completed;
  // its finish sends the server's cash.
  Future<void> expectCollectStepThenCashFinish(
    WidgetTester tester,
    ApiDriverRealtime rt,
  ) async {
    expect(completeBodies(), isEmpty);
    expect(find.byType(DriverRideCompleted), findsNothing);
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: cashCase, matching: find.text(serverCash)),
      findsOneWidget,
    );
    expect(find.text(tr.paidByCardCollectNothing), findsNothing);

    await tapCompleteOnSheet(tester);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    final bodies = completeBodies();
    expect(bodies, hasLength(1));
    expect(bodies.single['cashCollected'], money(12000));
    await close(tester, rt);
  }

  testWidgets('F: wallet → cash while the "far from the drop-off" sheet is '
      'open: the driver confirms it → the cash collect step with the '
      'server\'s amount, never a complete without cashCollected', (
    tester,
  ) async {
    method = 'wallet';
    cashMinor = 0;
    status = 'in_trip';
    final rt = live.realtime() as ApiDriverRealtime;
    // 5.2 km north of the drop-off (the zone's number is 5 km).
    await open(
      tester,
      rt,
      _Gps(GeoPoint(dropoff.latitude + 5200 / 111195, dropoff.longitude)),
    );

    await slide(tester);
    final farCard = find.byKey(const ValueKey('ride-check-card'));
    expect(farCard, findsOneWidget);
    expect(find.byType(DriverRideCompleted), findsNothing);

    pushCashSwitch(rt);
    await frames(tester, 6);
    expect(farCard, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ride-check-ok')));
    await frames(tester, 40);
    await expectCollectStepThenCashFinish(tester, rt);
  });

  testWidgets('F: wallet → cash while the "Finish so soon?" sheet is open: '
      'the driver confirms it → the cash collect step with the server\'s '
      'amount, never a complete without cashCollected', (tester) async {
    method = 'wallet';
    cashMinor = 0;
    status = 'arrived';
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt, _Gps(dropoff));

    // Start the ride, then finish it at once.
    await slide(tester);
    expect(status, 'in_trip');
    await middle(tester);
    await slide(tester);
    final soon = find.byKey(const ValueKey<String>('short-trip-finish-sheet'));
    expect(soon, findsOneWidget);

    pushCashSwitch(rt);
    await frames(tester, 6);
    expect(soon, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('finish-soon-finish')));
    await frames(tester, 40);
    await expectCollectStepThenCashFinish(tester, rt);
  });
}

class _Gps implements DriverLocationRepository {
  _Gps(this.point);
  final GeoPoint point;
  final _fixes = StreamController<DriverLocation>.broadcast();

  DriverLocation get _fix => DriverLocation(
    point: point,
    measuredAt: DateTime.now(),
    accuracyMeters: 5,
  );

  @override
  Future<DriverLocation> getCurrentPosition() async => _fix;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      _fixes.stream;
}
