// L-LATE-OLD-ROAD (job 17): an older road answer that lands after a newer
// one is dropped. The moved pickup (another place) is proven in
// test/g5/g5_trip_screen_test.dart (LIVE-11B). Here: the SAME place asked
// twice (a server re-route, a new leg version), answers out of order.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/routing/route_repository.dart';

class _Held implements RouteRepository {
  final answers = <Completer<RoadRoute>>[];
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) {
    final answer = Completer<RoadRoute>();
    answers.add(answer);
    return answer.future;
  }
}

RoadRoute _road(GeoPoint bend, GeoPoint to, int meters) => RoadRoute(
  points: [const GeoPoint(59.3, 18), bend, to],
  distanceMeters: meters.toDouble(),
  durationSeconds: meters / 10,
);

void main() {
  const origin = GeoPoint(59.3, 18);
  const place = GeoPoint(59.32, 18);
  const oldBend = GeoPoint(59.31, 18.01);
  const newBend = GeoPoint(59.31, 17.99);

  test('same place, a forced re-ask in flight: the older answer landing '
      'last is dropped', () async {
    final repo = _Held();
    final nav = NavigationController(routeRepository: repo);
    addTearDown(nav.dispose);
    nav.setVehicle(const DriverLocation(point: origin));
    final first = nav.ensureRoute(origin: origin, destination: place);
    final second = nav.ensureRoute(
      origin: origin,
      destination: place,
      force: true,
    );
    expect(repo.answers, hasLength(2));
    repo.answers[1].complete(_road(newBend, place, 2000));
    await second;
    expect(nav.route!.points[1], newBend);
    repo.answers[0].complete(_road(oldBend, place, 1500));
    await first;
    expect(nav.route!.points[1], newBend, reason: 'the old road is dropped');
    expect(nav.route!.distanceMeters, 2000);
  });

  test('same place, a late old failure does not wipe the newer road', () async {
    final repo = _Held();
    final nav = NavigationController(routeRepository: repo);
    addTearDown(nav.dispose);
    nav.setVehicle(const DriverLocation(point: origin));
    final first = nav.ensureRoute(origin: origin, destination: place);
    final second = nav.ensureRoute(
      origin: origin,
      destination: place,
      force: true,
    );
    repo.answers[1].complete(_road(newBend, place, 2000));
    await second;
    repo.answers[0].completeError(TimeoutException('late'));
    await first;
    expect(nav.routeState, RouteLoadState.ready);
    expect(nav.route!.points[1], newBend);
  });

  test('server re-route while a road is on its way: the answer of the old '
      'leg is followed by a new ask, whose road wins', () async {
    final repo = _Held();
    final nav = NavigationController(routeRepository: repo);
    addTearDown(nav.dispose);
    nav.setVehicle(const DriverLocation(point: origin));
    nav.onLegVersion(1);
    final first = nav.ensureRoute(origin: origin, destination: place);
    nav.onLegVersion(2);
    repo.answers[0].complete(_road(oldBend, place, 1500));
    await first;
    for (var i = 0; i < 5 && repo.answers.length < 2; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(repo.answers, hasLength(2), reason: 'the new leg is asked');
    repo.answers[1].complete(_road(newBend, place, 2000));
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(nav.route!.points[1], newBend);
  });
}
