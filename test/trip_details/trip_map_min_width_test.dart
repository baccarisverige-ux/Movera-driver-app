import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// The fit the trip page's small map asks for.
class _Map extends HeadlessMapPlatform {
  LatLngBounds? fitted;

  @override
  Future<void> moveCamera(CameraUpdate u, {required int mapId}) async {
    if (u is CameraUpdateNewLatLngBounds) fitted = u.bounds;
  }

  @override
  Future<void> animateCamera(CameraUpdate u, {required int mapId}) =>
      moveCamera(u, mapId: mapId);
}

Map<String, dynamic> _ride({required double toLat, required double toLng}) => {
  'tripId': 'trp_short',
  'status': 'completed',
  'kind': 'live',
  'booked': false,
  'categoryId': 'comfort',
  'createdAt': '2026-12-21T11:58:00',
  'endedAt': '2026-12-21T12:01:00',
  'pickup': {'address': 'Exempelgatan 1', 'lat': 59.3293, 'lng': 18.0686},
  'dropoff': {'address': 'Exempelgatan 1', 'lat': toLat, 'lng': toLng},
  'stops': <Object>[],
  'summary': {
    'currency': 'SEK',
    'earnings': {'amountMinor': 300, 'currency': 'SEK'},
    'lines': <Object>[],
  },
};

/// Metres between two corners of the box, north-south and east-west.
(double, double) _span(LatLngBounds b) {
  const perDegree = 111320.0;
  final mid = (b.southwest.latitude + b.northeast.latitude) / 2;
  return (
    (b.northeast.latitude - b.southwest.latitude) * perDegree,
    (b.northeast.longitude - b.southwest.longitude) *
        perDegree *
        math.cos(mid * math.pi / 180),
  );
}

/// L-RIDES-CARD-MAP-TOO-CLOSE, the driver's same place (night jobs
/// 2026-12-24, row 3B): the trip page's small map of a very short ride
/// (the same address at both ends) was fitted to a box of a few metres,
/// so it showed one grey band. The box has a lowest width now, as the
/// rider's Activity map (rider 489227f5).
void main() {
  late GoogleMapsFlutterPlatform previous;
  late _Map maps;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    previous = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = maps = _Map();
  });
  tearDown(() => GoogleMapsFlutterPlatform.instance = previous);

  Future<LatLngBounds?> fitOf(WidgetTester t, Map<String, dynamic> j) async {
    final details = DriverTripDetails.tryParse(j)!;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TripDetailsMapCard(details: details, path: Future.value()),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    return maps.fitted;
  }

  testWidgets('the same address at both ends: not one grey band', (t) async {
    final b = await fitOf(t, _ride(toLat: 59.3293, toLng: 18.0686));
    expect(b, isNotNull);
    final (ns, ew) = _span(b!);
    expect(ns, greaterThanOrEqualTo(299.9));
    expect(ew, greaterThanOrEqualTo(299.9));
  });

  testWidgets('a normal ride keeps its own box', (t) async {
    final b = await fitOf(t, _ride(toLat: 59.3600, toLng: 18.0010));
    expect(b!.southwest.latitude, closeTo(59.3293, 1e-9));
    expect(b.northeast.latitude, closeTo(59.3600, 1e-9));
    expect(b.southwest.longitude, closeTo(18.0010, 1e-9));
    expect(b.northeast.longitude, closeTo(18.0686, 1e-9));
  });
}
