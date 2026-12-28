import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/demo_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// Dispatch whose accept answer, declines and withdrawals the test sets.
class _Dispatch implements DispatchRepository {
  final _nearby = StreamController<List<RideOffer>>.broadcast();
  final _withdrawals = StreamController<OfferWithdrawal>.broadcast();
  List<RideOffer> offers = const [];
  final List<String> claims = <String>[];
  final List<String> declines = <String>[];
  ClaimResult Function(String id) answer = (_) =>
      const ClaimResult.unavailable();

  /// When set, a claim waits for it (a Match still in flight).
  Completer<void>? hold;

  void publish(List<RideOffer> next) {
    offers = List<RideOffer>.unmodifiable(next);
    _nearby.add(offers);
  }

  /// Contract `offer_withdrawn`: first the reason, then the list without it.
  void withdraw(String id, OfferGoneReason reason, {String? tripId}) {
    _withdrawals.add(
      OfferWithdrawal(offerId: id, tripId: tripId, reason: reason),
    );
    publish([
      for (final offer in offers)
        if (offer.id != id) offer,
    ]);
  }

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream<List<RideOffer>>.multi((sink) {
    final sub = _nearby.stream.listen(sink.addSync);
    sink.onCancel = sub.cancel;
    sink.addSync(offers);
  }, isBroadcast: true);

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
  Future<ClaimResult> claimOffer(String offerId) async {
    claims.add(offerId);
    await hold?.future;
    final result = answer(offerId);
    if (result.isSuccess) {
      publish([
        for (final offer in offers)
          if (offer.id != offerId) offer,
      ]);
    }
    return result;
  }

  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async {
    declines.add(offerId);
    publish([
      for (final offer in offers)
        if (offer.id != offerId) offer,
    ]);
    return true;
  }

  @override
  Stream<OfferWithdrawal> watchWithdrawals() => _withdrawals.stream;
}

Future<void> _frames(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

Future<_Dispatch> _online(WidgetTester tester, List<RideOffer> offers) async {
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  await tester.binding.setSurfaceSize(const Size(375, 812));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final dispatch = _Dispatch()..offers = offers;
  await tester.pumpWidget(
    LayoutViewport(
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        useInheritedMediaQuery: true,
        builder: (_, __) => MaterialApp(
          home: DriverHome(
            sessionController: DriverSessionController(),
            dispatchRepository: dispatch,
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  tester
      .widget<GestureDetector>(
        find.byKey(const ValueKey<String>('trip-radar-touch-target')),
      )
      .onTap!
      .call();
  await _frames(tester, const Duration(milliseconds: 1500));
  return dispatch;
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 600 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsOneWidget);
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await _frames(tester, const Duration(seconds: 2));
}

Iterable<String> get _said => IslandMessages.posted.map((m) => m.title);

/// The island's words for an offer that is gone.
final _gone = {
  HomeIslandNotices.takenByOther.title,
  HomeIslandNotices.tripUnavailable.title,
  HomeIslandNotices.offerGone.title,
};

const _assignCard = ValueKey<String>('exclusive-offer-card-admin-assign-1');
const _groupCard = ValueKey<String>('radar-offer-priority-admin-group-1');

Future<void> _accept(WidgetTester tester) async {
  // The sheet settles first.
  await _frames(tester, const Duration(milliseconds: 1500));
  await tester.tap(find.byKey(const ValueKey<String>('home-radar-exclusive')));
  await _frames(tester, const Duration(milliseconds: 900));
}

const _first = RideOffer(
  id: 'same-1',
  tripId: 'trip-same',
  riderName: 'Karim',
  riderTrips: 64,
  category: 'Movera',
  fare: Money(minorUnits: 12860, currency: 'SEK'),
  source: OfferSource.admin,
  rating: '4.88',
  pickupMinutes: 3,
  pickupKm: 0.8,
  tripMinutes: 14,
  tripKm: 7.9,
  pickup: 'Tegnérgatan 8, Stockholm',
  dropoff: 'Hammarby sjöstad, Stockholm',
  pickupPosition: GeoPoint(59.3378, 18.0570),
  dropoffPosition: GeoPoint(59.3030, 18.1000),
  isNearby: true,
  followsDestination: false,
);
const _second = RideOffer(
  id: 'same-2',
  tripId: 'trip-same',
  riderName: 'Karim',
  riderTrips: 64,
  category: 'Movera',
  fare: Money(minorUnits: 12860, currency: 'SEK'),
  source: OfferSource.admin,
  rating: '4.88',
  pickupMinutes: 3,
  pickupKm: 0.8,
  tripMinutes: 14,
  tripKm: 7.9,
  pickup: 'Tegnérgatan 8, Stockholm',
  dropoff: 'Hammarby sjöstad, Stockholm',
  pickupPosition: GeoPoint(59.3378, 18.0570),
  dropoffPosition: GeoPoint(59.3030, 18.1000),
  isNearby: true,
  followsDestination: false,
);

/// Round 3: the driver's side of admin direct assigns and radar groups.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
    ExclusiveAnswers.instance.reset();
  });

  group('Direct assign (Exclusive, "Assigned by Movera")', () {
    testWidgets('Accept claims it through dispatch; won, the trip opens with '
        'the bonus', (tester) async {
      final dispatch = await _online(tester, [DemoAdminOffers.directAssign]);
      dispatch.answer = (id) =>
          ClaimResult.success(DemoAdminOffers.directAssign);
      await _until(tester, find.byKey(_assignCard));
      expect(find.byType(AcceptRide), findsNothing);
      await _accept(tester);
      expect(dispatch.claims, ['admin-assign-1']);
      await _until(tester, find.byType(AcceptRide));
      final trip = tester.widget<AcceptRide>(find.byType(AcceptRide));
      expect(trip.offerId, 'admin-assign-1');
      // driver-12: the total its Exclusive sheet showed: the driver's
      // 103,95 kr share of the 128,60 kr fare (owner decision 2026-10-26,
      // no commission on its 30 kr bonus) plus 0,80 kr pickup pay (3 min
      // to pickup); the pickup pay is Movera's, on top of the bonus.
      expect(trip.fare, '104,75 kr');
      expect(trip.driverBonus, const Money(minorUnits: 3080, currency: 'SEK'));
      expect(trip.matchedVia, 'Assigned by Movera');
      expect(ExclusiveAnswers.instance.missedInRow, 0);
      tester.takeException();
      await _leave(tester);
    });

    testWidgets('lost: no trip, "Taken by another driver", not a miss', (
      tester,
    ) async {
      final dispatch = await _online(tester, [DemoAdminOffers.directAssign]);
      dispatch.answer = (_) => const ClaimResult.alreadyClaimed();
      await _until(tester, find.byKey(_assignCard));
      await _accept(tester);
      expect(dispatch.claims, ['admin-assign-1']);
      await _frames(tester, const Duration(milliseconds: 900));
      expect(find.byType(AcceptRide), findsNothing);
      expect(find.byKey(_assignCard), findsNothing);
      expect(_said, contains('Taken by another driver'));
      expect(ExclusiveAnswers.instance.missedInRow, 0);
      await _leave(tester);
    });

    // Owner 2026-11-16 "It's not when driver decline ! It count when driver
    // ignore" (contract v0.18.120 autoOffline.declined; was "declines it in
    // dispatch and counts (Q46)").
    testWidgets('the down arrow declines it in dispatch and never counts', (
      tester,
    ) async {
      final dispatch = await _online(tester, [DemoAdminOffers.directAssign]);
      await _until(tester, find.byKey(_assignCard));
      await _frames(tester, const Duration(milliseconds: 1500));
      await tester.tap(find.byKey(const ValueKey('direct-offer-dismiss')));
      await _frames(tester, const Duration(milliseconds: 900));
      expect(dispatch.declines, ['admin-assign-1']);
      expect(dispatch.claims, isEmpty);
      expect(find.byKey(_assignCard), findsNothing);
      expect(ExclusiveAnswers.instance.missedInRow, 0);
      await _leave(tester);
    });

    testWidgets('ignored, then declined: the count stays 1 (a decline neither '
        'counts nor resets it)', (tester) async {
      // One Exclusive offer already ran out in this online session.
      expect(ExclusiveAnswers.instance.missed(), isFalse);
      expect(ExclusiveAnswers.instance.missedInRow, 1);
      final dispatch = await _online(tester, [DemoAdminOffers.directAssign]);
      await _until(tester, find.byKey(_assignCard));
      await _frames(tester, const Duration(milliseconds: 1500));
      await tester.tap(find.byKey(const ValueKey('direct-offer-dismiss')));
      await _frames(tester, const Duration(milliseconds: 900));
      expect(dispatch.declines, ['admin-assign-1']);
      expect(ExclusiveAnswers.instance.missedInRow, 1);
      await _leave(tester);
    });

    testWidgets('declining at the limit never sets the driver offline', (
      tester,
    ) async {
      final before = DriverOfferRules.current;
      DriverOfferRules.current = before.withAutoOffline(on: true, after: 1);
      addTearDown(() => DriverOfferRules.current = before);
      final dispatch = await _online(tester, [DemoAdminOffers.directAssign]);
      await _until(tester, find.byKey(_assignCard));
      await _frames(tester, const Duration(milliseconds: 1500));
      await tester.tap(find.byKey(const ValueKey('direct-offer-dismiss')));
      await _frames(tester, const Duration(milliseconds: 900));
      expect(dispatch.declines, ['admin-assign-1']);
      expect(_said.where((line) => line.startsWith('Offline')), isEmpty);
      expect(ExclusiveAnswers.instance.missedInRow, 0);
      await _leave(tester);
    });

    testWidgets('running out counts as a miss (Q45)', (tester) async {
      await _online(tester, [DemoAdminOffers.directAssign]);
      await _until(tester, find.byKey(_assignCard));
      await _frames(
        tester,
        DriverOfferRules.current.exclusiveAcceptTime +
            const Duration(seconds: 1),
      );
      expect(find.byKey(_assignCard), findsNothing);
      expect(ExclusiveAnswers.instance.missedInRow, 1);
      await _leave(tester);
    });

    testWidgets('withdrawn for another driver: it leaves, not a miss', (
      tester,
    ) async {
      final dispatch = await _online(tester, [DemoAdminOffers.directAssign]);
      await _until(tester, find.byKey(_assignCard));
      dispatch.withdraw('admin-assign-1', OfferGoneReason.claimedElsewhere);
      await _frames(tester, const Duration(milliseconds: 900));
      expect(find.byKey(_assignCard), findsNothing);
      expect(_said, contains('Taken by another driver'));
      expect(ExclusiveAnswers.instance.missedInRow, 0);
      await _leave(tester);
    });

    testWidgets('owner live test 2026-11-01: the same trip withdrawn and '
        'offered again at once never says "Trip unavailable"', (tester) async {
      final dispatch = await _online(tester, [_first]);
      await _until(
        tester,
        find.byKey(const ValueKey<String>('exclusive-offer-card-same-1')),
      );
      dispatch.withdraw(
        'same-1',
        OfferGoneReason.withdrawn,
        tripId: 'trip-same',
      );
      dispatch.publish([_second]);
      await _frames(tester, const Duration(milliseconds: 2500));
      expect(_said, isNot(contains('Trip unavailable')));
      await _leave(tester);
    });

    testWidgets('withdrawn and not offered again: "Trip unavailable"', (
      tester,
    ) async {
      final dispatch = await _online(tester, [_first]);
      await _until(
        tester,
        find.byKey(const ValueKey<String>('exclusive-offer-card-same-1')),
      );
      dispatch.withdraw(
        'same-1',
        OfferGoneReason.withdrawn,
        tripId: 'trip-same',
      );
      await _frames(tester, const Duration(milliseconds: 2500));
      expect(_said, contains('Trip unavailable'));
      await _leave(tester);
    });
  });

  group('Exclusive replaces the Radar offer of the same trip', () {
    testWidgets('G6 live fix 1: the Radar card leaves at once and the '
        'Exclusive offer comes up, no "Trip unavailable"', (tester) async {
      const radar = RideOffer(
        id: 'auto-1',
        tripId: 'trip-x',
        riderName: 'Astrid',
        riderTrips: 38,
        category: 'Comfort',
        fare: Money(minorUnits: 15240, currency: 'SEK'),
        priority: true,
        source: OfferSource.admin,
        groupId: 'radar-g',
        rating: '4.92',
        pickupMinutes: 4,
        pickupKm: 1.3,
        tripMinutes: 16,
        tripKm: 9.4,
        pickup: 'Birger Jarlsgatan 12, Stockholm',
        dropoff: 'Liljeholmstorget, Stockholm',
        pickupPosition: GeoPoint(59.3362, 18.0735),
        dropoffPosition: GeoPoint(59.3103, 18.0231),
        isNearby: true,
        followsDestination: false,
      );
      const exclusive = RideOffer(
        id: 'excl-1',
        tripId: 'trip-x',
        riderName: 'Astrid',
        riderTrips: 38,
        category: 'Comfort',
        fare: Money(minorUnits: 15240, currency: 'SEK'),
        source: OfferSource.admin,
        rating: '4.92',
        pickupMinutes: 4,
        pickupKm: 1.3,
        tripMinutes: 16,
        tripKm: 9.4,
        pickup: 'Birger Jarlsgatan 12, Stockholm',
        dropoff: 'Liljeholmstorget, Stockholm',
        pickupPosition: GeoPoint(59.3362, 18.0735),
        dropoffPosition: GeoPoint(59.3103, 18.0231),
        isNearby: true,
        followsDestination: false,
      );
      final dispatch = await _online(tester, [radar]);
      await _until(
        tester,
        find.byKey(const ValueKey<String>('radar-offer-priority-auto-1')),
      );
      IslandMessages.reset();
      dispatch.withdraw('auto-1', OfferGoneReason.withdrawn, tripId: 'trip-x');
      dispatch.publish([exclusive]);
      await _frames(tester, const Duration(milliseconds: 600));
      expect(
        find.byKey(const ValueKey<String>('radar-offer-priority-auto-1')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-card-excl-1')),
        findsOneWidget,
      );
      await _frames(tester, const Duration(milliseconds: 2500));
      expect(_said, isNot(contains('Trip unavailable')));
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-card-excl-1')),
        findsOneWidget,
      );
      await _leave(tester);
    });
  });

  group('Job 3 / L4: an Exclusive offer is never hidden behind Radar', () {
    testWidgets('a Radar card of another trip is on Home: the Exclusive '
        'offer comes up at once; the Radar card is back after it', (
      tester,
    ) async {
      const radar = RideOffer(
        id: 'auto-other',
        tripId: 'trip-other',
        riderName: 'Astrid',
        riderTrips: 38,
        category: 'Comfort',
        fare: Money(minorUnits: 15240, currency: 'SEK'),
        priority: true,
        source: OfferSource.admin,
        groupId: 'radar-g',
        rating: '4.92',
        pickupMinutes: 4,
        pickupKm: 1.3,
        tripMinutes: 16,
        tripKm: 9.4,
        pickup: 'Birger Jarlsgatan 12, Stockholm',
        dropoff: 'Liljeholmstorget, Stockholm',
        pickupPosition: GeoPoint(59.3362, 18.0735),
        dropoffPosition: GeoPoint(59.3103, 18.0231),
        isNearby: true,
        followsDestination: false,
      );
      final dispatch = await _online(tester, [radar]);
      const radarCard = ValueKey<String>('radar-offer-priority-auto-other');
      await _until(tester, find.byKey(radarCard));
      dispatch.publish([radar, _first]);
      await _frames(tester, const Duration(milliseconds: 600));
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-card-same-1')),
        findsOneWidget,
      );
      // The driver says no: the Radar card he had comes back.
      await dispatch.declineOffer('same-1');
      await _frames(tester, const Duration(seconds: 3));
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-card-same-1')),
        findsNothing,
      );
      await _until(tester, find.byKey(radarCard));
      await _leave(tester);
    });
  });

  group('BQ-V26 (base-jobs-2026-11-04.md:40 "Show it at once")', () {
    RideOffer radarCard(String id, GeoPoint pickup) => RideOffer(
      id: id,
      tripId: 'trip-$id',
      riderName: 'Astrid',
      riderTrips: 38,
      category: 'Comfort',
      fare: const Money(minorUnits: 15240, currency: 'SEK'),
      priority: true,
      source: OfferSource.admin,
      groupId: 'radar-g',
      rating: '4.92',
      pickupMinutes: 4,
      pickupKm: 1.3,
      tripMinutes: 16,
      tripKm: 9.4,
      pickup: 'Birger Jarlsgatan 12, Stockholm',
      dropoff: 'Liljeholmstorget, Stockholm',
      pickupPosition: pickup,
      dropoffPosition: const GeoPoint(59.3103, 18.0231),
      isNearby: true,
      followsDestination: false,
    );

    testWidgets('two Radar cards on Home: the Exclusive offer is up within '
        'one 300 ms step, on top (it takes the tap), the cards are off '
        'screen; after it both cards come back', (tester) async {
      final a = radarCard('v26-a', const GeoPoint(59.3362, 18.0735));
      final b = radarCard('v26-b', const GeoPoint(59.3340, 18.0700));
      final dispatch = await _online(tester, [a, b]);
      const aKey = ValueKey<String>('radar-offer-category-v26-a');
      const bKey = ValueKey<String>('radar-offer-category-v26-b');
      await _until(tester, find.byKey(aKey));
      final cardsBefore = [
        aKey,
        bKey,
      ].where((k) => find.byKey(k).evaluate().isNotEmpty).toList();
      expect(cardsBefore, isNotEmpty);

      dispatch.publish([a, b, _first]);
      await _frames(tester, const Duration(milliseconds: 300));
      const exclusive = ValueKey<String>('exclusive-offer-card-same-1');
      expect(find.byKey(exclusive), findsOneWidget, reason: 'at once');
      // The Radar cards stepped aside (kept, off screen).
      for (final k in cardsBefore) {
        expect(find.byKey(k).hitTestable(), findsNothing);
      }
      // On top: nothing covers it, it takes the tap once the first 0.4 s
      // are over (owner 24 Dec).
      await _frames(tester, const Duration(milliseconds: 900));
      expect(find.byKey(exclusive).hitTestable(), findsOneWidget);

      await dispatch.declineOffer('same-1');
      await _frames(tester, const Duration(seconds: 3));
      expect(find.byKey(exclusive), findsNothing);
      for (final k in cardsBefore) {
        await _until(tester, find.byKey(k));
      }
      await _leave(tester);
    });
  });

  group('Job 3 / L4 checker fixes', () {
    const card = RideOffer(
      id: 'auto-card',
      tripId: 'trip-card',
      riderName: 'Astrid',
      riderTrips: 38,
      category: 'Comfort',
      fare: Money(minorUnits: 15240, currency: 'SEK'),
      priority: true,
      source: OfferSource.admin,
      groupId: 'radar-g',
      rating: '4.92',
      pickupMinutes: 4,
      pickupKm: 1.3,
      tripMinutes: 16,
      tripKm: 9.4,
      pickup: 'Birger Jarlsgatan 12, Stockholm',
      dropoff: 'Liljeholmstorget, Stockholm',
      pickupPosition: GeoPoint(59.3362, 18.0735),
      dropoffPosition: GeoPoint(59.3103, 18.0231),
      isNearby: true,
      followsDestination: false,
    );
    const cardKey = ValueKey<String>('radar-offer-priority-auto-card');

    testWidgets('an Exclusive offer that is not shown (a category the '
        'driver switched off) never hides the Radar cards', (tester) async {
      // 0.18.185: cash is always on, so a switched-off category is the
      // offer that is not shown now.
      DriverCategoryChoice.off.value = const {'Premium'};
      addTearDown(DriverCategoryChoice.reset);
      const cash = RideOffer(
        id: 'cash-1',
        tripId: 'trip-cash',
        riderName: 'Karim',
        riderTrips: 64,
        category: 'Premium',
        fare: Money(minorUnits: 12860, currency: 'SEK'),
        payment: 'Cash',
        source: OfferSource.admin,
        rating: '4.88',
        pickupMinutes: 3,
        pickupKm: 0.8,
        tripMinutes: 14,
        tripKm: 7.9,
        pickup: 'Tegnérgatan 8, Stockholm',
        dropoff: 'Hammarby sjöstad, Stockholm',
        pickupPosition: GeoPoint(59.3378, 18.0570),
        dropoffPosition: GeoPoint(59.3030, 18.1000),
        isNearby: true,
        followsDestination: false,
      );
      final dispatch = await _online(tester, [card]);
      await _until(tester, find.byKey(cardKey));
      dispatch.publish([card, cash]);
      await _frames(tester, const Duration(milliseconds: 800));
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-card-cash-1')),
        findsNothing,
      );
      expect(find.byKey(cardKey), findsOneWidget);
      await _leave(tester);
    });

    testWidgets('0.18.185: a cash Exclusive offer shows even with an old '
        'cash-off value (cash always on)', (tester) async {
      DriverOfferPreferences.acceptsCash.value = false;
      addTearDown(() => DriverOfferPreferences.acceptsCash.value = true);
      const cash = RideOffer(
        id: 'cash-1',
        tripId: 'trip-cash',
        riderName: 'Karim',
        riderTrips: 64,
        category: 'Comfort',
        fare: Money(minorUnits: 12860, currency: 'SEK'),
        payment: 'Cash',
        source: OfferSource.admin,
        rating: '4.88',
        pickupMinutes: 3,
        pickupKm: 0.8,
        tripMinutes: 14,
        tripKm: 7.9,
        pickup: 'Tegnérgatan 8, Stockholm',
        dropoff: 'Hammarby sjöstad, Stockholm',
        pickupPosition: GeoPoint(59.3378, 18.0570),
        dropoffPosition: GeoPoint(59.3030, 18.1000),
        isNearby: true,
        followsDestination: false,
      );
      final dispatch = await _online(tester, [card]);
      await _until(tester, find.byKey(cardKey));
      dispatch.publish([card, cash]);
      await _frames(tester, const Duration(milliseconds: 800));
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-card-cash-1')),
        findsOneWidget,
      );
      await _leave(tester);
    });

    testWidgets('an Exclusive offer held behind a Match comes up when the '
        'Match is lost', (tester) async {
      final dispatch = await _online(tester, [card]);
      await _until(tester, find.byKey(cardKey));
      dispatch.hold = Completer<void>();
      await _frames(tester, const Duration(milliseconds: 900));
      await tester.tap(find.byKey(const ValueKey('radar-match-auto-card')));
      await _frames(tester, const Duration(milliseconds: 300));
      expect(dispatch.claims, ['auto-card']);
      dispatch.publish([card, _first]);
      await _frames(tester, const Duration(milliseconds: 600));
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-card-same-1')),
        findsNothing,
      );
      dispatch.hold!.complete();
      await _until(
        tester,
        find.byKey(const ValueKey<String>('exclusive-offer-card-same-1')),
      );
      await _leave(tester);
    });
  });

  group('Radar group (Radar card, first to accept wins)', () {
    testWidgets('Match claims it through dispatch', (tester) async {
      final dispatch = await _online(tester, [DemoAdminOffers.radarGroup]);
      await _until(tester, find.byKey(_groupCard));
      await _frames(tester, const Duration(milliseconds: 900));
      await tester.tap(find.byKey(const ValueKey('radar-match-admin-group-1')));
      await _frames(tester, const Duration(milliseconds: 400));
      expect(dispatch.claims, ['admin-group-1']);
      await _leave(tester);
    });

    testWidgets('another driver of the group took it: "Taken by another '
        'driver", the card goes, nothing counts', (tester) async {
      final dispatch = await _online(tester, [DemoAdminOffers.radarGroup]);
      await _until(tester, find.byKey(_groupCard));
      // The usual demo Exclusive came (and ran out) first.
      final before = ExclusiveAnswers.instance.missedInRow;
      dispatch.withdraw('admin-group-1', OfferGoneReason.claimedElsewhere);
      await _frames(tester, const Duration(milliseconds: 400));
      expect(_said, contains('Taken by another driver'));
      await _frames(tester, const Duration(seconds: 4));
      expect(find.byKey(_groupCard), findsNothing);
      expect(ExclusiveAnswers.instance.missedInRow, before);
      await _leave(tester);
    });

    testWidgets('× declines it in dispatch and never counts (Q45/Q46)', (
      tester,
    ) async {
      final dispatch = await _online(tester, [DemoAdminOffers.radarGroup]);
      await _until(tester, find.byKey(_groupCard));
      await _frames(tester, const Duration(milliseconds: 900));
      final before = ExclusiveAnswers.instance.missedInRow;
      await tester.tap(find.byKey(const ValueKey('radar-offer-close')).first);
      await _frames(tester, const Duration(milliseconds: 900));
      expect(dispatch.declines, ['admin-group-1']);
      expect(find.byKey(_groupCard), findsNothing);
      expect(ExclusiveAnswers.instance.missedInRow, before);
      await _leave(tester);
    });
  });

  // L-ACCEPT-HANG-4S: the feed's `offer_updated` with status `claimed` goes
  // to the driver who WON (movera-server dispatch/runtime/answers.ts); the
  // others get `claimed_elsewhere`.
  group('the feed says "claimed" (by him) after "No connection"', () {
    for (final (name, offer, card, match) in [
      ('Exclusive', DemoAdminOffers.directAssign, _assignCard, null),
      ('Radar', DemoAdminOffers.radarGroup, _groupCard, 'radar-match-'),
    ]) {
      testWidgets('$name card: it leaves without a word, never "Taken by '
          'another driver"', (tester) async {
        final dispatch = await _online(tester, [offer]);
        dispatch.answer = (_) => const ClaimResult.networkError();
        await _until(tester, find.byKey(card));
        if (match == null) {
          await _accept(tester);
        } else {
          await _frames(tester, const Duration(milliseconds: 900));
          await tester.tap(find.byKey(ValueKey('$match${offer.id}')));
          await _frames(tester, const Duration(milliseconds: 900));
        }
        expect(dispatch.claims, [offer.id]);
        expect(find.byKey(card), findsOneWidget);
        final missed = ExclusiveAnswers.instance.missedInRow;
        final said = _said.toList();
        dispatch.withdraw(
          offer.id,
          OfferGoneReason.fromWire('claimed'),
          tripId: offer.tripId,
        );
        await _frames(tester, const Duration(milliseconds: 1200));
        expect(find.byKey(card), findsNothing);
        await _frames(tester, const Duration(seconds: 2));
        expect(_said.skip(said.length).where(_gone.contains), isEmpty);
        expect(ExclusiveAnswers.instance.missedInRow, missed);
        await _leave(tester);
      });
    }
  });
}
