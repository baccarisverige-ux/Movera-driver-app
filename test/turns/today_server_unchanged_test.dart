// A2-2 guard: while the server sends no steps and no `routedBy` (today's
// server, routes.ts sends `legs: []`), the trip bar, the rhythm of asks and
// Ride Check stay exactly as on 0258bf67. Green before every repair and
// after all of them.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_detector.dart';

import 'turns_fixture.dart';

void main() {
  tearDown(DriverAppTexts.reset);

  Future<(NavigationController, Server)> start(
    List<Json> answers, {
    DateTime Function()? now,
  }) async {
    final server = Server(answers);
    final nav = NavigationController(routeRepository: server.routes, now: now)
      ..setStage(ActiveRideStage.onTrip)
      ..setVehicle(DriverLocation(point: at(0, 0)));
    await nav.ensureRoute(origin: at(0, 0), destination: goal);
    return (nav, server);
  }

  test('no steps: the bar shows the way to the point, never a turn', () async {
    final (nav, server) = await start([answer(roadLine)]);
    for (final p in [at(50, 0), at(200, 0), at(300, 100), at(300, 600)]) {
      nav.setVehicle(DriverLocation(point: p));
      final banner = nav.snapshot.banner!;
      expect(banner.symbol, NavigationBannerSymbol.arrive);
      expect(banner.primary, tr.navToPoint(tr.navDropOffLower));
      expect(banner.instruction, isNull);
      expect(banner.roadName, isNull);
      expect(banner.status, isNull);
      expect(
        banner.distanceLabel,
        RouteInstructionCopy.toPoint(banner.distanceMeters!),
      );
    }
    expect(nav.route!.source, 'stored');
    expect(nav.route!.instructions, isEmpty);
    nav.dispose();
    server.routes.dispose();
  });

  test('a poor position: the same words as today, hidden by a fresh '
      'server time', () async {
    final (nav, server) = await start([answer(roadLine)]);
    nav.setVehicle(DriverLocation(point: at(100, 0)));
    nav.keepLastKnown();
    final banner = nav.snapshot.banner!;
    expect(banner.status, tr.locationUpdatingEllipsis);
    expect(banner.distanceLabel, tr.locationUpdatingEllipsis);
    expect(banner.symbol, NavigationBannerSymbol.arrive);
    final withEta = NavigationRouteStatus.bannerWithServerEta(banner, '4 min')!;
    expect(withEta.status, isNull);
    expect(withEta.distanceLabel, '4 min');
    nav.dispose();
    server.routes.dispose();
  });

  test('the slow refresh stays at 90 s', () async {
    var clock = DateTime(2026, 12, 26, 12);
    final (nav, server) = await start([answer(roadLine)], now: () => clock);
    expect(server.asked, 1);
    for (var s = 1; s <= 100; s++) {
      clock = clock.add(const Duration(seconds: 1));
      nav.setVehicle(DriverLocation(point: at(s * 1.0, 0)));
      await nav.ensureRoute(origin: at(s * 1.0, 0), destination: goal);
      expect(server.asked, s < 90 ? 1 : 2, reason: 'at $s s');
    }
    nav.dispose();
    server.routes.dispose();
  });

  test('an answer with no line keeps the line on screen', () async {
    var clock = DateTime(2026, 12, 26, 12);
    final (nav, server) = await start([
      answer(roadLine),
      noLine(),
    ], now: () => clock);
    final before = nav.route!.points;
    clock = clock.add(const Duration(seconds: 91));
    nav.setVehicle(DriverLocation(point: at(20, 0)));
    await nav.ensureRoute(origin: at(20, 0), destination: goal);
    expect(server.asked, 2);
    expect(nav.route!.points, before);
    expect(nav.status, isNull);
    nav.dispose();
    server.routes.dispose();
  });

  test('Ride Check: the first line of a leg stays the plan', () {
    final detector = RideCheckDetector(rules: RideCheckRules.defaults);
    final start = DateTime(2026, 12, 26, 12);
    detector.startTrip(start);
    final first = [at(0, 0), at(10000, 0)];
    final later = [at(0, 3000), at(10000, 3000)];
    detector.planLeg('leg', first, 900, wholeTrip: true);
    detector.planLeg('leg', later, 900, wholeTrip: true);
    RideCheckEvent? asked;
    for (var s = 0; s <= 20 && asked == null; s += 2) {
      asked = detector.observe(
        at(100.0 + s * 10, 3000),
        start.add(Duration(minutes: 1, seconds: s)),
      );
    }
    expect(asked?.trigger, RideCheckTrigger.offRoute);
  });
}
