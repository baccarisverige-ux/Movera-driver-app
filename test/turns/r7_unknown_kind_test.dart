// A2-2 point 7, decided by the owner (26 Dec 21:17 local): a turn of a kind
// the app does not know shows NO arrow; the bar shows the distance and the
// street name with the goal's picture it has today. Without a street name
// the bar says what it says today without a turn.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/navigation_instruction_banner.dart';

import 'turns_fixture.dart';

void main() {
  tearDown(DriverAppTexts.reset);

  Future<NavigationBanner> bannerFor(
    String type, {
    String? modifier = 'right',
    String name = 'Storgatan',
    ActiveRideStage stage = ActiveRideStage.onTrip,
  }) async {
    final server = Server([
      answer(
        roadLine,
        steps: [
          step('depart', at(0, 0), distance: 300),
          step(type, corner, modifier: modifier, name: name, distance: 700),
          step('arrive', goal),
        ],
        routedBy: RouteMaker.own,
      ),
    ]);
    addTearDown(server.routes.dispose);
    final nav = NavigationController(routeRepository: server.routes)
      ..setStage(stage)
      ..setVehicle(DriverLocation(point: at(0, 0)));
    addTearDown(nav.dispose);
    await nav.ensureRoute(origin: at(0, 0), destination: goal);
    nav.setVehicle(DriverLocation(point: at(100, 0)));
    return nav.snapshot.banner!;
  }

  for (final (type, modifier) in const [
    ('something new', 'right'),
    ('something new', null),
    ('use lane', 'left'),
  ]) {
    test('$type, ${modifier ?? 'no modifier'}: no arrow, the street and '
        'the distance', () async {
      final banner = await bannerFor(type, modifier: modifier);
      expect(banner.goalPicture, isTrue);
      expect(banner.primary, 'Storgatan');
      expect(banner.instruction, 'Storgatan');
      expect(banner.distanceMeters, closeTo(200, 2));
      expect(banner.distanceLabel, RouteInstructionCopy.formatDistance(200));
      expect(banner.lanes, isEmpty);
      expect(banner.exitNumber, isNull);
    });
  }

  test(
    'without a street name: what the bar says today without a turn',
    () async {
      final banner = await bannerFor('something new', name: '');
      expect(banner.goalPicture, isFalse);
      expect(banner.symbol, NavigationBannerSymbol.arrive);
      expect(banner.primary, tr.navToPoint(tr.navDropOffLower));
    },
  );

  test('to the pickup, without a street name: as today', () async {
    final banner = await bannerFor(
      'something new',
      name: '',
      stage: ActiveRideStage.headingToPickup,
    );
    expect(banner.goalPicture, isFalse);
    expect(banner.primary, tr.navToPickup);
  });

  test('a kind it knows keeps its arrow', () async {
    final banner = await bannerFor('turn');
    expect(banner.goalPicture, isFalse);
    expect(banner.symbol, NavigationBannerSymbol.right);
  });

  test('a fresh server time keeps the street and the goal picture', () async {
    final banner = NavigationRouteStatus.bannerWithServerEta(
      await bannerFor('something new'),
      '4 min',
    )!;
    expect(banner.goalPicture, isTrue);
    expect(banner.primary, 'Storgatan');
  });

  for (final (kind, picture) in const [
    (ArrivalPointKind.destination, 'to_dropoff'),
    (ArrivalPointKind.pickup, 'to_pickup'),
  ]) {
    testWidgets('on the bar (${kind.name}): the goal picture, no arrow', (
      t,
    ) async {
      final banner = (await t.runAsync(() => bannerFor('something new')))!;
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(402, 100)),
            child: Material(
              child: Align(
                alignment: Alignment.topCenter,
                child: AdaptiveTripIsland(
                  banner: banner,
                  status: '',
                  navigationStatus: null,
                  address: 'Centre',
                  arrival: null,
                  arrived: false,
                  pointKind: kind,
                  detail: '',
                  eta: '2 min',
                  progress: .4,
                  waitingMessage: '',
                  lastTripLabel: '',
                  onRadar: () {},
                  onMenu: () {},
                  onSearch: () {},
                  onHistory: () {},
                  onRoute: () {},
                  onSafety: () {},
                  onWait: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      expect(find.byKey(ValueKey('ride-top-icon-$picture')), findsOneWidget);
      for (final arrow in const ['turn_right', 'turn_left', 'straight']) {
        expect(find.byKey(ValueKey('ride-top-icon-$arrow')), findsNothing);
      }
      expect(find.textContaining('Storgatan'), findsWidgets);
      expect(find.textContaining('Turn'), findsNothing);
      expect(find.textContaining('Continue'), findsNothing);
    });
  }
}
