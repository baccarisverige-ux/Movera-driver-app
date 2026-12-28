// Admin Dispatch › Modes › Radar limits (`DriverAppConfig.offers.radarApp`,
// contract §3.3) must decide what the driver's Home shows. Before, the app
// never read them: always up to 4 cards and a list that always opened.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import '../../../integration_test/headless_map_platform.dart';
import '_helpers.dart';

/// A phone GPS the test drives: standing, driving, or silent.
class _Gps implements DriverLocationRepository {
  final _fixes = StreamController<DriverLocation>.broadcast();

  /// The GPS clock: the test's own seconds, not the computer's.
  DateTime now = DateTime.now();

  DriverLocation _at(double speed) => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    headingDegrees: 0,
    speedMetersPerSecond: speed,
    measuredAt: now,
    accuracyMeters: 5,
  );

  void send(double speed) => _fixes.add(_at(speed));

  @override
  Future<DriverLocation> getCurrentPosition() async => _at(0);

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      _fixes.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Dispatch with three open Radar offers; [claim] answers a Match.
class _Dispatch implements DispatchRepository {
  final claim = Completer<ClaimResult>();

  static RideOffer _offer(String id) => RideOffer(
    id: id,
    category: 'Comfort',
    fare: const Money(minorUnits: 8810, currency: 'SEK'),
    rating: '4.90',
    pickup: 'Tegnérgatan, Stockholm',
    dropoff: 'Odengatan, Stockholm',
    pickupMinutes: 3,
    pickupKm: 0.9,
    tripMinutes: 12,
    tripKm: 5.2,
    pickupPosition: const GeoPoint(59.3335, 18.0610),
    dropoffPosition: const GeoPoint(59.3428, 18.0475),
    isNearby: true,
    followsDestination: false,
  );

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => _nearby.stream;

  final _nearby = StreamController<List<RideOffer>>.broadcast();
  void sendTrips() => _nearby.add([_offer('r1'), _offer('r2'), _offer('r3')]);

  @override
  Stream<List<RideOffer>> watchNextTripOffers() =>
      Stream.value(const <RideOffer>[]);
  @override
  void refreshOffers() {}
  @override
  void releaseReservation(String reservationId) {}
  @override
  Stream<ReservationRequestPreview> watchAssignments() =>
      const Stream<ReservationRequestPreview>.empty();
  @override
  Future<ClaimResult> claimOffer(String offerId) => claim.future;
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;
  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();
}

Future<void> frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  registerCommonSetUp();

  setUp(() {
    RadarOfferSound.debugPlayer = FakeRadarSound();
    OfferVibration.debugVibrate = (_) {};
  });
  tearDown(() {
    DriverOfferRules.current = const DriverOfferRules();
    RadarOfferSound.debugPlayer = null;
    OfferVibration.debugVibrate = null;
  });

  /// What the server's driver settings do on the phone.
  void adminSets(Map<String, Object> radarApp) =>
      DriverOfferRules.current = const DriverOfferRules().withOffers({
        'radarApp': radarApp,
        // Longer than these tests drive: no card fades by itself.
        'radarSeconds': 600,
      });

  final cards = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('radar-offer-card-'),
  );

  /// Home online on a live build; dispatch holds three Radar offers.
  Future<({_Gps gps, _Dispatch dispatch})> onlineWithTrips(
    WidgetTester tester,
  ) async {
    final gps = _Gps();
    final dispatch = _Dispatch();
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      LayoutViewport(
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          useInheritedMediaQuery: true,
          builder: (_, _) => MaterialApp(
            home: DriverHome(
              sessionController: DriverSessionController(),
              dispatchRepository: dispatch,
              locationRepository: gps,
              activeRideRepository: MemoryActiveRideRepository(),
            ),
          ),
        ),
      ),
    );
    await frames(tester, 3);
    tester
        .widget<GestureDetector>(
          find.byKey(const ValueKey<String>('trip-radar-touch-target')),
        )
        .onTap!
        .call();
    await frames(tester, 20);
    // Online: from here on a live build (no demo timers), then the trips.
    final client = MockClient(
      (_) async => http.Response(
        '{}',
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    final origin = Uri.parse('https://api.test.invalid');
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    LiveDriverServices.instance = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: gps,
      locationEvery: const Duration(hours: 1),
    );
    addTearDown(() => LiveDriverServices.instance = null);
    dispatch.sendTrips();
    await frames(tester, 20);
    return (gps: gps, dispatch: dispatch);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await LiveDriverServices.instance?.dispose();
    await frames(tester, 20);
  }

  /// Drives (or stands) for [seconds], one GPS fix a second.
  Future<void> goes(
    WidgetTester tester,
    _Gps gps,
    double speed, {
    Duration step = const Duration(seconds: 1),
    int seconds = 12,
  }) async {
    for (var i = 0; i < seconds; i++) {
      gps
        ..now = gps.now.add(const Duration(seconds: 1))
        ..send(speed);
      await tester.pump(step);
    }
  }

  // T18: the blue button; sheet down with trips waiting its tap opens the
  // list, as the radar's did.
  void tapRadar(WidgetTester tester) => tester
      .widget<GestureDetector>(
        find.byKey(const ValueKey<String>('trip-radar-touch-target')),
      )
      .onTap!
      .call();

  testWidgets('one card in admin: one card over the map', (tester) async {
    adminSets({'popup': 1});
    await onlineWithTrips(tester);
    expect(cards, findsOneWidget);
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('three cards in admin: all three', (tester) async {
    adminSets({'popup': 3});
    await onlineWithTrips(tester);
    expect(cards, findsNWidgets(3));
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('a card leaves: the next trip that waited comes up', (
    tester,
  ) async {
    adminSets({'popup': 2});
    await onlineWithTrips(tester);
    expect(cards, findsNWidgets(2));
    final before = {for (final e in cards.evaluate()) e.widget.key};
    await tester.tap(
      find.byKey(const ValueKey<String>('radar-offer-close')).first,
      warnIfMissed: false,
    );
    await frames(tester, 15);
    expect(cards, findsNWidgets(2));
    final after = {for (final e in cards.evaluate()) e.widget.key};
    expect(after.difference(before), hasLength(1));
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('cards off in admin: no card over the map, the list still '
      'opens', (tester) async {
    adminSets({'popupOn': false});
    await onlineWithTrips(tester);
    expect(cards, findsNothing);
    tapRadar(tester);
    await frames(tester, 10);
    expect(find.byType(RideRequests), findsOneWidget);
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('the full list shows no more than admin allows', (tester) async {
    adminSets({'full': 1});
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(375, 2000));
    await tester.pumpWidget(const MaterialApp(home: RideRequests()));
    await tester.pump(const Duration(milliseconds: 120));
    expect(cards, findsOneWidget);
    expectNoException(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await frames(tester, 20);
  });

  testWidgets('list off in admin: a tap does not open it and says why', (
    tester,
  ) async {
    adminSets({'fullOn': false, 'popupOn': false});
    await onlineWithTrips(tester);
    tapRadar(tester);
    await frames(tester, 12);
    expect(find.byType(RideRequests), findsNothing);
    expect(find.text('Radar list is off'), findsOneWidget);
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('fewer cards while driving, back once the car stands still, '
      'also when the GPS goes quiet', (tester) async {
    adminSets({
      'popup': 3,
      'popupSplitByDriving': true,
      'popupWhileDriving': 1,
    });
    final (:gps, dispatch: _) = await onlineWithTrips(tester);
    expect(cards, findsNWidgets(3));
    await goes(tester, gps, 9);
    expect(cards, findsOneWidget);
    // One standing fix, then nothing more.
    gps.send(0);
    await tester.pump(const Duration(seconds: 11));
    await frames(tester, 10);
    expect(cards, findsNWidgets(3));
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('the list closes and stays locked while driving', (tester) async {
    adminSets({'popupOn': false});
    final (:gps, dispatch: _) = await onlineWithTrips(tester);
    tapRadar(tester);
    await frames(tester, 10);
    expect(find.byType(RideRequests), findsOneWidget);
    await goes(tester, gps, 9);
    await frames(tester, 10);
    expect(find.byType(RideRequests), findsNothing);
    tapRadar(tester);
    await frames(tester, 12);
    expect(find.byType(RideRequests), findsNothing);
    expect(find.text('Radar list locked while driving'), findsOneWidget);
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('a list that is OPEN when the car starts moving: it stays '
      'through a short roll, closes after 10 s of driving, says nothing, and '
      'does not come back by itself', (tester) async {
    adminSets({'popupOn': false});
    final (:gps, dispatch: _) = await onlineWithTrips(tester);
    tapRadar(tester);
    await frames(tester, 10);
    await goes(tester, gps, 9, seconds: 6);
    expect(find.byType(RideRequests), findsOneWidget);
    await goes(tester, gps, 0, seconds: 3);
    await goes(tester, gps, 9, seconds: 9);
    expect(find.byType(RideRequests), findsOneWidget);
    await goes(tester, gps, 9, seconds: 3);
    await frames(tester, 10);
    expect(find.byType(RideRequests), findsNothing);
    expect(find.text('Radar list locked while driving'), findsNothing);
    // Standing again: the driver opens it, it does not pop up.
    await goes(tester, gps, 0);
    expect(find.byType(RideRequests), findsNothing);
    tapRadar(tester);
    await frames(tester, 10);
    expect(find.byType(RideRequests), findsOneWidget);
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('lock off in admin: an open list stays open while driving', (
    tester,
  ) async {
    adminSets({'popupOn': false, 'fullLockWhileDriving': false});
    final (:gps, dispatch: _) = await onlineWithTrips(tester);
    tapRadar(tester);
    await frames(tester, 10);
    await goes(tester, gps, 9);
    await frames(tester, 10);
    expect(find.byType(RideRequests), findsOneWidget);
    expectNoException(tester);
    await leave(tester);
  });

  testWidgets('driving off with a Match sent keeps that card up', (
    tester,
  ) async {
    adminSets({
      'popup': 3,
      'popupSplitByDriving': true,
      'popupWhileDriving': 1,
    });
    final (:gps, :dispatch) = await onlineWithTrips(tester);
    expect(cards, findsNWidgets(3));
    // Match on the back card of the deck, not the front one.
    final matched = tester
        .widgetList<RadarOfferCard>(find.byType(RadarOfferCard))
        .firstWhere((card) => card.offer.id == 'r3');
    matched.onMatch!();
    await frames(tester, 2);
    await goes(tester, gps, 9, step: const Duration(milliseconds: 100));
    expect(cards, findsOneWidget);
    expect(
      find.byKey(ValueKey<String>('radar-offer-card-${matched.offer.id}')),
      findsOneWidget,
    );
    dispatch.claim.complete(const ClaimResult.alreadyClaimed());
    await leave(tester);
  });
}
