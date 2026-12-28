import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/road_route_service.dart';

/// The turns on the trip's top come from the steps of the server's road
/// (`routes[0].legs[].steps[]`), and from nothing else: the same road with no
/// steps shows only how far the drop-off is.
const _start = GeoPoint(59.3000, 18.0000);
const _corner = GeoPoint(59.3040, 18.0000);
const _end = GeoPoint(59.3040, 18.0250);

Map<String, Object?> _step(
  String type,
  GeoPoint at,
  double meters, [
  String? modifier,
]) => {
  'distance': meters,
  'name': 'Road B',
  'maneuver': {
    'type': type,
    'modifier': ?modifier,
    'location': [at.longitude, at.latitude],
  },
};

String _answer({required bool steps}) => jsonEncode({
  'code': 'Ok',
  'source': 'stored',
  'waypoints': <Object>[],
  'routes': [
    {
      'distance': 1864,
      'duration': 360,
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          for (final p in [_start, _corner, _end]) [p.longitude, p.latitude],
        ],
      },
      'legs': [
        if (steps)
          {
            'steps': [
              _step('depart', _start, 445),
              _step('turn', _corner, 1419, 'right'),
              _step('arrive', _end, 0),
            ],
          },
      ],
    },
  ],
});

Future<NavigationBanner> _bannerFor({required bool steps}) async {
  final routes = RoadRouteService(
    api: ApiClient(
      client: MockClient(
        (_) async => http.Response(_answer(steps: steps), 200),
      ),
      baseUri: Uri.parse('https://api.movera.test'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
  final navigation = NavigationController(routeRepository: routes)
    ..setStage(ActiveRideStage.onTrip)
    ..setVehicle(
      DriverLocation(
        point: const GeoPoint(59.3005, 18.0000),
        headingDegrees: 0,
        measuredAt: DateTime.now(),
        accuracyMeters: 5,
      ),
    );
  addTearDown(navigation.dispose);
  addTearDown(routes.dispose);
  await navigation.ensureRoute(origin: _start, destination: _end);
  return navigation.snapshot.banner!;
}

void main() {
  test('with steps: the next turn and how far it is', () async {
    final banner = await _bannerFor(steps: true);
    expect(banner.symbol, NavigationBannerSymbol.right);
    expect(banner.distanceMeters, closeTo(389, 5));
  });

  test('no steps: no turn, only the way left to the drop-off', () async {
    final banner = await _bannerFor(steps: false);
    expect(banner.symbol, NavigationBannerSymbol.arrive);
    expect(banner.distanceMeters, closeTo(1809, 15));
  });
}
