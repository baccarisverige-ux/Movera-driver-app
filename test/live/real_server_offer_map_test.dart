import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/routing/road_route_service.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/movera_radar_orb.dart';
import 'package:movera/widgets/offer_route_line.dart';

import '../support/encode_polyline.dart';
import '../widget/home_top_harness.dart';
import 'real_server.dart';

/// No demo: the real Home, signed in to a movera-server on this computer
/// (see [RealServer]); a rider books, and the offer's line is the server's.
void main() {
  final server = RealServer.fromEnvironment();

  for (final road in [true, false]) {
    testWidgets(
      road
          ? "the offer's line is the server's routePolyline, no route call"
          : 'a ride without a stored line: no false straight road',
      (tester) async {
        final home = server!;
        const northWest = [
          GeoPoint(59.33350, 18.06600),
          GeoPoint(59.33700, 18.06200),
          GeoPoint(59.33900, 18.05400),
          GeoPoint(59.34300, 18.04700),
          GeoPoint(59.34500, 18.03900),
        ];
        // Another way round without a line: the app remembers the first road.
        final points = road ? northWest : northWest.reversed.toList();
        final encoded = encodePolyline(points);
        Map<String, Object> place(GeoPoint p, String address) => {
          'address': address,
          'lat': p.latitude,
          'lng': p.longitude,
        };
        const car = GeoPoint(59.3326, 18.0649);
        late LiveDriverServices live;
        await tester.runAsync(() async {
          live = await home.signIn(const StillGps(car));
          await home.noOpenRides();
        });
        LiveDriverServices.instance = live;
        final session = DriverSessionController();
        live.attach(session);
        final routes = RoadRouteService(api: live.api);
        await pumpTop(
          tester,
          bottom: 34,
          home: Builder(
            builder: (_) => DriverHome(
              sessionController: session,
              dispatchRepository: live.dispatch,
              routeRepository: routes,
              locationRepository: const StillGps(car),
            ),
          ),
        );
        await tester.tap(find.byType(MoveraRadarOrb).last);
        await realUntil(tester, () => live.presence.serverOnline, 'online');
        await realTime(tester, 20);
        home.asked.clear();

        await tester.runAsync(
          () => home.book(
            pickup: place(points.first, 'Storgatan 1, Stockholm'),
            dropoff: place(points.last, 'Hamngatan 2, Stockholm'),
            road: road ? encoded : null,
          ),
        );
        CustomGoogleMap map() =>
            tester.widget<CustomGoogleMap>(find.byType(CustomGoogleMap));
        await realUntil(
          tester,
          () => map().markers!.any((m) => m.markerId.value == 'radar_pickup'),
          'the offer on the map',
        );
        await realTime(tester, 30);
        final line = map().polylines!.where(OfferRouteLine.isCore);
        final asked = home.asked.where((a) => a.contains('/routes/'));
        if (road) {
          expect(line.single.points, [
            for (final p in points) LatLng(p.latitude, p.longitude),
          ]);
          expect(asked, isEmpty);
        } else {
          expect(line, isEmpty);
          expect(asked, hasLength(1));
        }
        expect(tester.takeException(), isNull);

        await tester.runAsync(home.noOpenRides);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(live.presence.goOffline);
        await tester.pump(const Duration(seconds: 30));
        unawaited(live.dispose());
        await realTime(tester, 5);
        await tester.pump(const Duration(minutes: 2));
        LiveDriverServices.instance = null;
      },
      skip: server == null,
    );
  }
}
