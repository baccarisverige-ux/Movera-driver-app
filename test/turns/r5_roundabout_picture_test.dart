// A2-2 repair 5: the roundabout arrow stays the same from the way in to the
// way out. The existing drawing, from the real angle; no new drawing. The
// way-out step carries the angle and exit number of its way in.
// P9's real answers: map data (c) OpenStreetMap contributors.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/routing/osrm_route_parser.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top.dart';

import 'turns_fixture.dart';

String _picture(RouteInstruction i) => RideTopIcons.roundabout(
  NavigationBanner(
    primary: '',
    distanceLabel: '',
    symbol: i.symbol,
    exitNumber: i.exitNumber,
    exitAngleDegrees: i.exitAngleDegrees,
  ),
  i.exitNumber,
).$1;

void main() {
  test('a made-up roundabout: the way out keeps the way in\'s arrow', () {
    final route =
        answer(
              roadLine,
              steps: [
                step('depart', at(0, 0)),
                step(
                  'roundabout',
                  at(150, 0),
                  modifier: 'right',
                  exit: 2,
                  bearingBefore: 0,
                  bearingAfter: 90,
                ),
                step(
                  'exit roundabout',
                  at(170, 10),
                  modifier: 'right',
                  bearingBefore: 300,
                  bearingAfter: 0,
                ),
                step('arrive', goal),
              ],
            )['routes'][0]
            as Json;
    final steps = const OsrmRouteParser().parseInstructions(route);
    final entry = steps[1], exit = steps[2];
    expect(entry.exitAngleDegrees, 0);
    expect(exit.exitAngleDegrees, entry.exitAngleDegrees);
    expect(exit.exitNumber, entry.exitNumber);
    expect(_picture(exit), _picture(entry));
  });

  test('P9\'s real answers: no picture changes inside a circle', () {
    final files =
        Directory('test/route_server/answers')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(files, hasLength(60));
    var ways = 0;
    final changes = <String>[];
    for (final file in files) {
      final route =
          (jsonDecode(file.readAsStringSync()) as Json)['routes'][0] as Json;
      final steps = const OsrmRouteParser().parseInstructions(route);
      RouteInstruction? entry;
      for (final s in steps) {
        if (s.type == RouteManeuverType.roundabout ||
            s.type == RouteManeuverType.rotary) {
          entry = s;
        } else if (s.type == RouteManeuverType.exitRoundabout ||
            s.type == RouteManeuverType.exitRotary) {
          if (entry != null) {
            ways++;
            if (_picture(s) != _picture(entry)) {
              changes.add(
                '${file.uri.pathSegments.last}: ${_picture(entry)} then '
                '${_picture(s)}',
              );
            }
          }
          entry = null;
        } else if (s.type != RouteManeuverType.continueStraight &&
            s.type != RouteManeuverType.notification &&
            s.type != RouteManeuverType.newName) {
          entry = null;
        }
      }
    }
    expect(ways, greaterThan(300));
    expect(changes, isEmpty, reason: '${changes.length} of $ways');
  });
}
