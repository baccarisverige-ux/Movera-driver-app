// Today's server sends a road and no turns, and does not say who made the
// road. With such answers nothing on the ride may change: what the top says,
// when the road is asked for and when Ride check asks were written down on
// commit 0258bf67, before the repairs for the turns.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';

import 'turns_kit.dart';

void main() {
  testWidgets('today: the top of the ride and Ride check', (tester) async {
    final roads = Roads((car) => answer(rest(car)));
    final ride = Ride(tester, roads);
    await ride.open();
    final seen = <String>[];
    void look(String when) => seen.add('$when: ${ride.bar} (${ride.meters})');

    look('start');
    await ride.car(north(start, 100));
    look('100 m on');
    await ride.car(north(start, 110), wide: 80);
    look('poor place');
    await ride.serverEta();
    look('poor place, server time');
    await ride.car(north(start, 130));
    look('good place, server time');
    // Off the road: a new one is asked, without a line, then with one.
    roads.next = (_) => answer(const [], source: 'estimate');
    await ride.car(north(start, 150, east: 90));
    await ride.frames(60);
    look('off the road, no line');
    roads.next = (car) => answer(rest(car), source: 'stored');
    await ride.car(north(start, 170, east: 95));
    await ride.frames(120);
    look('off the road, a new line');
    await ride.car(north(start, 180, east: 90));
    await ride.frames(60);
    look('on the new line');
    expect(seen, [
      'start: to_dropoff | 1.9 km | To drop-off | Road C 1 (1864)',
      '100 m on: to_dropoff | 1.8 km | To drop-off | Road C 1 (1764)',
      'poor place: no_location |  | Location updating… |  (null)',
      'poor place, server time: to_dropoff | 4 min · 1.2 km | To drop-off | Road C 1 (null)',
      'good place, server time: to_dropoff | 1.7 km | To drop-off | Road C 1 (1734)',
      'off the road, no line: rerouting |  | Recalculating route… |  (null)',
      'off the road, a new line: to_dropoff | 1.7 km | To drop-off | Road C 1 (1710)',
      'on the new line: to_dropoff | 1.7 km | To drop-off | Road C 1 (1699)',
    ]);
    expect(roads.asked, hasLength(3));

    // 3 km beside the first road, on a road of its own: Ride check asks.
    expect(ride.asksWhy, isFalse);
    await ride.car(north(start, 180, east: -1500));
    expect(ride.asksWhy, isFalse);
    await ride.car(north(start, 180, east: -2900));
    expect(ride.asksWhy, isTrue);
    await ride.close();
  });

  test('today: asked at the start and every 90 seconds', () async {
    var now = DateTime.utc(2026, 1, 5, 8);
    final began = now;
    final roads = Roads((car) => answer(rest(car)));
    addTearDown(roads.service.dispose);
    final navigation = NavigationController(
      routeRepository: roads.service,
      now: () => now,
    )..setStage(ActiveRideStage.onTrip);
    addTearDown(navigation.dispose);
    final asks = <int>[];
    for (var second = 0; second < 300; second++) {
      final car = north(start, second * 1.0);
      navigation.setVehicle(DriverLocation(point: car));
      final before = roads.asked.length;
      await navigation.ensureRoute(origin: car, destination: end);
      if (roads.asked.length > before) {
        asks.add(now.difference(began).inSeconds);
      }
      now = now.add(const Duration(seconds: 1));
    }
    expect(asks, [0, 90, 180, 270]);
  });
}
