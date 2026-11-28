// v0.18.177 (contract.json#nextTripsSwitch.tripRadarHold; owner 2026-11-28,
// Rules decisions/session-2026-11-06.md end): trip radar hold OFF = stop new
// trips AND offline after the trip; hold again (ON) or the banner Ångra =
// trips back on AND the offline plan cancelled (the radar is never locked);
// the menu pill says online until the trip ends. Based on
// next_trips_switch_test.dart (fail-first proof in Rules
// plan/screens-2026-11-28/radar-on-trip/).
// Contract v0.18.65 §86 (owner phone test 2026-11-11: "double check if he
// turn radar off while on trip do offers stop or not"). Before, turning the
// trip radar off only hid the on-trip Exclusives on the phone; the server
// kept sending them (each held the rider's search until it ran out). Now the
// radar's stop / start goes to the server: POST /driver/next-trips { on }.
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
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/next_trips_switch.dart';
import 'package:movera/core/live/offline_after_trips.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/going_offline_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

void main() {
  late MemoryDriverRealtime realtime;
  late LiveDriverServices live;
  // Built inside the test body: the presence queue's first future then
  // belongs to the fake-time zone (built in setUp it never runs there).
  late void Function() makeLive;
  final switches = <Object?>[];
  final availability = <Object?>[];
  late DriverSessionController session;
  // The server's answer to POST /driver/next-trips (null: no connection).
  int? answer;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    WaybillStore.reset();
    ExclusiveAnswers.instance.reset();
    DriverOfferRules.current = const DriverOfferRules(autoOffline: false);
    NextTripsSwitch.off.value = false;
    switches.clear();
    availability.clear();
    OfflineAfterTrips.pending.value = false;
    answer = 200;
    realtime = MemoryDriverRealtime();
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/stream') || path.endsWith('/events')) {
        return http.Response('', 503);
      }
      if (request.method == 'POST' && path == '/api/v1/driver/next-trips') {
        final on = (jsonDecode(request.body) as Map)['on'];
        switches.add(on);
        final status = answer;
        if (status == null) throw http.ClientException('connection lost');
        if (status != 200) {
          return json(status, {'code': 'internal', 'message': 'No.'});
        }
        return json(200, {
          'driverId': 'd1',
          'onlineStatus': 'on_trip',
          'nextTripsOff': on != true,
          'offlineAfterTrip': on != true,
          'version': 7,
        });
      }
      if (request.method == 'GET' && path == '/api/v1/driver/profile') {
        return json(200, {
          'driverId': 'd1',
          'onlineStatus': 'on_trip',
          'version': 7,
        });
      }
      if (request.method == 'POST' && path == '/api/v1/driver/availability') {
        final wanted = (jsonDecode(request.body) as Map)['onlineStatus'];
        availability.add(wanted);
        return json(200, {
          'driverId': 'd1',
          'onlineStatus': 'on_trip',
          'offlineAfterTrip': wanted == 'offline',
          'version': 8,
        });
      }
      if (request.method == 'GET' && path == '/api/v1/trips/live-trip') {
        return json(200, {
          'tripId': 'live-trip',
          'status': 'in_trip',
          'version': 12,
        });
      }
      if (request.method == 'GET' && path == '/api/v1/driver/offers') {
        return json(200, {'items': [], 'nextCursor': null});
      }
      return json(404, {'code': 'not_found', 'message': 'No.'});
    });
    makeLive = () {
      live = LiveDriverServices(
        client: client,
        origin: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
        api: ApiClient(
          client: client,
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: tokens,
        ),
        location: _NoGps(),
      );
      LiveDriverServices.instance = live;
    };
  });
  tearDown(() async {
    realtime.dispose();
    LiveDriverServices.instance = null;
    await live.dispose();
    WaybillStore.reset();
    DriverOfferRules.current = const DriverOfferRules();
    NextTripsSwitch.off.value = false;
  });

  Future<void> frames(WidgetTester tester, [int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  AdaptiveTripIsland island(WidgetTester tester) =>
      tester.widget<AdaptiveTripIsland>(find.byType(AdaptiveTripIsland));

  Future<void> pumpTrip(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    makeLive();
    session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    live.presence.attach(session);
    addTearDown(live.presence.detach);
    await tester.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, _) => MaterialApp(
            home: AcceptRide(
              tripId: 'live-trip',
              initialStage: ActiveRideStage.onTrip,
              riderName: 'Passenger',
              fare: '151,36 kr',
              riderFare: '208,00 kr',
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
              waitNow: () => tester.binding.clock.now(),
            ),
          ),
        ),
      ),
    );
    await frames(tester, 20);
  }

  Future<void> closeUp(WidgetTester tester) async {
    // The trip ended: offline stops the location reporter's timer.
    live.presence.detach();
    live.reporter.stop();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
  }

  Future<void> hold(WidgetTester tester) async {
    // The dock's onConfirmed (1 s hold) and the island row both call
    // _toggleOnTripRadar; the island is reachable without opening the sheet.
    island(tester).onRadar();
    await frames(tester);
  }

  bool radarOn(WidgetTester tester) => island(tester).radarOn;

  /// Pumps fake time until [future] is done (the mock HTTP answers in it).
  Future<T?> settle<T>(WidgetTester tester, Future<T> future) async {
    T? value;
    var done = false;
    unawaited(
      future.then((v) {
        value = v;
        done = true;
      }),
    );
    // Home's go-online (queued first) waits for a GPS fix that never comes
    // in this test; it gives up in fake time, then this request runs.
    for (var i = 0; i < 240 && !done; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(done, isTrue, reason: 'the request finished');
    return value;
  }

  testWidgets('R1: hold the trip radar OFF -> next trips stop AND the driver '
      'goes offline when the trip ends (Home offline)', (tester) async {
    await pumpTrip(tester);
    expect(radarOn(tester), isTrue, reason: 'control: radar ON on the trip');
    await hold(tester);
    expect(switches, [false], reason: 'new trips stop (one POST)');
    expect(
      availability,
      isEmpty,
      reason: 'the server schedules offline from next-trips itself',
    );
    expect(
      OfflineAfterTrips.pending.value,
      isTrue,
      reason: 'banner "Gå offline efter den här resan"',
    );
    expect(find.byType(GoingOfflineBanner), findsWidgets);
    expect(session.availableAfterTrip, isFalse);
    expect(radarOn(tester), isFalse);
    session.endTrip();
    await frames(tester);
    expect(
      session.status,
      DriverOnlineStatus.offline,
      reason: 'Home opens offline after the trip',
    );
    await closeUp(tester);
  });

  testWidgets('R2/R3: after Trip settings "Go offline after this trip" the '
      'radar is OFF, menu pill and session online until the end; a hold '
      'turns it ON and cancels the plan (not locked)', (tester) async {
    await pumpTrip(tester);
    expect(await settle(tester, live.presence.goOffline()), isNull);
    await frames(tester);
    expect(OfflineAfterTrips.pending.value, isTrue);
    expect(radarOn(tester), isFalse, reason: 'radar shows OFF');
    island(tester).onMenu();
    await frames(tester);
    expect(
      tester.widget<DriverSideMenu>(find.byType(DriverSideMenu)).isOnline,
      isTrue,
      reason: 'menu pill online while the trip runs',
    );
    expect(session.isOnline, isTrue, reason: 'top strip online');
    Navigator.of(tester.element(find.byType(DriverSideMenu))).pop();
    await frames(tester);
    await hold(tester);
    expect(switches, [true], reason: 'hold ON reaches the server');
    expect(radarOn(tester), isTrue, reason: 'not locked: radar ON');
    expect(OfflineAfterTrips.pending.value, isFalse, reason: 'plan cancelled');
    expect(session.availableAfterTrip, isTrue);
    session.endTrip();
    await frames(tester);
    expect(session.status, DriverOnlineStatus.online);
    await closeUp(tester);
  });

  testWidgets('undo: hold OFF then hold ON -> next-trips on, plan cleared, '
      'banner gone, radar ON, trip end online', (tester) async {
    await pumpTrip(tester);
    await hold(tester);
    expect(OfflineAfterTrips.pending.value, isTrue);
    await hold(tester);
    expect(switches, [false, true]);
    expect(OfflineAfterTrips.pending.value, isFalse);
    expect(
      find.text(tr.goingOfflineAfterTrip),
      findsNothing,
      reason: 'banner gone',
    );
    expect(radarOn(tester), isTrue);
    expect(NextTripsSwitch.off.value, isFalse);
    session.endTrip();
    await frames(tester);
    expect(session.status, DriverOnlineStatus.online);
    await closeUp(tester);
  });

  testWidgets('banner Ångra after a hold OFF -> radar ON, plan cleared, '
      'trip end online', (tester) async {
    await pumpTrip(tester);
    await hold(tester);
    expect(radarOn(tester), isFalse);
    expect(await settle(tester, OfflineAfterTrips.undoAction!()), isNull);
    await frames(tester);
    expect(availability, ['online'], reason: 'Ångra = POST availability');
    expect(OfflineAfterTrips.pending.value, isFalse);
    expect(
      NextTripsSwitch.off.value,
      isFalse,
      reason: 'the server cleared next trips off with the plan',
    );
    expect(radarOn(tester), isTrue, reason: 'Ångra turns the radar ON');
    session.endTrip();
    await frames(tester);
    expect(session.status, DriverOnlineStatus.online);
    await closeUp(tester);
  });

  for (final failure in <int?>[500, null]) {
    final what = failure == null ? 'no connection' : 'HTTP $failure';
    testWidgets('rollback ($what): a hold OFF the server did not hear puts '
        'radar, plan and trip end back', (tester) async {
      await pumpTrip(tester);
      answer = failure;
      await hold(tester);
      expect(switches, [false]);
      expect(radarOn(tester), isTrue, reason: 'radar back ON');
      expect(OfflineAfterTrips.pending.value, isFalse);
      expect(session.availableAfterTrip, isTrue);
      expect(find.byType(SnackBar), findsOneWidget);
      session.endTrip();
      await frames(tester);
      expect(session.status, DriverOnlineStatus.online);
      await closeUp(tester);
    });

    testWidgets('rollback ($what): a hold ON the server did not hear keeps '
        'the radar OFF and the offline plan', (tester) async {
      await pumpTrip(tester);
      await hold(tester);
      expect(OfflineAfterTrips.pending.value, isTrue);
      answer = failure;
      await hold(tester);
      expect(switches, [false, true]);
      expect(radarOn(tester), isFalse, reason: 'radar back OFF');
      expect(OfflineAfterTrips.pending.value, isTrue, reason: 'plan kept');
      expect(session.availableAfterTrip, isFalse);
      session.endTrip();
      await frames(tester);
      expect(session.status, DriverOnlineStatus.offline);
      await closeUp(tester);
    });
  }
}
