import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';

/// Owner, live test 2026-10-26, on a live cash trip finished 1.2 km in
/// and 5.8 km from the drop-off (the local server's own numbers):
/// - N9: the finish screen, the waybill, history and the cash balance
///   take the server's final money (40,00 kr earnings, 54,00 kr cash),
///   not the 151,36 kr / 208,00 kr booked at accept.
/// - Live bug A (owner 2026-10-29, contract v0.18.1 §26): Collect cash
///   shows the server's final price from `complete-preview` (54 kr, with
///   "Ending before the destination – price recalculated"), not the
///   booked 208 kr, and complete sends that amount as `cashCollected`.
/// - N11: the waybill names the signed-in driver and their car, the
///   pickup's address is looked up when the offer carried only its
///   coordinates, and the rider's fare is on it.
void main() {
  late List<http.Request> requests;
  late LiveDriverServices live;
  // GET /driver/trips/live-trip/details after the ride ends (null: 404).
  Map<String, dynamic>? details;
  late DriverAccountSession account;
  late http.Response Function() preview;
  late List<http.Response Function()> completeAnswers;
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  final completed = <String, dynamic>{
    'tripId': 'live-trip',
    'status': 'completed',
    'version': 10,
    'fare': money(5400),
    'quote': {'quoteId': 'q', 'total': money(20800)},
    'fareLines': [
      {'code': 'base', 'amount': money(2900)},
      {'code': 'distance', 'amount': money(1735)},
      {'code': 'time', 'amount': money(32)},
      {'code': 'minimum_adjust', 'amount': money(233)},
      {'code': 'app_fee', 'amount': money(490)},
      {'code': 'rounding', 'amount': money(10)},
    ],
    'driverEarnings': money(3920),
    'commission': money(1400),
    // v0.18.87 commissionRow: what Movera keeps now (no later change).
    'moveraKeepsNow': money(1400),
    'pickupPay': money(80),
    // The server's one driver number (v0.18.10); the app adds nothing
    // (price audit 2026-11-14 gap 11).
    'driverTotal': money(4000),
    'paymentMethod': 'cash',
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    requests = [];
    completeAnswers = [];
    details = null;
    preview = () => json(200, {
      'previewId': 'cpv_first',
      'tripId': 'live-trip',
      'total': money(5400),
      'cashDue': money(5400),
      'driverEarnings': money(3920),
      'earlyEnd': true,
      'fareLines': completed['fareLines'],
    });
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add(request);
      if (path.endsWith('/events')) return http.Response('', 503);
      if (request.method == 'GET' && path == '/api/v1/trips/live-trip') {
        return json(200, {
          'tripId': 'live-trip',
          'status': 'in_trip',
          'version': 8,
        });
      }
      if (request.method == 'GET' &&
          path == '/api/v1/driver/trips/live-trip/complete-preview') {
        return preview();
      }
      if (request.method == 'POST' &&
          path == '/api/v1/trips/live-trip/complete') {
        if (completeAnswers.isNotEmpty) return completeAnswers.removeAt(0)();
        return json(200, completed);
      }
      if (request.method == 'GET' &&
          path == '/api/v1/driver/trips/live-trip/details' &&
          details != null) {
        return json(200, details!);
      }
      if (request.method == 'GET' && path == '/api/v1/driver/profile') {
        return json(200, {
          'driverId': 'drv_1',
          'accountStatus': 'active',
          'version': 4,
          'firstName': 'Test',
          'lastName': 'Åkare',
          'vehicleId': 'veh_1',
        });
      }
      if (request.method == 'GET' && path == '/api/v1/driver/vehicles') {
        return json(200, {
          'items': [
            {
              'vehicleId': 'veh_0',
              'make': 'Toyota',
              'model': 'Corolla',
              'year': 2022,
              'color': 'White',
              'plate': 'TST 002',
              'seats': 4,
              'status': 'approved',
            },
            {
              'vehicleId': 'veh_1',
              'make': 'Volvo',
              'model': 'V60',
              'year': 2021,
              'color': 'Black',
              'plate': 'TST 001',
              'seats': 4,
              'status': 'approved',
            },
          ],
        });
      }
      if (request.method == 'POST' &&
          path == '/api/v1/locations/reverse-geocode') {
        final body = jsonDecode(request.body) as Map;
        expect(body['latitude'], 59.195885);
        expect(body['longitude'], 17.597423);
        return json(200, {
          'address': 'Klockarvägen 37, 151 62 Södertälje',
          'latitude': 59.195885,
          'longitude': 17.597423,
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
    account = DriverAccountSession(repository: DriverAccountRepository(api));
  });
  tearDown(() async {
    LiveDriverServices.instance = null;
    await live.dispose();
  });
  Future<void> frames(WidgetTester tester, [int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<List<http.Request>> openCashSheet(WidgetTester tester) async {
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
        account: account,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: AcceptRide(
              tripId: 'live-trip',
              initialStage: ActiveRideStage.onTrip,
              riderName: 'Passenger',
              fare: '151,36 kr',
              riderFare: '208,00 kr',
              paidByCash: true,
              cashToCollect: '208,00 kr',
              category: 'Economy',
              matchedVia: WaybillRecord.moveraRadarSource,
              pickupAddress: 'Sergels torg',
              pickupArea: '',
              pickupPosition: const LatLng(59.3326, 18.0649),
              dropoffAddress: 'Klockarvägen 37, Södertälje',
              dropoffPosition: const LatLng(59.2411, 17.6031),
              locationRepository: _NoGps(),
              activeRideRepository: MemoryActiveRideRepository(),
              sessionController: session,
              waybillRepository: InMemoryWaybillRepository.instance,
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
    // G18 (owner 2026-11-16): "Finish trip" first; tapped, it is "Collect cash".
    await holdRideButton(
      tester,
      find.byKey(const ValueKey<String>('active-ride-finish-trip')),
    );
    await frames(tester, 2);
    final collect = find.byKey(
      const ValueKey<String>('active-ride-collect-cash'),
    );
    await tester.ensureVisible(collect);
    await tester.tap(collect);
    await frames(tester, 10);
    return requests;
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('live bug A: at the drop-off the server\'s price is shown '
      'without the recalculated notice', (tester) async {
    preview = () => json(200, {
      'tripId': 'live-trip',
      'total': money(21700),
      'cashDue': money(21700),
      'earlyEnd': false,
      'fareLines': const [],
    });
    await openCashSheet(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('cash-collect-case')),
        matching: find.text('217,00 kr'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('cash-price-recalculated')),
      findsNothing,
    );
    await close(tester);
  });

  Future<void> finish(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('checker: 409 price_changed shows the sheet again with the new '
      'amount and never resends the old one', (tester) async {
    completeAnswers.add(
      () => json(409, {
        'code': 'conflict',
        'message': 'The price changed.',
        'requestId': 'r',
        'retryable': false,
        'reason': 'price_changed',
        'preview': {
          'previewId': 'cpv_fresh',
          'tripId': 'live-trip',
          'total': money(5900),
          'cashDue': money(5900),
          'driverEarnings': money(4300),
          'earlyEnd': true,
          'fareLines': const [],
        },
      }),
    );
    final sent = await openCashSheet(tester);
    await finish(tester);
    // The sheet is back with the server's new amount.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('cash-collect-case')),
        matching: find.text('59,00 kr'),
      ),
      findsOneWidget,
    );
    await finish(tester);
    final bodies = [
      for (final r in sent.where((r) => r.url.path.endsWith('/complete')))
        jsonDecode(r.body) as Map,
    ];
    expect(bodies, hasLength(2));
    expect(bodies[0]['previewId'], 'cpv_first');
    expect(bodies[0]['cashCollected'], money(5400));
    expect(bodies[1]['previewId'], 'cpv_fresh');
    expect(bodies[1]['cashCollected'], money(5900));
    await close(tester);
  });

  testWidgets('M3 (v0.18.140) + owner 2026-11-21: the collect sheet shows '
      'only the one total; the split goes on the waybill, a 409 fresh '
      'preview brings its own', (tester) async {
    preview = () => json(200, {
      'previewId': 'cpv_first',
      'tripId': 'live-trip',
      'total': money(25000),
      'cashDue': money(25000),
      'cashDueRide': money(21500),
      'cashDueOutstandingFee': money(3500),
      'driverEarnings': money(3920),
      'earlyEnd': false,
      'fareLines': const [],
    });
    completeAnswers.add(
      () => json(409, {
        'code': 'conflict',
        'message': 'The price changed.',
        'requestId': 'r',
        'retryable': false,
        'reason': 'price_changed',
        'preview': {
          'previewId': 'cpv_fresh',
          'tripId': 'live-trip',
          'total': money(25500),
          'cashDue': money(25500),
          'cashDueRide': money(22000),
          'cashDueOutstandingFee': money(3500),
          'driverEarnings': money(4300),
          'earlyEnd': false,
          'fareLines': const [],
        },
      }),
    );
    final caseBox = find.byKey(const ValueKey<String>('cash-collect-case'));
    void onlyTotal(String total, String ride) {
      expect(
        find.descendant(of: caseBox, matching: find.text(total)),
        findsOneWidget,
      );
      expect(find.text(ride), findsNothing);
      expect(find.text('35,00 kr'), findsNothing);
    }

    final sent = await openCashSheet(tester);
    onlyTotal('250,00 kr', '215,00 kr');
    var waybill = InMemoryWaybillRepository.instance.current;
    expect(waybill?.cashRide, const Money(minorUnits: 21500, currency: 'SEK'));
    expect(
      waybill?.cashEarlierFee,
      const Money(minorUnits: 3500, currency: 'SEK'),
    );
    await finish(tester);
    onlyTotal('255,00 kr', '220,00 kr');
    waybill = InMemoryWaybillRepository.instance.current;
    expect(waybill?.cashRide, const Money(minorUnits: 22000, currency: 'SEK'));
    await finish(tester);
    final done =
        InMemoryWaybillRepository.instance.last ??
        InMemoryWaybillRepository.instance.current;
    expect(done?.cashRide, const Money(minorUnits: 22000, currency: 'SEK'));
    expect(
      done?.cashEarlierFee,
      const Money(minorUnits: 3500, currency: 'SEK'),
    );
    final bodies = [
      for (final r in sent.where((r) => r.url.path.endsWith('/complete')))
        jsonDecode(r.body) as Map,
    ];
    // The cash sent is still cashDue, never the rows.
    expect(bodies[0]['cashCollected'], money(25000));
    expect(bodies[1]['cashCollected'], money(25500));
    await close(tester);
  });

  testWidgets('checker: an older server without the preview (404) keeps the '
      'old finish, so the cash trip is not stuck', (tester) async {
    preview = () =>
        json(404, {'message': 'Route not found', 'error': 'Not Found'});
    final sent = await openCashSheet(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('cash-collect-case')),
        matching: find.text('208,00 kr'),
      ),
      findsOneWidget,
    );
    await finish(tester);
    final complete = sent.where((r) => r.url.path.endsWith('/complete'));
    expect(complete, hasLength(1));
    expect(jsonDecode(complete.single.body), {'expectedVersion': 8});
    await close(tester);
  });

  testWidgets('live bug A: no answer from the server, no booked price as '
      'the amount to collect and nothing completed', (tester) async {
    preview = () => json(503, {
      'code': 'unavailable',
      'message': 'Down.',
      'requestId': 'r',
      'retryable': true,
    });
    final sent = await openCashSheet(tester);
    expect(
      find.byKey(const ValueKey<String>('cash-collect-sheet')),
      findsNothing,
    );
    expect(sent.where((r) => r.url.path.endsWith('/complete')), isEmpty);
    await close(tester);
  });

  testWidgets('an early finish shows the server\'s final money; the waybill '
      'names the driver, the car, the pickup and the rider\'s fare', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // RIDE COMPLETED wdone7 (owner 12:33 UTC: no demo, must work): the
    // server's own finish names the receipt number of this paid end.
    completeAnswers.add(
      () => json(200, {
        ...completed,
        'finish': {'receiptNumber': 'SE-2026-000123'},
      }),
    );
    // Owner 12:39 UTC: Date, Ended at, Minutes and Distance from the
    // server's trip details after the ride ends, never the offer's estimate.
    details = {
      'tripId': 'live-trip',
      'status': 'completed',
      'createdAt': '2026-12-24T07:10:00Z',
      'pickedUp': true,
      'pickedUpAt': '2026-12-24T07:18:00Z',
      'endedAt': '2026-12-24T07:34:00Z',
      'durationSeconds': 960,
      'distanceMeters': 9400,
      'summary': {'earnings': money(4000)},
      'pickup': {'address': 'Klockarvägen 37'},
      'dropoff': {'address': 'Centralvägen 4'},
      'paymentMethod': 'cash',
    };
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    final rides = MemoryActiveRideRepository();
    await tester.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        account: account,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: AcceptRide(
              tripId: 'live-trip',
              initialStage: ActiveRideStage.onTrip,
              riderName: 'Passenger',
              fare: '151,36 kr',
              riderFare: '208,00 kr',
              paidByCash: true,
              cashToCollect: '208,00 kr',
              category: 'Economy',
              matchedVia: WaybillRecord.moveraRadarSource,
              // The rider app named the pickup by its coordinates only.
              pickupAddress: '59.195885, 17.597423',
              pickupArea: '',
              pickupPosition: const LatLng(59.195885, 17.597423),
              dropoffAddress: 'Klockarvägen 37, Södertälje',
              dropoffPosition: const LatLng(59.2411, 17.6031),
              locationRepository: _NoGps(),
              activeRideRepository: rides,
              sessionController: session,
              waybillRepository: InMemoryWaybillRepository.instance,
            ),
          ),
        ),
      ),
    );
    await frames(tester, 20);

    // N11: the waybill as the server knows the driver and the car.
    final current = InMemoryWaybillRepository.instance.current!;
    expect(current.driverName, 'Test Åkare');
    expect(current.vehicle, 'Volvo V60 2021');
    expect(current.licensePlate, 'TST 001');
    expect(current.pickup, 'Klockarvägen 37, 151 62 Södertälje');
    expect(current.riderFare, '208,00 kr');
    expect(current.fare, '151,36 kr');
    // The save keeps the looked-up address for a restart.
    expect(
      (await rides.read())!.pickupAddress,
      'Klockarvägen 37, 151 62 Södertälje',
    );
    expect((await rides.read())!.riderFare, '208,00 kr');

    // The driver collects the cash and finishes, 5.8 km from the drop-off.
    tester
        .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .controller!
        .animatePanelToSnapPoint();
    await frames(tester, 16);
    // G18 (owner 2026-11-16): "Finish trip" first; tapped, it is "Collect cash".
    await holdRideButton(
      tester,
      find.byKey(const ValueKey<String>('active-ride-finish-trip')),
    );
    await frames(tester, 2);
    final collect = find.byKey(
      const ValueKey<String>('active-ride-collect-cash'),
    );
    await tester.ensureVisible(collect);
    await tester.tap(collect);
    await frames(tester, 10);
    // Live bug A: the server's final price, asked before the sheet.
    expect(
      requests.where((r) => r.url.path.endsWith('/complete-preview')),
      hasLength(1),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('cash-collect-case')),
        matching: find.text('54,00 kr'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('208', findRichText: true), findsNothing);
    // Price audit 2026-11-14 gaps 11/13: no balance worked out on the phone
    // (39,20 − 54); without the server's owedToMovera the line is hidden.
    expect(find.text('−14,80 kr'), findsNothing);
    expect(find.text('You owe Movera'), findsNothing);
    expect(
      find.text('Ending before the destination – price recalculated'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    for (
      var i = 0;
      i < 80 && find.byType(DriverRideCompleted).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    // The trip screen slides out under the finish screen.
    await tester.pump(const Duration(milliseconds: 1200));
    final complete = requests
        .where((r) => r.url.path.endsWith('/complete'))
        .single;
    expect(jsonDecode(complete.body), {
      'expectedVersion': 8,
      'previewId': 'cpv_first',
      'cashCollected': money(5400),
    }, reason: 'no fare of its own: the cash the server\'s price said');

    // N9: the server's final money everywhere after the finish. RIDE
    // COMPLETED wdone7 (owner, approved 11:58 UTC 24 Dec): the screen shows
    // Trip total (the server's 54,00 kr) only; the driver's 40,00 kr is on
    // the record (below), not on this screen.
    expect(
      find.byKey(const ValueKey<String>('ride-completed-fare')),
      findsNothing,
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('ride-completed-total')),
          )
          .data,
      '54,00 kr',
    );
    expect(find.textContaining('151,36', findRichText: true), findsNothing);
    // wdone7 rows from the server's answers only: the cash it priced, the
    // car of /driver/vehicles, the receipt number of /complete.
    Finder row(String title, String value) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(MoveraRow)),
      matching: find.text(value),
    );
    expect(row('Cash collected', '54,00 kr'), findsOneWidget);
    expect(row('Vehicle', 'Volvo V60 2021'), findsOneWidget);
    expect(row('License plate', 'TST 001'), findsOneWidget);
    expect(row('Receipt number', 'SE-2026-000123'), findsOneWidget);
    final ended = DateTime.parse('2026-12-24T07:34:00Z').toLocal();
    expect(row('Date', DriverDates.dayMonthYear(ended)), findsOneWidget);
    expect(row('Ended at', DriverDates.time(ended)), findsOneWidget);
    expect(row('Minutes', '16 min'), findsOneWidget);
    expect(row('Distance', '9.4 km'), findsOneWidget);
    // The picture's group and order: Date, Ended at, Minutes, Distance,
    // Passenger.
    final tops = [
      for (final title in [
        'Date',
        'Ended at',
        'Minutes',
        'Distance',
        'Passenger',
      ])
        // The row's title (this rider is named "Passenger" too).
        tester.getTopLeft(find.text(title).first).dy,
    ];
    expect([...tops]..sort(), tops);
    final last = InMemoryWaybillRepository.instance.last!;
    expect(last.fare, '40,00 kr');
    expect(last.riderFare, '54,00 kr');
    expect(last.waitingFee, isNull);
    expect(last.driverName, 'Test Åkare');
    await CompletionJournal.settle();
    final history = await PrefsTripHistoryRepository().list();
    expect(history.single.fare, '40,00 kr');
    expect(history.single.cashCollected, '54,00 kr');
    // Price audit 2026-11-14 gap 13: live, no balance worked out on the
    // phone (40 − 54); only the server's owedToMovera would give one.
    expect(history.single.cashBalance, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  // G32: the server's `commission` on the finished trip reaches the record
  // through _withMoney. Decision 319 (owner 2026-12-23): the waybill opened
  // from the finish screen shows only the server's fare, what the rider
  // pays.
  testWidgets('the finished trip\'s waybill shows the server\'s fare, no '
      "Movera's fee", (tester) async {
    await openCashSheet(tester);
    await tester.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    for (
      var i = 0;
      i < 80 && find.byType(DriverRideCompleted).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(find.byType(DriverRideCompleted), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    final last = InMemoryWaybillRepository.instance.last!;
    expect(last.commission, '14,00 kr');

    final open = find.byKey(const ValueKey<String>('ride-completed-waybill'));
    await tester.ensureVisible(open);
    await tester.tap(open);
    await frames(tester, 20);
    final sheet = find.byKey(const ValueKey<String>('waybill-live-trip'));
    expect(sheet, findsOneWidget);
    Finder on(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(on("Movera's fee"), findsNothing);
    expect(on('14,00 kr'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('waybill-fare'))).data,
      last.riderFare,
    );
    expect(last.riderFare, '54,00 kr');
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
