// Shared pieces for the turns repairs (A2-2): a made-up road and answers
// in the shape GET /routes/driving sends, read through the app's own route
// service. Places are invented numbers, no real address.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/routing/road_route_service.dart';

typedef Json = Map<String, dynamic>;

const _north = 1 / 111195.0, _east = 1 / 57270.0;

/// A point [n] metres north and [e] metres east of a fixed corner.
GeoPoint at(double n, double e) => GeoPoint(59 + n * _north, 18 + e * _east);

List<double> _lngLat(GeoPoint p) => [p.longitude, p.latitude];

/// One step in the route server's shape.
Json step(
  String type,
  GeoPoint where, {
  String? modifier,
  String name = '',
  double distance = 0,
  int? exit,
  num? bearingBefore,
  num? bearingAfter,
}) => {
  'name': name,
  'distance': distance,
  'geometry': {
    'type': 'LineString',
    'coordinates': [_lngLat(where), _lngLat(where)],
  },
  'maneuver': {
    'type': type,
    'location': _lngLat(where),
    'modifier': ?modifier,
    'exit': ?exit,
    'bearing_before': ?bearingBefore,
    'bearing_after': ?bearingAfter,
  },
};

/// An answer of GET /routes/driving. [routedBy] null leaves the word out
/// (today's server); [source] null leaves `source` out.
Json answer(
  List<GeoPoint> line, {
  List<Json> steps = const [],
  String? source = 'stored',
  String? routedBy,
  double? distance,
  double duration = 600,
}) {
  var length = 0.0;
  for (var i = 1; i < line.length; i++) {
    length += line[i - 1].distanceMetersTo(line[i]);
  }
  return {
    'code': 'Ok',
    'routes': [
      {
        'distance': distance ?? length,
        'duration': duration,
        'geometry': {
          'type': 'LineString',
          'coordinates': [for (final p in line) _lngLat(p)],
        },
        'legs': steps.isEmpty
            ? <Json>[]
            : [
                {'steps': steps},
              ],
      },
    ],
    'waypoints': <Json>[],
    'source': ?source,
    'routedBy': ?routedBy,
  };
}

/// The answer the server sends with no road line (source estimate).
Json noLine({String? routedBy}) => {
  'code': 'Ok',
  'routes': [
    {
      'distance': 0,
      'duration': 0,
      'geometry': {'type': 'LineString', 'coordinates': <List<double>>[]},
      'legs': <Json>[],
    },
  ],
  'waypoints': <Json>[],
  'source': 'estimate',
  'routedBy': ?routedBy,
};

/// The app's own route service, answering from [answers] in turn (the last
/// one again once they are used up). [asked] counts the requests.
class Server {
  Server(this.answers);

  List<Json> answers;
  int asked = 0;

  late final RoadRouteService routes = RoadRouteService(
    api: ApiClient(
      client: MockClient((_) async {
        final body =
            answers[asked < answers.length ? asked : answers.length - 1];
        asked++;
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.movera.test'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

/// The made-up road: north 300 m, then right (east) 700 m.
final corner = at(300, 0);
final roadLine = [at(0, 0), at(150, 0), corner, at(300, 350), at(300, 700)];
final goal = at(300, 700);

/// Its steps: head out, turn right onto a street, arrive.
List<Json> roadSteps({String name = 'Storgatan'}) => [
  step('depart', at(0, 0), distance: 300),
  step('turn', corner, modifier: 'right', name: name, distance: 700),
  step('arrive', goal, modifier: 'right'),
];
