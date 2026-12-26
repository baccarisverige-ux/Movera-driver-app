// A2-2 repair 4: a new ask every 15 s only when the line is our own
// (routedBy "own"); Google's line stays at 90 s. First: a car standing at
// a red light keeps its next turn and never sees "head out" again.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';

import 'turns_fixture.dart';

void main() {
  tearDown(DriverAppTexts.reset);

  Future<List<int>> asksIn60s(Json road) async {
    var clock = DateTime(2026, 12, 26, 12);
    final server = Server([road]);
    addTearDown(server.routes.dispose);
    final nav = NavigationController(
      routeRepository: server.routes,
      now: () => clock,
    )..setStage(ActiveRideStage.onTrip);
    addTearDown(nav.dispose);
    final asked = <int>[];
    for (var s = 0; s < 60; s++) {
      final GeoPoint p = at(s * 2.0, 0);
      nav.setVehicle(DriverLocation(point: p));
      final before = server.asked;
      await nav.ensureRoute(origin: p, destination: goal);
      if (server.asked > before) asked.add(s);
      clock = clock.add(const Duration(seconds: 1));
    }
    return asked;
  }

  test('our own line: a new ask every 15 s', () async {
    final asked = await asksIn60s(
      answer(roadLine, steps: roadSteps(), routedBy: RouteMaker.own),
    );
    expect(asked, [0, 15, 30, 45]);
  });

  test('Google\'s line: no ask before 90 s', () async {
    final asked = await asksIn60s(
      answer(roadLine, routedBy: RouteMaker.google),
    );
    expect(asked, [0]);
  });

  test('a car at a red light keeps its next turn after a refresh', () async {
    var clock = DateTime(2026, 12, 26, 12);
    final standing = at(100, 0);
    final fromCar = answer(
      [standing, corner, at(300, 350), goal],
      steps: [
        step('depart', standing, distance: 200),
        step('turn', corner, modifier: 'right', name: 'Storgatan'),
        step('arrive', goal, modifier: 'right'),
      ],
      routedBy: RouteMaker.own,
    );
    final server = Server([
      answer(roadLine, steps: roadSteps(), routedBy: RouteMaker.own),
      fromCar,
    ]);
    addTearDown(server.routes.dispose);
    final nav = NavigationController(
      routeRepository: server.routes,
      now: () => clock,
    )..setStage(ActiveRideStage.onTrip);
    addTearDown(nav.dispose);
    nav.setVehicle(DriverLocation(point: at(0, 0)));
    await nav.ensureRoute(origin: at(0, 0), destination: goal);
    nav.setVehicle(DriverLocation(point: standing));
    expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.right);
    for (var s = 1; s <= 20; s++) {
      clock = clock.add(const Duration(seconds: 1));
      // The phone sends the same place again; the car does not move.
      nav.setVehicle(
        DriverLocation(point: standing, headingDegrees: s.isEven ? 0 : 2),
      );
      await nav.ensureRoute(origin: standing, destination: goal);
      expect(
        nav.snapshot.banner!.symbol,
        NavigationBannerSymbol.right,
        reason: 'at $s s',
      );
    }
    expect(server.asked, 2);
  });

  test('the first road of a leg still starts with its own head out', () async {
    final server = Server([
      answer(roadLine, steps: roadSteps(), routedBy: RouteMaker.own),
    ]);
    addTearDown(server.routes.dispose);
    final nav = NavigationController(routeRepository: server.routes)
      ..setStage(ActiveRideStage.onTrip);
    addTearDown(nav.dispose);
    nav.setVehicle(DriverLocation(point: at(0, 0)));
    await nav.ensureRoute(origin: at(0, 0), destination: goal);
    expect(nav.route!.instructions.first.type, RouteManeuverType.depart);
  });
}
