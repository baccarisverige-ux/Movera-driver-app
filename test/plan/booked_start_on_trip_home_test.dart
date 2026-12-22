import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

class _Gps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() async => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    accuracyMeters: 5,
    measuredAt: DateTime.now(),
  );

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// L-BOOKED-START-SILENT (order M6): "Start now" on a booked ride while the
/// app knows of a trip only went back to Home and said nothing. Now it says
/// why, with the words that exist (tr.schedStartOnTrip), and starts nothing.
void main() {
  testWidgets('a trip is known: the tap says why, nothing starts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
    InMemoryWaybillRepository.instance.reset();
    ScheduledRideStore.reset();
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    final now = DateTime.now().toUtc();
    final pickupAt = now.add(const Duration(minutes: 50));
    var refused = false;
    final newStart = now.add(const Duration(hours: 2));
    final posts = <String>[];
    Map<String, Object?> row() => {
      'tripId': 'trp_booked',
      'version': 5,
      'scheduledAt': pickupAt.toIso8601String(),
      'categoryId': 'economy',
      'rideType': 'normal',
      'pickup': {'address': 'Sergels torg', 'lat': 59.33, 'lng': 18.06},
      'dropoff': {'address': 'Medborgarplatsen', 'lat': 59.31, 'lng': 18.07},
      'stops': 0,
      'distanceMeters': 8000,
      'durationSeconds': 1080,
      'earnings': {'amountMinor': 14943, 'currency': 'SEK'},
      'status': 'accepted',
      'mustBeOnlineAt':
          (refused ? newStart : now.subtract(const Duration(minutes: 10)))
              .toIso8601String(),
      'reservation': {
        'leaveAt': now.add(const Duration(minutes: 30)).toIso8601String(),
        'driveSeconds': 600,
      },
    };
    final client = MockClient.streaming((request, _) async {
      http.StreamedResponse json(Object body, [int status = 200]) =>
          http.StreamedResponse(
            Stream.value(utf8.encode(jsonEncode(body))),
            status,
            headers: {'content-type': 'application/json'},
          );
      final path = request.url.path;
      if (request.method == 'POST') posts.add(path);
      switch (path) {
        case '/api/v1/driver/profile':
          return json({
            'driverId': 'd1',
            'onlineStatus': 'online',
            'version': 1,
          });
        case '/api/v1/driver/reservations':
          final scope = request.url.queryParameters['scope'];
          return json({
            'items': [if (scope == 'accepted') row()],
            'nextCursor': null,
          });
        case '/api/v1/driver/reservations/trp_booked/start':
          refused = true;
          return json({
            'code': 'conflict',
            'reason': 'reservation_too_early',
            'message': 'It is too early to start this ride.',
          }, 409);
        case '/api/v1/driver/offers':
          return json({'items': <Object>[], 'nextCursor': null});
        case '/api/v1/driver/location':
          return json({'accepted': 1});
        case '/api/v1/driver/availability':
          return json({
            'driverId': 'd1',
            'onlineStatus': 'online',
            'version': 2,
          });
      }
      return json({'code': 'unavailable'}, 503);
    });
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
      ),
      location: _Gps(),
      locationEvery: const Duration(hours: 1),
    );
    LiveDriverServices.instance = live;
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = DriverSessionController()..setOnline(true);
    live.attach(session);
    await tester.runAsync(
      () => ScheduledRideStore.syncFromServer(live.reservations),
    );
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            navigatorObservers: [driverRouteObserver],
            home: DriverHome(
              sessionController: session,
              dispatchRepository: live.dispatch,
              locationRepository: _Gps(),
              activeRideRepository: MemoryActiveRideRepository(),
            ),
          ),
        ),
      ),
    );
    Future<void> frames(int tenths) async {
      for (var i = 0; i < tenths; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await frames(30);
    final home = tester.element(find.byType(DriverHome));
    Navigator.of(home).push(
      MaterialPageRoute<void>(builder: (_) => const ScheduledRidesScreen()),
    );
    await frames(10);
    await tester.tap(find.text('Accepted').first);
    await frames(6);
    await tester.tap(find.textContaining('Sergels torg').first);
    await frames(10);
    final banner = find.byKey(
      const ValueKey<String>('scheduled-leave-countdown'),
    );
    expect(banner, findsOneWidget);
    // A trip is known to the app (not this booked ride).
    session.beginTrip('trp_other');
    await tester.tap(banner);
    await frames(20);
    expect(
      posts,
      isNot(contains('/api/v1/driver/reservations/trp_booked/start')),
    );
    expect(find.text(tr.schedStartOnTrip), findsOneWidget);
    expect(find.byType(AcceptRide), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await live.dispose();
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
    await frames(20);
  });
}
