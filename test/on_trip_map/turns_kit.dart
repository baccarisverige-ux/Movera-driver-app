// The driver's ride with a fake server behind it, for the turns tests: the
// real trip screen, the real reading of `GET /routes/driving`, made-up roads.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show GoogleMapsFlutterPlatform;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/routing/road_route_service.dart';
import 'package:movera/core/safety/demo_safety_alert_repository.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_log.dart';
import 'package:movera/core/safety/ride_check_services.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// North from [start] to [corner] (445 m), then east to [end] (1,419 m).
const start = GeoPoint(59.3000, 18.0000);
const corner = GeoPoint(59.3040, 18.0000);
const end = GeoPoint(59.3040, 18.0250);

/// [meters] north of [from], and [east] metres beside it.
GeoPoint north(GeoPoint from, double meters, {double east = 0}) => GeoPoint(
  from.latitude + meters / 111195,
  from.longitude + east / (111195 * .5105),
);

typedef Step = Map<String, Object?>;

Step step(
  String type,
  GeoPoint at,
  double meters, {
  String? modifier,
  String name = 'Road B',
  int? exit,
  num? before,
  num? after,
}) => {
  'distance': meters,
  'name': name,
  'maneuver': {
    'type': type,
    'modifier': ?modifier,
    'exit': ?exit,
    'bearing_before': ?before,
    'bearing_after': ?after,
    'location': [at.longitude, at.latitude],
  },
};

/// The answer of `GET /routes/driving`. No [steps]: `legs` is empty, as the
/// server sends it today. [extra]: more fields beside `source`.
Map<String, Object?> answer(
  List<GeoPoint> line, {
  String source = 'google',
  List<Step>? steps,
  double seconds = 360,
  Map<String, Object?> extra = const {},
}) {
  var meters = 0.0;
  for (var i = 1; i < line.length; i++) {
    meters += line[i - 1].distanceMetersTo(line[i]);
  }
  return {
    'code': 'Ok',
    'source': source,
    ...extra,
    'waypoints': <Object>[],
    'routes': [
      {
        'distance': meters,
        'duration': seconds,
        'geometry': {
          'type': 'LineString',
          'coordinates': [
            for (final p in line) [p.longitude, p.latitude],
          ],
        },
        'legs': [
          if (steps != null) {'steps': steps},
        ],
      },
    ],
  };
}

/// The rest of the road from [car], as the server cuts it.
List<GeoPoint> rest(GeoPoint car) => [
  car,
  if (car.latitude < corner.latitude - .00001) corner,
  const GeoPoint(59.3040, 18.0120),
  end,
];

/// Answers every ask with [next], and counts them.
class Roads {
  Roads(this.next);

  Map<String, Object?> Function(GeoPoint car) next;
  final asked = <GeoPoint>[];

  late final service = RoadRouteService(
    api: ApiClient(
      client: MockClient((request) async {
        final from = request.url.pathSegments.last.split(';').first.split(',');
        final car = GeoPoint(double.parse(from[1]), double.parse(from[0]));
        asked.add(car);
        return http.Response(jsonEncode(next(car)), 200);
      }),
      baseUri: Uri.parse('https://api.movera.test'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

class Gps implements DriverLocationRepository {
  final _fixes = StreamController<DriverLocation>.broadcast();
  DriverLocation _last = _fix(start);

  static DriverLocation _fix(GeoPoint at, {double wide = 5}) => DriverLocation(
    point: at,
    measuredAt: DateTime.now(),
    accuracyMeters: wide,
  );

  GeoPoint get place => _last.point;

  void at(GeoPoint point, {double wide = 5}) =>
      _fixes.add(_last = _fix(point, wide: wide));

  @override
  Future<DriverLocation> getCurrentPosition() async => _last;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      _fixes.stream;
}

/// The trip screen, on the way to the drop-off [end].
class Ride {
  Ride(this.tester, this.roads);

  final WidgetTester tester;
  final Roads roads;
  final gps = Gps();
  final realtime = MemoryDriverRealtime();
  final _alerts = DemoSafetyAlertRepository();
  var now = DateTime.now();
  var _sequence = 10;

  static const tripId = 'turns-trip';

  Future<void> open() async {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    WaybillStore.reset();
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    final rules = DriverOfferRules.current;
    DriverOfferRules.current = const DriverOfferRules(
      autoOffline: false,
      exclusiveWhileDriving: false,
    );
    final config = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: false,
      externalRouting: true,
      skipAccountActivation: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      radarSound: false,
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      GoogleMapsFlutterPlatform.instance = maps;
      DriverOfferRules.current = rules;
      DriverRuntimeConfig.current = config;
      WaybillStore.reset();
      tester.view.reset();
      _alerts.dispose();
      realtime.dispose();
      roads.service.dispose();
    });
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: AcceptRide(
            tripId: tripId,
            initialStage: ActiveRideStage.onTrip,
            dropoffAddress: 'Road C 1, Town',
            dropoffPosition: LatLng(end.latitude, end.longitude),
            locationRepository: gps,
            routeRepository: roads.service,
            realtime: realtime,
            rideCheck: RideCheckServices(
              alerts: _alerts,
              log: MemoryRideCheckLog(),
              rules: const RideCheckRules(longStop: false),
              now: () => now,
              launch: (_) async => true,
            ),
          ),
        ),
      ),
    );
    await frames();
  }

  Future<void> frames([int count = 12]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// The car drives to [point], at most 60 m and one second at a time: a
  /// longer way between two places is held back as a jump of the GPS.
  Future<void> car(GeoPoint point, {double wide = 5}) async {
    final from = gps.place;
    final parts = (from.distanceMetersTo(point) / 60).ceil().clamp(1, 1000);
    for (var i = 1; i <= parts; i++) {
      now = now.add(const Duration(seconds: 1));
      gps.at(
        GeoPoint(
          from.latitude + (point.latitude - from.latitude) * i / parts,
          from.longitude + (point.longitude - from.longitude) * i / parts,
        ),
        wide: wide,
      );
      await frames(4);
    }
  }

  /// The server's own time and way left, fresh.
  Future<void> serverEta({int legVersion = 1}) async {
    realtime.publish(
      DriverRealtimeEvent(
        tripId: tripId,
        kind: DriverRealtimeKind.location,
        sequence: ++_sequence,
        at: DateTime.now(),
        eta: TripEta(
          etaSeconds: 240,
          distanceMeters: 1200,
          target: 'dropoff',
          at: DateTime.now(),
          source: 'google',
          legVersion: legVersion,
        ),
      ),
    );
    await frames(4);
  }

  /// What the black top shows: picture | above | big words | under.
  String get bar {
    final top = tester.widget<RideTopRoad>(find.byType(RideTopRoad));
    final icon = find
        .descendant(
          of: find.byType(RideTopRoad),
          matching: find.byWidgetPredicate(
            (w) => '${w.key}'.contains('ride-top-icon-'),
          ),
        )
        .evaluate()
        .map(
          (e) => '${e.widget.key}'
              .replaceAll(RegExp(r"[\[\]<>']"), '')
              .replaceFirst('ride-top-icon-', ''),
        )
        .join('+');
    return [icon, top.above, top.title, top.under].join(' | ');
  }

  /// The metres behind the top's words.
  int? get meters => tester
      .widget<AdaptiveTripIsland>(find.byType(AdaptiveTripIsland))
      .banner
      ?.distanceMeters
      ?.round();

  bool get asksWhy =>
      find.byKey(const ValueKey('ride-check-card')).evaluate().isNotEmpty;

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }
}
