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
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';

/// Contract v0.18.223 `cardPayments.switchMethod` / `methodLocked`: the
/// rider may change how the ride is paid DURING the ride (pay in car → card
/// / Apple Pay / Google Pay; the Movera wallet → pay in car). The trip
/// screen reads `paymentMethod` and `cashToCollect` from every trip update
/// (the realtime stream and the poll), not only when the trip opens.
///
/// The REAL flow: the server's trip (GET /trips/{id}) read by
/// LiveActiveTrip and kept like Home does, opened with
/// AcceptRide.fromPersisted; mid-ride the server's update changes the
/// method; the driver finishes with the trip's own buttons and sheets.
///
/// Fails before: the screen kept the method it opened with, so a wallet
/// ride switched to cash finished with no cash step (cash never asked
/// for), a cash ride switched to card still asked for cash, and the
/// "complete" request said cash was collected on a card ride.
void main() {
  late LiveDriverServices live;
  late ApiClient api;
  late List<http.Request> requests;
  late String method;
  late int cashMinor;
  late int version;
  late String status;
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
    status = 'in_trip';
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
        return json(200, trip(status));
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

  /// Opens the server's trip as Home restores it, on the trip's realtime
  /// stream [rt], with the sheet at its resting point.
  Future<void> open(WidgetTester tester, ApiDriverRealtime rt) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    final found = await tester.runAsync(() => LiveActiveTrip(api: api).fetch());
    expect(found, isNotNull);
    // Home keeps the server's trip (home_live.dart).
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

  /// The server's trip update on the stream: the rider switched method.
  void pushSwitch(ApiDriverRealtime rt, int sequence) => rt.ingest({
    'eventId': 'pay-$sequence',
    'tripId': 'pay-trip',
    'sequence': sequence,
    'version': version,
    'kind': 'payment_updated',
    'occurredAt': '2026-12-15T10:00:00Z',
    'serverTime': '2026-12-15T10:00:00Z',
    'projection': trip(status),
  });

  Future<void> slideToFinish(WidgetTester tester) async {
    final action = find.byKey(
      const ValueKey<String>('active-ride-primary-action'),
    );
    await tester.ensureVisible(action);
    await holdRideButton(tester, action);
    await frames(tester, 12);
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

  Finder inCase(String text) => find.descendant(
    of: find.byKey(const ValueKey<String>('cash-collect-case')),
    matching: find.text(text),
  );

  testWidgets('realtime: a wallet ride switched to pay in car mid-ride tells '
      'the driver to collect the server\'s cashToCollect, and the finish '
      'collects exactly that cash', (tester) async {
    method = 'wallet';
    cashMinor = 0;
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt);
    // A wallet ride: nothing to collect, no cash step.
    expect(
      find.byKey(const ValueKey<String>('active-ride-finish-trip')),
      findsNothing,
    );

    // Mid-ride: the rider switches the wallet ride to pay in car.
    method = 'cash';
    cashMinor = 12000;
    version = 9;
    pushSwitch(rt, 1);
    await frames(tester, 10);
    final cash = const Money(minorUnits: 12000, currency: 'SEK').formatted;
    // The driver is told to collect cash, with the server's amount.
    expect(find.text(tr.paymentSwitchedToCash(cash)), findsOneWidget);
    await frames(tester, 120);

    // The last leg is now the cash step: Finish trip → Collect cash.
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
    expect(
      find.byKey(const ValueKey<String>('cash-collect-sheet')),
      findsOneWidget,
    );
    expect(inCase(cash), findsOneWidget);
    expect(find.text(tr.paidByCardCollectNothing), findsNothing);

    await tapCompleteOnSheet(tester);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    final bodies = completeBodies();
    expect(bodies, hasLength(1));
    expect(bodies.single['cashCollected'], money(12000));
    await close(tester, rt);
  });

  // Owner decision 122: the server moves a booked card ride to pay in the
  // car 2 hours before pickup at the latest; a driver already on his way
  // sees it on the trip screen before he meets the rider.
  testWidgets('before pickup: a card ride that becomes pay in car says the '
      'cash to take, and the receipt follows', (tester) async {
    status = 'driver_to_pickup';
    method = 'card';
    cashMinor = 0;
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt);
    method = 'cash';
    cashMinor = 24900;
    version = 9;
    pushSwitch(rt, 1);
    await frames(tester, 10);
    final cash = const Money(minorUnits: 24900, currency: 'SEK').formatted;
    expect(find.text(tr.paymentSwitchedToCash(cash)), findsOneWidget);
    expect(InMemoryWaybillRepository.instance.current?.paidByCash, isTrue);
    await frames(tester, 120);
    await close(tester, rt);
  });

  for (final (wire, name) in [
    ('card', 'Card'),
    ('apple_pay', 'Apple Pay'),
    ('google_pay', 'Google Pay'),
  ]) {
    testWidgets('poll: a pay-in-car ride switched to $wire mid-ride shows '
        '"Paid by card – collect nothing", no cash box, and completes '
        'without cashCollected', (tester) async {
      method = 'cash';
      cashMinor = 25000;
      final rt = live.realtime() as ApiDriverRealtime;
      await open(tester, rt);
      expect(
        find.byKey(const ValueKey<String>('active-ride-finish-trip')),
        findsOneWidget,
      );

      // Mid-ride: the rider pays by card now; the trip read (poll every
      // 10 s while the stream is down) says so.
      method = wire;
      cashMinor = 0;
      version = 9;
      await tester.pump(const Duration(seconds: 11));
      await frames(tester, 10);
      expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
      await frames(tester, 120);
      expect(
        find.byKey(const ValueKey<String>('active-ride-finish-trip')),
        findsNothing,
      );

      await slideToFinish(tester);
      expect(
        find.byKey(const ValueKey<String>('cash-collect-sheet')),
        findsOneWidget,
      );
      expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('cash-collect-case')),
        findsNothing,
      );
      await tapCompleteOnSheet(tester);
      expect(find.byType(DriverRideCompleted), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('ride-completed-paid-by-card')),
        findsOneWidget,
      );
      expect(find.text(name), findsOneWidget);
      final bodies = completeBodies();
      expect(bodies, hasLength(1));
      expect(bodies.single.containsKey('cashCollected'), isFalse);
      await close(tester, rt);
    });
  }

  test('B (request): complete never sends cashCollected while the trip\'s '
      'newest projection says card / Apple Pay / Google Pay', () async {
    for (final wire in ['card', 'apple_pay', 'google_pay']) {
      requests.clear();
      method = 'cash';
      cashMinor = 25000;
      version = 8;
      live.trips.observe(trip('in_trip'));
      final preview = await live.trips.previewComplete('pay-trip');
      expect(preview!.cashDue.minorUnits, 25000);
      // The rider switched to a card method; the update reached the phone.
      method = wire;
      cashMinor = 0;
      version = 9;
      live.trips.observe(trip('in_trip'));
      await live.trips.complete(
        'pay-trip',
        preview: preview,
        cash: true,
        cashCollected: preview.cashDue,
      );
      final bodies = completeBodies();
      expect(bodies, hasLength(1), reason: wire);
      expect(bodies.single.containsKey('cashCollected'), isFalse, reason: wire);
      live.trips.forget('pay-trip');
    }
  });

  testWidgets('B: the cash sheet is open when the ride switches to card: '
      'its "complete" never sends cash collected; the card finish then '
      'completes without cashCollected', (tester) async {
    method = 'cash';
    cashMinor = 25000;
    final rt = live.realtime() as ApiDriverRealtime;
    await open(tester, rt);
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
    expect(
      inCase(const Money(minorUnits: 25000, currency: 'SEK').formatted),
      findsOneWidget,
    );

    // While the sheet is open the rider pays by Apple Pay.
    method = 'apple_pay';
    cashMinor = 0;
    version = 9;
    pushSwitch(rt, 1);
    await frames(tester, 4);
    // v0.18.223 D: the open sheet now says "Paid by card – collect
    // nothing" and its finish completes the ride with no cash collected.
    expect(find.text(tr.paidByCardCollectNothing), findsWidgets);
    await tapCompleteOnSheet(tester);
    expect(find.byType(DriverRideCompleted), findsOneWidget);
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
