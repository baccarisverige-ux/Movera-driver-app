// Who made the road comes beside `source`. One part of the ride has one plan
// for Ride check: the first road of its maker.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/routing/offer_routes.dart';

import 'turns_kit.dart';

/// A road far around in the west: from the car 3 km west, then to the end.
Map<String, Object?> _around(GeoPoint car, Object? maker) => answer(
  [car, north(start, 180, east: -2900), north(start, 1500, east: -2900), end],
  extra: {'maker': ?maker},
);

Future<Ride> _leaveFirstRoad(
  WidgetTester tester,
  Roads roads,
  Object? next,
) async {
  final ride = Ride(tester, roads);
  await ride.open();
  await ride.car(north(start, 150));
  roads.next = (car) => _around(car, next);
  await ride.car(north(start, 170, east: -90));
  await ride.frames(60);
  expect(roads.asked.length, greaterThan(1));
  return ride;
}

void main() {
  Roads first(Object? maker) =>
      Roads((car) => answer(rest(car), extra: {'maker': ?maker}));

  testWidgets('another maker: its road is the plan', (tester) async {
    final ride = await _leaveFirstRoad(tester, first('google'), 'movera');
    await ride.car(north(start, 180, east: -2900));
    expect(ride.asksWhy, isFalse, reason: 'he drives the road he was given');
    await ride.close();
  });

  testWidgets('the other maker’s next roads are not the plan', (tester) async {
    final ride = await _leaveFirstRoad(tester, first('google'), 'movera');
    // Leaves the new plan too: 3 km to the east, a new road from there.
    ride.roads.next = (car) =>
        answer([car, north(car, 40), end], extra: {'maker': 'movera'});
    await ride.car(north(start, -3000, east: -90));
    expect(ride.asksWhy, isTrue);
    await ride.close();
  });

  testWidgets('back to the first maker: its first road is the plan again', (
    tester,
  ) async {
    final ride = await _leaveFirstRoad(tester, first('google'), 'movera');
    ride.roads.next = (car) => _around(car, 'google');
    await ride.car(north(start, 300, east: -90));
    await ride.frames(60);
    await ride.car(north(start, 180, east: -2900));
    expect(ride.asksWhy, isTrue);
    await ride.close();
  });

  test('the road kept from the offer is Google’s', () {
    addTearDown(OfferRoutes.clear);
    // The example line of Google's polyline format.
    const line = '_p~iF~ps|U_ulLnnqC_mqNvxq`@';
    const from = GeoPoint(38.5, -120.2), to = GeoPoint(43.252, -126.453);
    OfferRoutes.remember([from, to], line);
    expect(OfferRoutes.leg(from, to)?.maker, 'google');
  });

  for (final (name, before, after) in [
    ('the same maker', 'google', 'google'),
    ('no word about it', null, null),
    ('a word that is no text', 7, true),
  ]) {
    testWidgets('$name: the first road stays the plan', (tester) async {
      final ride = await _leaveFirstRoad(tester, first(before), after);
      await ride.car(north(start, 180, east: -2900));
      expect(ride.asksWhy, isTrue);
      await ride.close();
    });
  }
}
