// A2-2 repair 3: an answer without steps from the SAME maker does not wipe
// the steps for the same goal while the car is on the road. From ANOTHER
// maker the old steps go at once, also when the answer has no line.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';

import 'turns_fixture.dart';

void main() {
  tearDown(DriverAppTexts.reset);

  final withSteps = answer(
    roadLine,
    steps: roadSteps(),
    routedBy: RouteMaker.own,
  );

  Future<NavigationController> follow(Json next) async {
    final server = Server([withSteps, next]);
    addTearDown(server.routes.dispose);
    final nav = NavigationController(routeRepository: server.routes)
      ..setStage(ActiveRideStage.onTrip)
      ..setVehicle(DriverLocation(point: at(0, 0)));
    addTearDown(nav.dispose);
    await nav.ensureRoute(origin: at(0, 0), destination: goal);
    nav.setVehicle(DriverLocation(point: at(100, 0)));
    expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.right);
    await nav.retryRoute();
    expect(server.asked, 2);
    return nav;
  }

  test('same maker, a line without steps: the turn stays', () async {
    final nav = await follow(answer(roadLine, routedBy: RouteMaker.own));
    expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.right);
    expect(nav.snapshot.banner!.roadName, 'Storgatan');
    expect(nav.route!.instructions, isNotEmpty);
  });

  test('same maker, no line: the line and the turn stay', () async {
    final nav = await follow(noLine(routedBy: RouteMaker.own));
    expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.right);
  });

  test(
    'another maker with a line (Google): the old steps go at once',
    () async {
      final nav = await follow(answer(roadLine, routedBy: RouteMaker.google));
      expect(nav.route!.instructions, isEmpty);
      expect(nav.route!.routedBy, RouteMaker.google);
      expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.arrive);
    },
  );

  test('another maker without a line (none): the old steps go, the line '
      'stays', () async {
    final nav = await follow(noLine(routedBy: RouteMaker.none));
    expect(nav.route!.instructions, isEmpty);
    expect(nav.route!.points, hasLength(roadLine.length));
    expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.arrive);
    expect(nav.snapshot.banner!.roadName, isNull);
  });

  test('Google without a line: the old steps go too', () async {
    final nav = await follow(noLine(routedBy: RouteMaker.google));
    expect(nav.route!.instructions, isEmpty);
    expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.arrive);
  });

  test('off the road: the new line is taken, without steps', () async {
    final server = Server([
      withSteps,
      answer([at(0, 200), goal], routedBy: RouteMaker.own),
    ]);
    addTearDown(server.routes.dispose);
    final nav = NavigationController(routeRepository: server.routes)
      ..setStage(ActiveRideStage.onTrip)
      ..setVehicle(DriverLocation(point: at(0, 0)));
    addTearDown(nav.dispose);
    await nav.ensureRoute(origin: at(0, 0), destination: goal);
    nav.setVehicle(DriverLocation(point: at(100, 200)));
    expect(nav.snapshot.offRoute, isTrue);
    await nav.ensureRoute(origin: at(100, 200), destination: goal, force: true);
    expect(nav.route!.points, hasLength(2));
    expect(nav.route!.instructions, isEmpty);
  });
}
