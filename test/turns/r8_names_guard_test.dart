// A2-2 repair 8, the names guard (owner: "We don't need name in Arabic.
// It's French or English or Swedish only."): a name with letters outside
// the Latin script is not shown; the turn and the distance stay.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/osrm_route_parser.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';

import 'turns_fixture.dart';

final _notLatin = RegExp(r'[^\P{L}\p{Script=Latin}]', unicode: true);

RouteInstruction _turnNamed(String name, {String? towards}) {
  final s = step('turn', corner, modifier: 'right', name: name, distance: 700);
  if (towards != null) s['destinations'] = towards;
  final route = answer(roadLine, steps: [s])['routes'][0] as Json;
  return const OsrmRouteParser().parseInstructions(route).single;
}

void main() {
  tearDown(DriverAppTexts.reset);

  for (final name in const [
    'Storgatan',
    'Ångströmvägen',
    "Rue de l'Église",
    'Avenue Habib Bourguiba',
    'Boulevard du 7 Novembre 1987',
  ]) {
    test('kept: $name', () {
      final turn = _turnNamed(name);
      expect(turn.roadName, name);
      expect(turn.text, contains(name));
    });
  }

  for (final name in const [
    'شارع الحبيب بورقيبة',
    'Avenue Habib Bourguiba شارع الحبيب بورقيبة',
    'Улица Ленина',
  ]) {
    test('not shown: $name', () {
      final turn = _turnNamed(name);
      expect(turn.roadName, isNull);
      expect(_notLatin.hasMatch(turn.text), isFalse, reason: turn.text);
      expect(turn.type, RouteManeuverType.turn);
      expect(turn.distanceMeters, 700);
    });
  }

  test('a place it leads to, in Arabic letters, is not shown', () {
    final turn = _turnNamed('Storgatan', towards: 'Tunis, تونس');
    expect(turn.destinations, isNull);
    expect(turn.towards, isEmpty);
  });

  test('on the bar: the turn and its distance, no name', () async {
    final server = Server([
      answer(
        roadLine,
        steps: roadSteps(name: 'شارع الحبيب بورقيبة'),
        routedBy: RouteMaker.own,
      ),
    ]);
    addTearDown(server.routes.dispose);
    final nav = NavigationController(routeRepository: server.routes)
      ..setStage(ActiveRideStage.onTrip)
      ..setVehicle(DriverLocation(point: at(0, 0)));
    addTearDown(nav.dispose);
    await nav.ensureRoute(origin: at(0, 0), destination: goal);
    nav.setVehicle(DriverLocation(point: at(100, 0)));
    final banner = nav.snapshot.banner!;
    expect(banner.symbol, NavigationBannerSymbol.right);
    expect(banner.distanceMeters, closeTo(200, 2));
    expect(banner.roadName, isNull);
    for (final text in [banner.primary, banner.instruction ?? '']) {
      expect(_notLatin.hasMatch(text), isFalse, reason: text);
    }
  });
}
