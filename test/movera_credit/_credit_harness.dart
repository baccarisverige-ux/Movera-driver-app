import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';

/// Contract v0.18.209 (`contract.json#moveraCredit`, Rules
/// plan/LANE-B-JOB1-STEPS-S2.md D-4): a live pay-in-car trip with a
/// discount Movera pays. The fixture is the approved mockup
/// (plan/mockups/lane-b-driver-trip-end.png): fare 250 kr, credit 50 kr,
/// collect 200 kr, the driver earns 250 kr.
Map<String, dynamic> sek(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

http.Response jsonAnswer(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// The CompletePreview of the server branch claude/lane-b-credit-s
/// (finish.ts previewBody): cashDue = total − moveraCredit − wallet part
/// (the SERVER's sum; [cashDue] sets another answer). The app only shows
/// these numbers.
Map<String, dynamic> creditPreview({
  required String id,
  required int total,
  required int credit,
  required int driverTotal,
  int wallet = 0,
  int? cashDue,
}) => {
  'previewId': id,
  'tripId': 'live-trip',
  'total': sek(total),
  'cashDue': sek(cashDue ?? total - credit - wallet),
  'driverEarnings': sek(driverTotal),
  'driverTotal': sek(driverTotal),
  'earlyEnd': false,
  'fareLines': const [],
  if (credit > 0) 'moveraCredit': sek(credit),
};

http.Response priceChanged(Map<String, dynamic> fresh) => jsonAnswer(409, {
  'code': 'conflict',
  'message': 'The price changed. Collect the new amount.',
  'requestId': 'r',
  'retryable': false,
  'reason': 'price_changed',
  'preview': fresh,
});

class CreditHarness {
  CreditHarness() {
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add(request);
      if (path.endsWith('/events')) return http.Response('', 503);
      if (request.method == 'GET' && path == '/api/v1/trips/live-trip') {
        return jsonAnswer(200, trip);
      }
      if (request.method == 'GET' &&
          path == '/api/v1/driver/trips/live-trip/complete-preview') {
        return preview();
      }
      if (request.method == 'POST' &&
          path == '/api/v1/trips/live-trip/complete') {
        if (completeAnswers.isNotEmpty) return completeAnswers.removeAt(0)();
        return jsonAnswer(200, {
          ...trip,
          'status': 'completed',
          'version': 10,
          'driverTotal': sek(25000),
        });
      }
      if (request.method == 'GET' && path == '/api/v1/driver/profile') {
        return jsonAnswer(200, {
          'driverId': 'drv_1',
          'accountStatus': 'active',
          'version': 4,
          'firstName': 'Test',
          'lastName': 'Åkare',
        });
      }
      return jsonAnswer(404, {'code': 'not_found', 'message': 'No.'});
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
      location: NoGps(),
    );
    LiveDriverServices.instance = live;
    account = DriverAccountSession(repository: DriverAccountRepository(api));
  }

  final requests = <http.Request>[];
  late final LiveDriverServices live;
  late final DriverAccountSession account;

  /// The trip as the server keeps it: the credit was fixed at Start trip
  /// (`trips.movera_credit_minor`, contract `moveraCredit.fixedAtStart`);
  /// the in-trip `cashToCollect` is the server's fare − wallet − credit
  /// (server projection.ts), shown as sent.
  Map<String, dynamic> trip = {
    'tripId': 'live-trip',
    'status': 'in_trip',
    'version': 8,
    'paymentMethod': 'cash',
    'fare': sek(25000),
    'driverEarnings': sek(25000),
    'cashToCollect': sek(20000),
    'moveraCredit': sek(5000),
  };

  late http.Response Function() preview = () => jsonAnswer(
    200,
    creditPreview(id: 'cpv_1', total: 25000, credit: 5000, driverTotal: 25000),
  );
  final completeAnswers = <http.Response Function()>[];

  /// The phone has no network: the request never reaches the server.
  static http.Response offline() =>
      throw http.ClientException('Failed host lookup');

  List<Map> get completeBodies => [
    for (final r in requests.where((r) => r.url.path.endsWith('/complete')))
      jsonDecode(r.body) as Map,
  ];

  Future<void> dispose() async {
    LiveDriverServices.instance = null;
    await live.dispose();
  }

  static Future<void> frames(WidgetTester tester, [int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Opens the trip on board and taps Finish trip → Collect cash.
  Future<void> openCashSheet(WidgetTester tester) async {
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
              fare: '250,00 kr',
              riderFare: '250,00 kr',
              paidByCash: true,
              cashToCollect: '250,00 kr',
              category: 'Economy',
              matchedVia: WaybillRecord.moveraRadarSource,
              pickupAddress: 'Sergels torg',
              pickupArea: '',
              pickupPosition: const LatLng(59.3326, 18.0649),
              dropoffAddress: 'Klockarvägen 37, Södertälje',
              dropoffPosition: const LatLng(59.2411, 17.6031),
              locationRepository: NoGps(),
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
  }

  static Future<void> finish(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey<String>('cash-complete-ride')));
    await frames(tester, 40);
  }

  static Finder inCase(String text) => find.descendant(
    of: find.byKey(const ValueKey<String>('cash-collect-case')),
    matching: find.text(text),
  );

  static Finder inCredit(String text) => find.descendant(
    of: find.byKey(const ValueKey<String>('cash-collect-credit')),
    matching: find.text(text),
  );

  static Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }
}

class NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
