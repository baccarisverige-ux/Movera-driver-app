import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/scheduled/preferred_areas.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';
import 'package:movera/presentation/driver/scheduled%20rides/preferred_areas.dart';
import 'package:movera/presentation/driver/scheduled%20rides/ride_look.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/movera_page.dart';

import '../../integration_test/headless_map_platform.dart';
import 'design_pages_harness.dart';

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// Scheduled rides, its details and its cancel sheet in the new design
/// (approved pictures wsch3, wsd1 and wall3 no. 16), on a live build. The
/// taps still ask the server for the same things.
void main() {
  setUpAll(loadDesignFonts);

  final asked = <String>[];
  late List<Map<String, dynamic>> open;
  late List<Map<String, dynamic>> taken;

  Map<String, dynamic> row(
    String id, {
    required int minutes,
    required String category,
    required String type,
    required String pickup,
    required String dropoff,
    required int metres,
    required int seconds,
    required int ore,
  }) {
    final now = DateTime.now();
    final at = DateTime(
      now.year,
      now.month,
      now.day,
      23,
      59,
    ).add(Duration(minutes: minutes)).toUtc().toIso8601String();
    return {
      'tripId': id,
      'version': 1,
      'scheduledAt': at,
      'categoryId': category,
      'rideType': type,
      'pickup': {'address': pickup, 'lat': 59.18905, 'lng': 17.62148},
      'dropoff': {'address': dropoff, 'lat': 59.19579, 'lng': 17.62614},
      'distanceMeters': metres,
      'durationSeconds': seconds,
      'earnings': {'amountMinor': ore, 'currency': 'SEK'},
      'driverTotal': {'amountMinor': ore, 'currency': 'SEK'},
      'status': 'requested',
      'mustBeOnlineAt': at,
      'canStartAt': at,
      'routePolyline':
          'qjghJgupjB_@m@q@~@k@|@m@d@i@Ck@u@u@sAs@qAm@eAy@s@_Aa@aAW_A[s@s@e@iAi@cAy@e@cAQaAUw@u@i@kA]sAu@m@y@Hm@`@k@w@_@iA',
    };
  }

  setUp(() {
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    asked.clear();
    ScheduledRideStore.reset();
    PreferredAreasStore.saved.value = const [];
    taken = [];
    open = [
      row(
        'r1',
        minutes: 0,
        category: 'comfort',
        type: 'airport',
        pickup: 'Example Street 12, Södertälje',
        dropoff: 'Arlanda, Terminal 5',
        metres: 48000,
        seconds: 2520,
        ore: 41200,
      ),
      row(
        'r2',
        minutes: 600,
        category: 'premium',
        type: 'airport',
        pickup: 'Arlanda, Terminal 4',
        dropoff: 'Central Station, Stockholm',
        metres: 42000,
        seconds: 2280,
        ore: 48694,
      ),
      row(
        'r3',
        minutes: 1200,
        category: 'economy',
        type: 'normal',
        pickup: 'Example Road 3, Stockholm',
        dropoff: 'Solna centrum, Solna',
        metres: 9400,
        seconds: 1020,
        ore: 9506,
      ),
    ];
    final client = MockClient((request) async {
      final path = request.url.path.replaceFirst('/api/v1', '');
      asked.add('${request.method} $path');
      if (path == '/driver/reservations') {
        return http.Response(
          jsonEncode({
            'items': request.url.query.contains('accepted') ? taken : open,
            'nextCursor': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.method == 'POST') {
        return http.Response(
          '{}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"code":"not_found","message":"No."}', 404);
    });
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final origin = Uri.parse('https://api.example.test');
    LiveDriverServices.instance = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
  });
  tearDown(() {
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
  });

  Future<GlobalKey> show(WidgetTester t) async {
    final live = LiveDriverServices.instance!.reservations;
    await t.runAsync(() => ScheduledRideStore.syncFromServer(live));
    final key = await pumpDesignPage(t, const ScheduledRidesScreen());
    await t.runAsync(() async {
      for (final car in ['car_sedan', 'car_van']) {
        await precacheImage(
          AssetImage('assets/images/cars/$car.webp'),
          t.element(find.byType(ScheduledRidesScreen)),
        );
      }
    });
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    return key;
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  testWidgets('the list as in wsch3', (t) async {
    final key = await show(t);
    await designShot(t, key, 'wsch3-built');
    expect(find.byType(MoveraPage), findsOneWidget);
    expect(find.byType(PreferredAreasButton), findsOneWidget);
    expect(find.byKey(const ValueKey('scheduled-airport-to')), findsOneWidget);
    expect(find.text('Comfort · 48 km · 42 min'), findsOneWidget);
    // wsch3: the first card begins at 600 px, 40 px from the side.
    final card = t.getTopLeft(
      find.byKey(const ValueKey('scheduled-card-route')).first,
    );
    expect(card.dx, closeTo(13, .1));
    expect(card.dy, closeTo(600 / 3.069, 2.5));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the details as in wsd1; Accept still claims it at the server', (
    t,
  ) async {
    final key = await show(t);
    await t.tap(find.text('Arlanda, Terminal 5'));
    await settle(t);
    expect(find.text('Reservation details'), findsOneWidget);
    expect(find.text('Good to know'), findsOneWidget);
    await designShot(t, key, 'wsd1-built');
    await t.tap(find.text('Accept  •  412,00 kr'));
    await settle(t);
    expect(asked, contains('POST /driver/reservations/r1/accept'));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the cancel reasons as in wall3 no. 16; the cancel still goes to '
      'the server', (t) async {
    taken = [open.removeAt(0)..['status'] = 'accepted'];
    final key = await show(t);
    await t.tap(find.text('Accepted'));
    await settle(t);
    await t.tap(find.text('Arlanda, Terminal 5'));
    await settle(t);
    await t.tap(find.widgetWithText(MoveraButton, 'Cancel reservation'));
    await settle(t);
    expect(find.text('Why are you cancelling?'), findsOneWidget);
    expect(find.byKey(const ValueKey('scheduled-cancel-rules')), findsOne);
    MoveraButton next() =>
        t.widget(find.widgetWithText(MoveraButton, 'Continue'));
    expect(next().onTap, isNull, reason: 'no reason chosen yet');
    await t.tap(find.byType(MoveraCheckRow).at(1));
    await settle(t);
    expect(next().onTap, isNotNull);
    await designShot(t, key, 'wall3-16-built');
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await settle(t);
    expect(find.text('Cancel this reservation?'), findsOneWidget);
    await designShot(t, key, 'cancel-confirm-built');
    await t.tap(
      find.descendant(
        of: find.byType(MoveraSheet),
        matching: find.widgetWithText(MoveraButton, 'Cancel reservation'),
      ),
    );
    await settle(t);
    expect(
      asked.where((a) => a.startsWith('POST /driver/reservations/r1/')),
      hasLength(1),
    );
    await t.pumpWidget(const SizedBox());
  });

  test('an airport ride says its way only when one address names it', () {
    ReservationRequestPreview ride(
      String from,
      String to, {
      ScheduledRideKind? kind = ScheduledRideKind.airport,
    }) => ReservationRequestPreview(
      kind: kind,
      category: 'Comfort',
      fare: '',
      pickupLabel: '',
      pickupAddress: from,
      dropoffAddress: to,
      pickupTime: '07:40',
      pickupDay: 'Today',
      tripMinutes: 20,
      tripKm: 9,
      pickup: const GeoPoint(59.3, 18),
      dropoff: const GeoPoint(59.4, 18),
    );
    expect(
      airportWayOf(ride('Example Street 1', 'Bromma flygplats')),
      AirportWay.to,
    );
    expect(airportWayOf(ride('Arlanda, Terminal 4', 'Solna')), AirportWay.from);
    expect(airportWayOf(ride('Arlanda', 'Bromma flygplats')), isNull);
    expect(airportWayOf(ride('Cityterminalen', 'Solna')), isNull);
    expect(
      airportWayOf(ride('Arlanda', 'Solna', kind: ScheduledRideKind.normal)),
      isNull,
      reason: 'the server says it is no airport ride',
    );
    expect(airportWayOf(null), isNull);
  });
}
