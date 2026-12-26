// ignore_for_file: depend_on_referenced_packages
// A2-2 repair 2: a poor position (wider than 50 m, or no fresh position for
// more than 30 s) hides the turn on the bar; it is never kept as if true,
// also while the server's time is fresh. Only what the bar already shows
// when it has no turn.
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';

import 'turns_fixture.dart';

void main() {
  tearDown(DriverAppTexts.reset);

  void withTurns(
    void Function(FakeAsync async, NavigationController nav) body,
  ) {
    fakeAsync((async) {
      final server = Server([
        answer(roadLine, steps: roadSteps(), routedBy: RouteMaker.own),
      ]);
      final nav = NavigationController(routeRepository: server.routes)
        ..setStage(ActiveRideStage.onTrip)
        ..setVehicle(DriverLocation(point: at(0, 0)));
      nav.ensureRoute(origin: at(0, 0), destination: goal);
      async.flushMicrotasks();
      nav.setVehicle(DriverLocation(point: at(100, 0)));
      expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.right);
      body(async, nav);
      nav.dispose();
      server.routes.dispose();
      async.flushTimers();
    });
  }

  void expectNoTurn(NavigationBanner banner) {
    expect(banner.symbol, NavigationBannerSymbol.arrive);
    expect(banner.primary, tr.navToPoint(tr.navDropOffLower));
    expect(banner.instruction, isNull);
    expect(banner.roadName, isNull);
  }

  test('a position 80 m wide: the turn goes, the words of today come', () {
    withTurns((async, nav) {
      nav.keepLastKnown();
      final banner = nav.snapshot.banner!;
      expectNoTurn(banner);
      expect(banner.distanceLabel, tr.locationUpdatingEllipsis);
      expect(banner.distanceMeters, isNull);
    });
  });

  test('with a fresh server time: still no turn, the time shows', () {
    withTurns((async, nav) {
      nav.keepLastKnown();
      final banner = NavigationRouteStatus.bannerWithServerEta(
        nav.snapshot.banner,
        '4 min',
      )!;
      expectNoTurn(banner);
      expect(banner.status, isNull);
      expect(banner.distanceLabel, '4 min');
    });
  });

  test('the next good position brings the turn back', () {
    withTurns((async, nav) {
      nav.keepLastKnown();
      // A good measured position: fresh and 5 m wide.
      nav.setVehicle(
        DriverLocation(
          point: at(120, 0),
          measuredAt: DateTime.now(),
          accuracyMeters: 5,
        ),
      );
      final banner = nav.snapshot.banner!;
      expect(banner.symbol, NavigationBannerSymbol.right);
      expect(banner.roadName, 'Storgatan');
    });
  });

  test('no position for 31 s: the turn goes; one comes: it is back', () {
    withTurns((async, nav) {
      async.elapse(const Duration(seconds: 29));
      expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.right);
      async.elapse(const Duration(seconds: 2));
      final banner = nav.snapshot.banner!;
      expectNoTurn(banner);
      expect(banner.distanceMeters, isNotNull);
      nav.setVehicle(DriverLocation(point: at(130, 0)));
      expect(nav.snapshot.banner!.symbol, NavigationBannerSymbol.right);
    });
  });
}
