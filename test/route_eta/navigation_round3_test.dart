// ignore_for_file: depend_on_referenced_packages
// Review round 3 (route-eta-2026-12-01): a leg version that arrives while a
// route request is on its way is not lost; a first "no road line" answer is
// a neutral waiting state, never "Route unavailable".
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/scheduled/smart_gap.dart';

class _Routes implements RouteRepository {
  final responses = <Completer<RoadRoute>>[];
  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) {
    final c = Completer<RoadRoute>();
    responses.add(c);
    return c.future;
  }
}

RoadRoute _road(GeoPoint to) => RoadRoute(
  points: [const GeoPoint(59.3, 18), const GeoPoint(59.305, 18.001), to],
  distanceMeters: 1000,
  durationSeconds: 100,
);

void main() {
  const origin = GeoPoint(59.3, 18);
  const to = GeoPoint(59.31, 18);

  test('a new leg version during a request is asked again after it', () async {
    final repo = _Routes();
    final nav = NavigationController(routeRepository: repo);
    final first = nav.ensureRoute(origin: origin, destination: to);
    expect(repo.responses, hasLength(1));
    nav.onLegVersion(1);
    // A newer version while the first request is still on its way.
    expect(nav.onLegVersion(2), isTrue);
    repo.responses.single.complete(_road(to));
    await first;
    await Future<void>.delayed(Duration.zero);
    expect(repo.responses, hasLength(2), reason: 'the queued re-ask');
    repo.responses.last.complete(_road(to));
    nav.dispose();
  });

  test('a first empty answer is a neutral waiting state', () async {
    final repo = _Routes();
    final nav = NavigationController(routeRepository: repo);
    final first = nav.ensureRoute(origin: origin, destination: to);
    repo.responses.single.complete(
      const RoadRoute(
        points: <GeoPoint>[],
        distanceMeters: 0,
        durationSeconds: 0,
        approximate: true,
      ),
    );
    await first;
    expect(nav.routeState, RouteLoadState.loading);
    expect(nav.status, isNot(contains('unavailable')));
    nav.dispose();
  });

  // Fable round 4: "Route updating…" escalates: after 20 s with no road
  // line the banner offers a retry and the route is asked again.
  test('updating with no road line escalates to retry and re-asks', () {
    fakeAsync((async) {
      final repo = _Routes();
      final nav = NavigationController(routeRepository: repo);
      unawaited(nav.ensureRoute(origin: origin, destination: to));
      repo.responses.single.complete(
        const RoadRoute(
          points: <GeoPoint>[],
          distanceMeters: 0,
          durationSeconds: 0,
          approximate: true,
        ),
      );
      async.flushMicrotasks();
      expect(nav.routeState, RouteLoadState.loading);
      async.elapse(const Duration(seconds: 19));
      expect(repo.responses, hasLength(1));
      async.elapse(const Duration(seconds: 2));
      expect(repo.responses, hasLength(2), reason: 'asked again after 20 s');
      repo.responses.last.complete(
        const RoadRoute(
          points: <GeoPoint>[],
          distanceMeters: 0,
          durationSeconds: 0,
          approximate: true,
        ),
      );
      async.flushMicrotasks();
      expect(nav.routeState, RouteLoadState.failed);
      expect(nav.status, NavigationRouteStatus.unavailableRetry.text);
      // The retry brings the road line.
      unawaited(nav.retryRoute());
      async.flushMicrotasks();
      repo.responses.last.complete(_road(to));
      async.flushMicrotasks();
      expect(nav.routeState, RouteLoadState.ready);
      nav.dispose();
    });
  });

  // Fable round 4: the queued re-ask's own failure is shown (retry), never
  // a silent stale state.
  test('the queued re-ask failing shows "Route unavailable — retry"', () {
    fakeAsync((async) {
      final repo = _Routes();
      final nav = NavigationController(routeRepository: repo);
      unawaited(nav.ensureRoute(origin: origin, destination: to));
      nav.onLegVersion(1);
      expect(nav.onLegVersion(2), isTrue);
      repo.responses.single.completeError(StateError('offline'));
      async.flushMicrotasks();
      expect(repo.responses, hasLength(2), reason: 'the queued re-ask');
      repo.responses.last.completeError(StateError('offline'));
      async.flushMicrotasks();
      expect(nav.routeState, RouteLoadState.failed);
      expect(nav.status, NavigationRouteStatus.unavailableRetry.text);
      nav.dispose();
    });
  });

  // Fable round 4: a road time is remembered for SmartGap; an estimate never.
  test('a road route is remembered for SmartGap; an estimate is not', () {
    fakeAsync((async) {
      SmartGap.liveBackend = () => true;
      addTearDown(() => SmartGap.liveBackend = () => false);
      SmartGap.resetRoadTimes();
      final repo = _Routes();
      final nav = NavigationController(routeRepository: repo);
      unawaited(nav.ensureRoute(origin: origin, destination: to));
      repo.responses.single.complete(_road(to));
      async.flushMicrotasks();
      expect(SmartGap.driveMinutes(origin, to), 2);
      nav.dispose();
      SmartGap.resetRoadTimes();
      final repo2 = _Routes();
      final nav2 = NavigationController(routeRepository: repo2);
      unawaited(nav2.ensureRoute(origin: origin, destination: to));
      repo2.responses.single.complete(
        RoadRoute(
          points: _road(to).points,
          distanceMeters: 1000,
          durationSeconds: 100,
          source: 'estimate',
        ),
      );
      async.flushMicrotasks();
      expect(SmartGap.driveMinutes(origin, to), isNull);
      nav2.dispose();
    });
  });
}
