import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';

/// Owner 2026-12-25: after a finished ride in a live build the next one opens
/// with its start sheet: a booked ride with its own (Cancel ride), any other
/// with only OK.
void main() {
  late List<String> requests;
  late MemoryDriverRealtime realtime;
  late LiveDriverServices live;
  Completer<void>? arriveGate, previewGate, completeGate, profileGate;
  var completed = false, kind = 'scheduled';
  final cancels = <Map<String, dynamic>>[];
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  Map<String, dynamic> trip(String status, int version) => {
    'tripId': 'live-trip',
    'status': status,
    'version': version,
    'paymentMethod': 'cash',
    'fare': money(20800),
    'driverEarnings': money(15136),
  };

  Map<String, dynamic> second() => {
    'tripId': 'trip-2',
    'status': completed ? 'driver_to_pickup' : 'accepted',
    'version': completed ? 3 : 2,
    'kind': kind,
    if (kind == 'scheduled')
      'scheduledAt': '2026-12-25T13:30:00Z'
    else if (!completed)
      'nextAfterTripId': 'live-trip',
    'paymentMethod': 'card',
    'categoryId': 'economy',
    'fare': money(14000),
    'driverEarnings': money(11200),
    'rider': {'firstName': 'Anna'},
    'pickup': {'address': 'Odenplan, Stockholm', 'lat': 59.343, 'lng': 18.05},
    'dropoff': {'address': 'Slussen, Stockholm', 'lat': 59.319, 'lng': 18.072},
  };

  setUp(() {
    cancels.clear();
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    requests = [];
    realtime = MemoryDriverRealtime();
    arriveGate = previewGate = completeGate = profileGate = null;
    completed = false;
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add('${request.method} $path');
      if (path.endsWith('/events')) return http.Response('', 503);
      if (request.method == 'GET' && path == '/api/v1/trips/live-trip') {
        return json(200, trip('driver_to_pickup', 8));
      }
      if (request.method == 'POST' &&
          path == '/api/v1/trips/live-trip/arrive') {
        await arriveGate?.future;
        return json(200, trip('arrived', 9));
      }
      if (request.method == 'GET' &&
          path == '/api/v1/driver/trips/live-trip/complete-preview') {
        await previewGate?.future;
        return json(200, {
          'previewId': 'cpv_1',
          'tripId': 'live-trip',
          'total': money(20800),
          'cashDue': money(20800),
          'driverEarnings': money(15136),
          'earlyEnd': false,
        });
      }
      if (request.method == 'POST' &&
          path == '/api/v1/trips/live-trip/complete') {
        await completeGate?.future;
        completed = true;
        return json(200, {
          ...trip('completed', 10),
          'finish': {'ratingAllowed': true},
        });
      }
      if (request.method == 'GET' && path == '/api/v1/driver/profile') {
        // The next-trip look-up after the finish.
        if (completed) await profileGate?.future;
        return json(200, {
          'driverId': 'drv_1',
          'accountStatus': 'active',
          if (completed) 'activeTripId': 'trip-2',
          'version': 4,
        });
      }
      if (request.method == 'GET' && path == '/api/v1/trips/trip-2') {
        return json(200, second());
      }
      if (request.method == 'POST' && path == '/api/v1/trips/trip-2/cancel') {
        cancels.add(jsonDecode(request.body) as Map<String, dynamic>);
        return json(200, {
          ...second(),
          'status': 'cancelled_by_driver',
          'version': 4,
        });
      }
      return json(404, {'code': 'not_found', 'message': 'No.'});
    });
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    );
    live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: api,
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
  });
  tearDown(() async {
    for (final gate in [arriveGate, previewGate, completeGate, profileGate]) {
      if (gate != null && !gate.isCompleted) gate.complete();
    }
    realtime.dispose();
    LiveDriverServices.instance = null;
    await live.dispose();
  });

  Future<void> frames(WidgetTester tester, [int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, ActiveRideStage stage) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, _) => MaterialApp(
            home: AcceptRide(
              tripId: 'live-trip',
              initialStage: stage,
              riderName: 'Passenger',
              fare: '151,36 kr',
              riderFare: '208,00 kr',
              paidByCash: true,
              cashToCollect: '208,00 kr',
              category: 'Economy',
              matchedVia: WaybillRecord.demoRadarSource,
              pickupAddress: 'Sergels torg',
              pickupArea: '',
              pickupPosition: const LatLng(59.3326, 18.0649),
              dropoffAddress: 'Odenplan',
              dropoffPosition: const LatLng(59.3429, 18.0498),
              locationRepository: _NoGps(),
              activeRideRepository: MemoryActiveRideRepository(),
              sessionController: session,
              waybillRepository: InMemoryWaybillRepository.instance,
              realtime: realtime,
            ),
          ),
        ),
      ),
    );
    await frames(tester, 20);
    tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await frames(tester, 16);
  }

  Finder inButton(String key, Finder child) =>
      find.descendant(of: find.byKey(ValueKey<String>(key)), matching: child);

  void expectBusy(WidgetTester tester, String key, {required bool busy}) {
    final button = tester.widget<FilledButton>(
      find.byKey(ValueKey<String>(key)),
    );
    expect(button.onPressed == null, busy, reason: '$key disabled: $busy');
    expect(
      inButton(key, find.byType(CircularProgressIndicator)),
      busy ? findsOneWidget : findsNothing,
      reason: '$key spinner: $busy',
    );
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> finishCash(WidgetTester tester, {required bool busy}) async {
    previewGate = Completer<void>();
    completeGate = Completer<void>();
    profileGate = Completer<void>();
    await open(tester, ActiveRideStage.onTrip);
    // G18 (owner 2026-11-16): "Finish trip" first; tapped, it is "Collect cash".
    await holdRideButton(
      tester,
      find.byKey(const ValueKey<String>('active-ride-finish-trip')),
    );
    await frames(tester, 2);
    const key = 'active-ride-collect-cash';
    if (busy) expectBusy(tester, key, busy: false);
    await tester.ensureVisible(find.byKey(const ValueKey<String>(key)));
    await tester.tap(find.byKey(const ValueKey<String>(key)));
    await frames(tester, 6);
    expect(
      requests,
      contains('GET /api/v1/driver/trips/live-trip/complete-preview'),
    );
    if (busy) expectBusy(tester, key, busy: true);
    previewGate!.complete();
    await frames(tester, 16);
    expect(
      find.byKey(const ValueKey<String>('cash-collect-sheet')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    await frames(tester, 16);
    expect(requests, contains('POST /api/v1/trips/live-trip/complete'));
    // The sheet closed on Complete; the button under it waits for the
    // server.
    if (busy) expectBusy(tester, key, busy: true);
    completeGate!.complete();
    await frames(tester, 40);
  }

  final done = find.byKey(const ValueKey<String>('ride-completed-done'));
  final booked = find.byKey(const ValueKey<String>('booked-start-sheet'));
  final next = find.byKey(const ValueKey<String>('next-trip-popup'));

  Future<void> toNext(WidgetTester tester) async {
    await finishCash(tester, busy: false);
    profileGate!.complete();
    await frames(tester, 10);
    await tester.tap(done);
    await frames(tester, 16);
    expect(tester.widget<AcceptRide>(find.byType(AcceptRide)).tripId, 'trip-2');
  }

  testWidgets('the next one is a booked ride: its own sheet, with Cancel ride; '
      'the server gets the reason of a reservation', (tester) async {
    kind = 'scheduled';
    await toNext(tester);
    expect(booked, findsOneWidget);
    expect(next, findsNothing);
    expect(find.text('Anna · Odenplan'), findsOneWidget);
    expect(find.textContaining('Your booked ride · '), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('ride-start-second')));
    await frames(tester, 14);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('trip-cancel-reason-scheduled_cannot_make_time'),
      ),
    );
    await frames(tester, 14);
    await tester.tap(
      find.byKey(const ValueKey<String>('confirm-trip-cancellation')),
    );
    await frames(tester, 20);
    expect(cancels, hasLength(1));
    expect(cancels.single['reasonCode'], 'scheduled_cannot_make_time');
    await close(tester);
  });

  testWidgets('the next one is an ordinary ride: only OK', (tester) async {
    kind = 'now';
    // Accepted during the trip: the app knows it is queued.
    live.trips.observe(second());
    await toNext(tester);
    expect(next, findsOneWidget);
    expect(booked, findsNothing);
    expect(find.text('Anna is waiting'), findsOneWidget);
    expect(find.text('Cancel ride'), findsNothing);
    await close(tester);
  });
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
