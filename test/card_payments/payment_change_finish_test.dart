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
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_active_trip.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_hold_button.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';

/// Contract v0.18.223 `cardPayments.switchMethod`: the rider changes how
/// the ride is paid while the driver finishes it.
///
/// A: `complete` answered `409 version_mismatch` with a new projection
/// whose paymentMethod / cashToCollect differs from what the driver saw is
/// never sent again by itself; the new collect step shows (the cash sheet
/// with the server's amount, or "Paid by card – collect nothing").
/// D: the cash sheet is OPEN when the ride turns to card: it says "Paid by
/// card – collect nothing" with no cash case, and its finish sends no
/// cashCollected.
/// E: only one card finish sheet at a time.
///
/// The REAL flow: the server's trip read by LiveActiveTrip, opened with
/// AcceptRide.fromPersisted, finished with the trip's own slide / buttons
/// and sheets against a mocked server.
void main() {
  late LiveDriverServices live;
  late ApiClient api;
  late List<http.Request> requests;
  late String method;
  late int cashMinor;
  late int version;
  // A: the server's switch the app has not seen: applied when the first
  // complete arrives, which the server answers `409 version_mismatch`.
  (String, int)? unseenSwitch;
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  Map<String, dynamic> trip(String status) => {
    'tripId': 'pay-trip',
    'status': status,
    'version': version,
    'paymentMethod': method,
    'paymentStatus': method == 'cash' || method == 'wallet'
        ? 'pending'
        : 'authorized',
    'categoryId': 'economy',
    'rider': {'firstName': 'Sara', 'rating': 4.9},
    'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Sergels torg'},
    'dropoff': {'lat': 59.3380, 'lng': 18.0700, 'address': 'Odengatan 1'},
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
    requests = [];
    version = 8;
    unseenSwitch = null;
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
        return json(200, trip('in_trip'));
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
      if (request.method == 'POST' &&
          path == '/api/v1/trips/pay-trip/complete') {
        final pending = unseenSwitch;
        if (pending != null) {
          unseenSwitch = null;
          (method, cashMinor) = pending;
          version += 1;
          return json(409, {
            'code': 'version_mismatch',
            'message': 'The trip changed.',
            'projection': trip('in_trip'),
          });
        }
        version += 1;
        return json(200, {...trip('completed'), 'paymentStatus': 'captured'});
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
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
  });
  tearDown(() async {
    LiveDriverServices.instance = null;
    DriverAppTexts.reset();
    await live.dispose();
  });

  Future<void> frames(WidgetTester tester, [int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, ApiDriverRealtime rt) async {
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
            locationRepository: _NoGps(),
            activeRideRepository: MemoryActiveRideRepository(),
            sessionController: session,
            waybillRepository: InMemoryWaybillRepository.instance,
            realtime: rt,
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

  void pushSwitch(ApiDriverRealtime rt, int sequence) => rt.ingest({
    'eventId': 'pay-$sequence',
    'tripId': 'pay-trip',
    'sequence': sequence,
    'version': version,
    'kind': 'payment_updated',
    'occurredAt': '2026-12-15T10:00:00Z',
    'serverTime': '2026-12-15T10:00:00Z',
    'projection': trip('in_trip'),
  });

  Future<void> slideToFinish(WidgetTester tester) async {
    final action = find.byKey(
      const ValueKey<String>('active-ride-primary-action'),
    );
    await tester.ensureVisible(action);
    await holdRideButton(tester, action);
    await frames(tester, 12);
  }

  Future<void> openCashSheet(WidgetTester tester) async {
    final finish = find.byKey(
      const ValueKey<String>('active-ride-finish-trip'),
    );
    await tester.ensureVisible(finish);
    await holdRideButton(tester, finish);
    await frames(tester, 2);
    final collect = find.byKey(
      const ValueKey<String>('active-ride-collect-cash'),
    );
    await tester.ensureVisible(collect);
    await tester.tap(collect);
    await frames(tester, 10);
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
  Finder inCase(String text) =>
      find.descendant(of: cashCase, matching: find.text(text));

  testWidgets('A: a wallet ride switched to cash without the app seeing it: '
      'Finish → 409 version_mismatch with the new projection → no silent '
      'retry; the cash collect step shows the server\'s amount', (
    tester,
  ) async {
    method = 'wallet';
    cashMinor = 0;
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt);
    // The server switched the ride to cash; the app was not told.
    unseenSwitch = ('cash', 12000);

    await slideToFinish(tester);
    await frames(tester, 20);
    // One complete only: never sent again by itself.
    expect(completeBodies(), hasLength(1));
    expect(find.byType(DriverRideCompleted), findsNothing);
    // The cash collect step with the server's cashToCollect.
    final cash = const Money(minorUnits: 12000, currency: 'SEK').formatted;
    expect(sheet, findsOneWidget);
    expect(inCase(cash), findsOneWidget);
    expect(find.text(tr.paidByCardCollectNothing), findsNothing);

    await tapCompleteOnSheet(tester);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    final bodies = completeBodies();
    expect(bodies, hasLength(2));
    expect(bodies.last['cashCollected'], money(12000));
    await close(tester, rt);
  });

  testWidgets('A: a cash ride switched to card without the app seeing it: '
      'the cash finish → 409 version_mismatch → no silent retry with the '
      'cash; "Paid by card – collect nothing" shows, its finish sends no '
      'cashCollected', (tester) async {
    method = 'cash';
    cashMinor = 25000;
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt);
    unseenSwitch = ('card', 0);

    await openCashSheet(tester);
    expect(
      inCase(const Money(minorUnits: 25000, currency: 'SEK').formatted),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    await frames(tester, 30);
    expect(completeBodies(), hasLength(1));
    expect(find.byType(DriverRideCompleted), findsNothing);
    expect(sheet, findsOneWidget);
    expect(find.text(tr.paidByCardCollectNothing), findsWidgets);
    expect(cashCase, findsNothing);

    await tapCompleteOnSheet(tester);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    final bodies = completeBodies();
    expect(bodies, hasLength(2));
    expect(bodies.last.containsKey('cashCollected'), isFalse);
    await close(tester, rt);
  });

  testWidgets('D: cash → card while the cash collect sheet is OPEN: the open '
      'sheet says "Paid by card – collect nothing" with no cash case, and '
      'its finish completes without cashCollected', (tester) async {
    method = 'cash';
    cashMinor = 25000;
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt);
    await openCashSheet(tester);
    expect(cashCase, findsOneWidget);

    method = 'card';
    cashMinor = 0;
    version = 9;
    pushSwitch(rt, 1);
    await frames(tester, 4);
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(
        of: sheet,
        matching: find.text(tr.paidByCardCollectNothing),
      ),
      findsOneWidget,
    );
    expect(cashCase, findsNothing);

    await tapCompleteOnSheet(tester);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    final bodies = completeBodies();
    expect(bodies, hasLength(1));
    expect(bodies.single.containsKey('cashCollected'), isFalse);
    await close(tester, rt);
  });

  testWidgets('E: only one card finish sheet at a time: a second finish tap '
      'and a trip update never open a second one on top', (tester) async {
    method = 'card';
    cashMinor = 0;
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt);
    await slideToFinish(tester);
    expect(sheet, findsOneWidget);

    // A second finish (the held button's action again) while it is open.
    final held = tester.widget<RideHoldButton>(
      find.byKey(const ValueKey<String>('active-ride-primary-action')),
    );
    unawaited(held.onDone());
    await frames(tester, 12);
    expect(sheet, findsOneWidget);
    // A trip update (card → Apple Pay) while it is open.
    method = 'apple_pay';
    version = 9;
    pushSwitch(rt, 1);
    await frames(tester, 12);
    expect(sheet, findsOneWidget);

    await tapCompleteOnSheet(tester);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    expect(sheet, findsNothing);
    final bodies = completeBodies();
    expect(bodies, hasLength(1));
    expect(bodies.single.containsKey('cashCollected'), isFalse);
    await close(tester, rt);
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
