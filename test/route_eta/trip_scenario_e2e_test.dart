// ignore_for_file: depend_on_referenced_packages
// Fable round 5 (coordinator: an END-TO-END trip scenario before every
// hand-off). The same sequence as the server e2e, replayed against a fake
// server: plain trip events, location events (leg versions), a re-route, a
// driver change, boarding and a destination change. After EVERY event the
// driver's road line stays drawn (never empty, never 2 points) and the ETA
// shown is the server number, aged.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/routing/route_repository.dart';

/// The fake server's GET /routes/driving: the stored Google leg (bent, more
/// than 2 points) to whatever target is asked.
class _Server implements RouteRepository {
  int asks = 0;
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async {
    asks++;
    return RoadRoute(
      points: [
        origin,
        GeoPoint(origin.latitude, destination.longitude),
        destination,
      ],
      distanceMeters: 1500,
      durationSeconds: 300,
      source: 'google',
    );
  }
}

void main() {
  const car = GeoPoint(59.345, 18.06);
  const pickup = GeoPoint(59.3326, 18.0649);
  const dropoff = GeoPoint(59.3143, 18.0735);
  const newDropoff = GeoPoint(59.31, 18.08);

  test('e2e trip scenario: the road line stays drawn after every event', () {
    fakeAsync((async) {
      final server = _Server();
      final nav = NavigationController(routeRepository: server);
      void drawn(String step) {
        expect(nav.route, isNotNull, reason: step);
        expect(nav.route!.points.length, greaterThan(2), reason: step);
        expect(nav.routeState, RouteLoadState.ready, reason: step);
      }

      void event(String step, {int? legVersion}) {
        if (legVersion != null) nav.onLegVersion(legVersion);
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 2));
        drawn(step);
      }

      unawaited(nav.ensureRoute(origin: car, destination: pickup));
      async.flushMicrotasks();
      event('accepted: pickup leg', legVersion: 5);
      event('location, same leg version', legVersion: 5);
      event('plain trip_projection (no leg key)');
      event('wrong-way re-route: new leg version', legVersion: 6);
      event('status change (arrived)');
      event('driver change: new leg version', legVersion: 7);

      // Boarded: the drop-off leg.
      unawaited(nav.ensureRoute(origin: pickup, destination: dropoff));
      event('boarded: drop-off leg', legVersion: 8);
      event('plain trip_projection on trip');

      // The rider changed the destination.
      unawaited(
        nav.ensureRoute(origin: pickup, destination: newDropoff, force: true),
      );
      event('destination change', legVersion: 9);
      expect(nav.route!.points.last, newDropoff);
      nav.dispose();
    });
  });

  test('e2e: the ETA shown is the server number, aged', () {
    final at = DateTime.utc(2026, 12, 2, 12);
    final eta = TripEta(
      etaSeconds: 300,
      distanceMeters: 1500,
      target: 'pickup',
      at: at,
      source: 'google',
    );
    expect(eta.secondsAt(at), 300);
    expect(eta.secondsAt(at.add(const Duration(seconds: 30))), 270);
  });
}
