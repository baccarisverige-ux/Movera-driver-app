import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/presentation/driver/home/components/reservation_route_map.dart';
import 'package:movera/widgets/custom_google_map.dart';

import '../../integration_test/headless_map_platform.dart';

/// Join (ANSWERS-G 02:17): ReservationRouteMap takes an optional line
/// colour; without one the route keeps the app's route colours.
const _route = [
  GeoPoint(59.30, 18.00),
  GeoPoint(59.31, 18.01),
  GeoPoint(59.32, 18.03),
  GeoPoint(59.33, 18.04),
];

final _request = ReservationRequestPreview(
  category: 'Comfort',
  fare: '120 kr',
  pickupLabel: 'Pickup',
  pickupAddress: 'Stockholm',
  dropoffAddress: 'Solna',
  pickupTime: '08:15',
  pickupDay: 'Today',
  tripMinutes: 20,
  tripKm: 5,
  pickup: const GeoPoint(59.30, 18.00),
  dropoff: const GeoPoint(59.33, 18.04),
);

Future<Set<Polyline>> _lines(WidgetTester tester, {Color? colour}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ReservationRouteMap(
          request: _request,
          route: _route,
          lineColor: colour,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  return tester
      .widget<CustomGoogleMap>(find.byType(CustomGoogleMap))
      .polylines!;
}

void main() {
  setUp(() {
    final original = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
  });

  testWidgets('with a line colour every piece of the route has it', (
    tester,
  ) async {
    final lines = await _lines(tester, colour: const Color(0xFF058CFF));
    expect(lines, isNotEmpty);
    expect(lines.map((l) => l.color).toSet(), {const Color(0xFF058CFF)});
  });

  testWidgets('without one the route keeps its colours', (tester) async {
    final lines = await _lines(tester);
    expect(lines.map((l) => l.color).toSet().length, greaterThan(1));
  });
}
