// A2-2 repair 1: one leg, one maker of the line. The server says who made
// the line (`routedBy`: google, own, none). A leg's plan for Ride Check is
// its first line; when the maker changes within the leg (own to google)
// the plan follows the new line once. Same maker: as today.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_detector.dart';

import 'turns_fixture.dart';

void main() {
  group('the word is read', () {
    for (final (sent, read) in const [
      ('own', 'own'),
      ('google', 'google'),
      ('none', 'none'),
      ('osrm', null),
      ('OWN', null),
      (null, null),
    ]) {
      test('routedBy $sent', () async {
        final server = Server([answer(roadLine, routedBy: sent)]);
        final route = await server.routes.drivingRoute(
          origin: at(0, 0),
          destination: goal,
        );
        expect(route.routedBy, read);
        expect(route.source, 'stored');
        server.routes.dispose();
      });
    }

    test('also on an answer with no line', () async {
      final server = Server([noLine(routedBy: RouteMaker.none)]);
      final route = await server.routes.drivingRoute(
        origin: at(0, 0),
        destination: goal,
      );
      expect(route.points, isEmpty);
      expect(route.routedBy, RouteMaker.none);
      expect(route.approximate, isTrue);
      server.routes.dispose();
    });
  });

  final start = DateTime(2026, 12, 26, 12);
  final ownLine = [at(0, 0), at(10000, 0)];
  final googleLine = [at(0, 3000), at(10000, 3000)];

  RideCheckEvent? driveAlong(RideCheckDetector detector, double east) {
    RideCheckEvent? asked;
    for (var s = 0; s <= 30 && asked == null; s += 2) {
      asked = detector.observe(
        at(100.0 + s * 10, east),
        start.add(Duration(minutes: 1, seconds: s)),
      );
    }
    return asked;
  }

  RideCheckDetector detector() =>
      RideCheckDetector(rules: RideCheckRules.defaults)..startTrip(start);

  test('own then google within a leg: the car on the new line is not '
      'asked', () {
    final d = detector()
      ..planLeg('leg', ownLine, 900, wholeTrip: true, maker: RouteMaker.own)
      ..planLeg(
        'leg',
        googleLine,
        900,
        wholeTrip: true,
        maker: RouteMaker.google,
      );
    expect(driveAlong(d, 3000), isNull);
  });

  test('the plan follows only once: a later own line does not move it '
      'back', () {
    final d = detector()
      ..planLeg('leg', ownLine, 900, wholeTrip: true, maker: RouteMaker.own)
      ..planLeg(
        'leg',
        googleLine,
        900,
        wholeTrip: true,
        maker: RouteMaker.google,
      )
      ..planLeg('leg', ownLine, 900, wholeTrip: true, maker: RouteMaker.own);
    expect(driveAlong(d, 3000), isNull);
  });

  test('the same maker: the first line stays the plan, a real detour is '
      'asked', () {
    final d = detector()
      ..planLeg('leg', ownLine, 900, wholeTrip: true, maker: RouteMaker.own)
      ..planLeg('leg', googleLine, 900, wholeTrip: true, maker: RouteMaker.own);
    expect(driveAlong(d, 3000)?.trigger, RideCheckTrigger.offRoute);
  });

  test('no maker known (today\'s server): as today', () {
    final d = detector()
      ..planLeg('leg', ownLine, 900, wholeTrip: true)
      ..planLeg(
        'leg',
        googleLine,
        900,
        wholeTrip: true,
        maker: RouteMaker.google,
      );
    expect(driveAlong(d, 3000)?.trigger, RideCheckTrigger.offRoute);
  });

  test('a new leg starts with its own maker', () {
    final d = detector()
      ..planLeg('leg', ownLine, 900, wholeTrip: true, maker: RouteMaker.own)
      ..planLeg(
        'leg',
        googleLine,
        900,
        wholeTrip: true,
        maker: RouteMaker.google,
      )
      ..planLeg('next', ownLine, 900, wholeTrip: false, maker: RouteMaker.own)
      ..planLeg(
        'next',
        googleLine,
        900,
        wholeTrip: false,
        maker: RouteMaker.google,
      );
    expect(driveAlong(d, 3000), isNull);
  });
}
