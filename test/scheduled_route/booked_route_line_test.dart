import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/core/routing/offer_routes.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/presentation/driver/home/components/reservation_route_map.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/booked_route_marks.dart';
import 'package:movera/widgets/custom_google_map.dart';

import '../../integration_test/headless_map_platform.dart';

/// v0.18.179 (contract.json#reservationRouteLine; owner 2026-11-28 "map must
/// show the REAL route", 18:44 "Build the scheduled-route fix NOW"): the
/// Bokade resor card and Bokningsdetaljer draw the stored Google route
/// (DriverReservation.routePolyline), never a straight line, never a drawn
/// curve, and never ask GET /routes/driving. No stored route: pins only.
///
/// Ängsgatan 5 -> Templaregatan 1, Södertälje (28 road points).
const _line =
    'qjghJgupjB_@m@q@~@k@|@m@d@i@Ck@u@u@sAs@qAm@eAy@s@_Aa@aAW_A[s@s@e@iAi@cAy@e@cAQaAUw@u@i@kA]sAu@m@y@Hm@`@k@w@_@iA';

Map<String, dynamic> _row({String? polyline}) => {
  'tripId': 'trp_sdt',
  'version': 3,
  'scheduledAt': '2026-11-29T09:00:00Z',
  'categoryId': 'economy',
  'rideType': 'normal',
  'pickup': {
    'address': 'Ängsgatan 5, Södertälje',
    'lat': 59.18905,
    'lng': 17.62148,
  },
  'dropoff': {
    'address': 'Templaregatan 1, Södertälje',
    'lat': 59.19579,
    'lng': 17.62614,
  },
  'stops': 0,
  'distanceMeters': 1400,
  'durationSeconds': 360,
  'earnings': {'amountMinor': 9500, 'currency': 'SEK'},
  'driverTotal': {'amountMinor': 11000, 'currency': 'SEK'},
  'status': 'accepted',
  'mustBeOnlineAt': '2026-11-29T08:00:00Z',
  'canStartAt': '2026-11-29T08:00:00Z',
  'routePolyline': ?polyline,
};

final List<String> _asked = [];

Future<void> _sync(WidgetTester tester, {String? polyline}) async {
  _asked.clear();
  final live = LiveReservations(
    api: ApiClient(
      client: MockClient((request) async {
        _asked.add(request.url.path);
        final accepted = request.url.query.contains('accepted');
        return http.Response(
          jsonEncode({
            'items': [if (accepted) _row(polyline: polyline)],
            'nextCursor': null,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
    ),
  );
  await tester.runAsync(() => ScheduledRideStore.syncFromServer(live));
}

Future<void> _openList(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const MaterialApp(home: ScheduledRidesScreen()));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text('Accepted').first);
  await tester.pump(const Duration(milliseconds: 600));
}

CustomPainter _cardPainter(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find
        .descendant(
          of: find.byKey(const ValueKey<String>('scheduled-card-route')),
          matching: find.byType(CustomPaint),
        )
        .first,
  );
  return paint.painter!;
}

List<Object?> _painterPoints(CustomPainter p) =>
    (p as dynamic).points as List<Object?>;

void main() {
  setUp(() {
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    DemoReservations.reset();
    ScheduledRideStore.reset();
  });

  test(
    'the list row keeps DriverReservation.routePolyline and hands it to the card',
    () {
      final r = ServerReservation.fromJson(_row(polyline: _line));
      expect(r.routePolyline, _line);
      final preview = r.toPreview(
        dayWord: (_) => 'Today',
        pickupLabel: (t) => t,
      );
      expect(preview.routePolyline, _line);
      expect(bookedRoutePoints(preview), hasLength(28));
      expect(ServerReservation.fromJson(_row()).routePolyline, isNull);
    },
  );

  testWidgets(
    'card: draws the stored polyline (28 road points), not a drawn curve',
    (tester) async {
      await _sync(tester, polyline: _line);
      await _openList(tester);
      final points = _painterPoints(_cardPainter(tester));
      expect(points, decodeGooglePolyline(_line));
      expect(points.length, 28);
      expect(_asked.where((p) => p.contains('/routes/')), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('card: no stored route = no line (pins only)', (tester) async {
    await _sync(tester);
    await _openList(tester);
    expect(_painterPoints(_cardPainter(tester)), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'details: the Google map draws the stored route, never a 2-point straight line, no route request',
    (tester) async {
      await _sync(tester, polyline: _line);
      await _openList(tester);
      await tester.tap(find.textContaining('Ängsgatan 5').first);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      final map = tester.widget<ReservationRouteMap>(
        find.byType(ReservationRouteMap),
      );
      expect(map.route, decodeGooglePolyline(_line));
      final google = tester.widget<CustomGoogleMap>(
        find.byType(CustomGoogleMap),
      );
      final drawn = <LatLng>{for (final l in google.polylines!) ...l.points};
      expect(drawn.length, greaterThan(2));
      expect(_asked.where((p) => p.contains('/routes/')), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'details: no stored route = the two pins only, no polyline at all',
    (tester) async {
      await _sync(tester);
      await _openList(tester);
      await tester.tap(find.textContaining('Ängsgatan 5').first);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      final google = tester.widget<CustomGoogleMap>(
        find.byType(CustomGoogleMap),
      );
      expect(google.polylines, isEmpty);
      final map = tester.widget<ReservationRouteMap>(
        find.byType(ReservationRouteMap),
      );
      expect(map.route, isEmpty);
      expect(map.markerIcon, isNotNull, reason: 'black and white pins');
      expect(_asked.where((p) => p.contains('/routes/')), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'full route screen from Bokningsdetaljer: stored line, B/W address marks',
    (tester) async {
      await _sync(tester, polyline: _line);
      await _openList(tester);
      await tester.tap(find.textContaining('Ängsgatan 5').first);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(
        find.byKey(const ValueKey<String>('scheduled-route-open')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final page = tester.widget<ReservationRouteMapPage>(
        find.byType(ReservationRouteMapPage),
      );
      expect(page.bookedMarks, isTrue);
      final details = find.byKey(const ValueKey('reservation-route-details'));
      expect(
        find.descendant(
          of: details,
          matching: find.byType(BookedRouteMarkIcon),
        ),
        findsNWidgets(2),
      );
      final maps = tester.widgetList<ReservationRouteMap>(
        find.byType(ReservationRouteMap),
      );
      expect(maps.last.route, decodeGooglePolyline(_line));
      expect(_asked.where((p) => p.contains('/routes/')), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('address marks are black and white (no green ring, no red pin)', () {
    const dir = 'lib/presentation/driver/scheduled rides';
    for (final f in [
      'scheduled_rides_cards.dart',
      'scheduled_rides_details.dart',
    ]) {
      final src = File('$dir/$f').readAsStringSync();
      expect(
        src.contains('BookedRouteMarkIcon(RouteMarkKind.pickup)'),
        isTrue,
        reason: f,
      );
      expect(
        src.contains('BookedRouteMarkIcon(RouteMarkKind.dropoff)'),
        isTrue,
        reason: f,
      );
      expect(src.contains('AppAssets.solarMapPoint'), isFalse, reason: f);
      expect(src.contains('_RoutePreviewPainter('), isFalse, reason: f);
    }
  });
}
