// A turn is only shown while the car's own place is good. A place over 50 m
// wide, or 30 seconds without one: the sign the app has for it takes the
// turn's room, also while the server's time is fresh.
import 'package:flutter_test/flutter_test.dart';

import 'turns_kit.dart';

const _sign = 'no_location |  | Location updating… | ';

Roads _roads({required bool turns}) => Roads(
  (car) => answer(
    rest(car),
    steps: turns
        ? [
            step('depart', car, car.distanceMetersTo(corner)),
            step('turn', corner, 1419, modifier: 'right'),
            step('arrive', end, 0),
          ]
        : null,
  ),
);

void main() {
  for (final serverTime in [false, true]) {
    testWidgets('a wide place hides the turn'
        '${serverTime ? ', the server’s time fresh' : ''}', (tester) async {
      final ride = Ride(tester, _roads(turns: true));
      await ride.open();
      await ride.car(north(start, 100));
      if (serverTime) await ride.serverEta();
      expect(ride.bar, 'turn_right | 345 m | Turn right | Road B');

      await ride.car(north(start, 110), wide: 80);
      expect(ride.bar, _sign);

      await ride.car(north(start, 120));
      await ride.frames(60);
      expect(ride.bar, 'turn_right | 325 m | Turn right | Road B');
      await ride.close();
    });
  }

  testWidgets('no place for 31 seconds hides the turn', (tester) async {
    final ride = Ride(tester, _roads(turns: true));
    await ride.open();
    await ride.car(north(start, 100));
    await ride.serverEta();
    await tester.pump(const Duration(seconds: 20));
    expect(ride.bar, startsWith('turn_right | '));
    await tester.pump(const Duration(seconds: 11));
    await ride.frames();
    expect(ride.bar, _sign);

    await ride.car(north(start, 120));
    await ride.frames(60);
    expect(ride.bar, startsWith('turn_right | '));
    await ride.close();
  });

  testWidgets('no turns, no place for 31 seconds: as before', (tester) async {
    final ride = Ride(tester, _roads(turns: false));
    await ride.open();
    await ride.car(north(start, 100));
    await tester.pump(const Duration(seconds: 31));
    await ride.frames();
    expect(ride.bar, 'to_dropoff | 1.8 km | To drop-off | Road C 1');
    await ride.close();
  });
}
