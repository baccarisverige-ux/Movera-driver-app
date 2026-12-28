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
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_active_trip.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';

/// Contract v0.18.223 `cardPayments.driverApp`: on a trip whose
/// paymentMethod is card / apple_pay / google_pay the driver sees "Paid by
/// card – collect nothing" on the collect sheet and the finished ride, and
/// the ride list and the receipt name the card method.
///
/// The REAL flow: the server's own trip (GET /trips/{id}, paymentMethod
/// apple_pay, cashToCollect 0) is read by LiveActiveTrip, opened by
/// AcceptRide.fromPersisted, finished with the trip's own slide, then the
/// finished screen, its waybill (receipt) and the History ride list.
///
/// Fails before: a card trip finished straight from the slide with no
/// collect sheet, the finished screen and receipt said "In app" and
/// History stored "Card" for Apple Pay.
void main() {
  late LiveDriverServices live;
  late ApiClient api;
  late List<http.Request> requests;
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  Map<String, dynamic> trip(String method, String status, int version) => {
    'tripId': 'card-trip',
    'status': status,
    'version': version,
    'paymentMethod': method,
    'paymentStatus': 'authorized',
    'categoryId': 'economy',
    'rider': {'firstName': 'Sara', 'rating': 4.9},
    'pickup': {'lat': 59.3326, 'lng': 18.0649, 'address': 'Sergels torg'},
    'dropoff': {'lat': 59.3380, 'lng': 18.0700, 'address': 'Odengatan 1'},
    'fare': money(10000),
    'driverTotal': money(8000),
    'driverEarnings': money(8000),
    'cashToCollect': money(0),
  };

  late String method;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    InMemoryWaybillRepository.instance.reset();
    requests = [];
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
          'activeTripId': 'card-trip',
        });
      }
      if (request.method == 'GET' && path == '/api/v1/trips/card-trip') {
        return json(200, trip(method, 'in_trip', 8));
      }
      if (request.method == 'GET' &&
          path == '/api/v1/driver/trips/card-trip/complete-preview') {
        return json(200, {
          'previewId': 'cpv_card',
          'tripId': 'card-trip',
          'total': money(10000),
          'cashDue': money(0),
          'driverEarnings': money(8000),
          'earlyEnd': false,
          'fareLines': const [],
        });
      }
      if (request.method == 'POST' &&
          path == '/api/v1/trips/card-trip/complete') {
        return json(200, {
          ...trip(method, 'completed', 9),
          'paymentStatus': 'captured',
        });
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

  for (final (wire, name) in [
    ('apple_pay', 'Apple Pay'),
    ('card', 'Card'),
    ('google_pay', 'Google Pay'),
  ]) {
    testWidgets('real flow: a server $wire trip (cashToCollect 0) says '
        '"Paid by card – collect nothing" on the collect sheet and the '
        'finished ride; the ride list names $name', (tester) async {
      method = wire;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = DriverSessionController(initialOnline: true);
      addTearDown(session.dispose);

      // The server's own trip, as Home restores it.
      final found = await tester.runAsync(
        () => LiveActiveTrip(api: api).fetch(),
      );
      expect(found, isNotNull);
      final ride = found!.ride;
      expect(ride.paymentMethod, wire);
      expect(ride.paidByCash, isFalse);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: AcceptRide.fromPersisted(
              ride,
              locationRepository: _NoGps(),
              activeRideRepository: MemoryActiveRideRepository(),
              sessionController: session,
              waybillRepository: InMemoryWaybillRepository.instance,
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

      // The trip's own finish: the slide on the last leg.
      final action = find.byKey(
        const ValueKey<String>('active-ride-primary-action'),
      );
      await tester.ensureVisible(action);
      await holdRideButton(tester, action);
      await frames(tester, 12);

      // 1. The collect sheet: paid by card, no cash to take.
      expect(
        find.byKey(const ValueKey<String>('cash-collect-sheet')),
        findsOneWidget,
      );
      expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('cash-collect-case')),
        findsNothing,
      );
      // Nothing completed before the driver finishes on the sheet.
      expect(requests.where((r) => r.url.path.endsWith('/complete')), isEmpty);

      await tester.tap(
        find.byKey(const ValueKey<String>('cash-complete-ride')),
      );
      for (
        var i = 0;
        i < 80 && find.byType(DriverRideCompleted).evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 25));
      }
      await tester.pump(const Duration(milliseconds: 1200));

      // 2. The finished ride.
      expect(find.byType(DriverRideCompleted), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('ride-completed-paid-by-card')),
        findsOneWidget,
      );
      expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
      expect(find.text(name), findsOneWidget);
      expect(find.text(tr.inApp), findsNothing);
      final complete = requests.where((r) => r.url.path.endsWith('/complete'));
      expect(complete, hasLength(1));
      expect(
        (jsonDecode(complete.single.body) as Map).containsKey('cashCollected'),
        isFalse,
      );

      // 3. The receipt keeps the card method; decision 319 (owner
      // 2026-12-23): the waybill has no payment line.
      final open = find.byKey(const ValueKey<String>('ride-completed-waybill'));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await frames(tester, 20);
      expect(InMemoryWaybillRepository.instance.last!.paymentMethod, wire);
      final page = find.byKey(const ValueKey<String>('waybill-card-trip'));
      expect(page, findsOneWidget);
      expect(
        find.descendant(of: page, matching: find.text(tr.payment)),
        findsNothing,
      );
      expect(
        find.descendant(of: page, matching: find.text(name)),
        findsNothing,
      );

      // 4. History keeps the method; the ride list names it.
      await tester.runAsync(CompletionJournal.settle);
      final history = await tester.runAsync(
        () => PrefsTripHistoryRepository().list(),
      );
      expect(history!.single.paymentMethod, wire);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      LiveDriverServices.instance = null;
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: DriverRideHistory(loadHistory: () async => history),
          ),
        ),
      );
      await frames(tester, 20);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('card-trip')),
          matching: find.textContaining('· $name'),
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}
