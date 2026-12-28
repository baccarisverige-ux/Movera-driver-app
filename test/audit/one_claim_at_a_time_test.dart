import 'package:movera/core/money/money.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

// Tapping machine fault 5 (seed 1): one ride at a time in the active place.
// While an Exclusive Accept (a booked ride, an admin assign) waits for
// dispatch, a Radar Match was still sent; the server accepts both, so the
// app held two trips and every save failed with "Another trip owns the
// active snapshot". A Match must wait like it does during another Match.

/// Dispatch whose claims the test answers.
class _Dispatch implements DispatchRepository {
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;

  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();

  final _nearby = StreamController<List<RideOffer>>.broadcast();
  List<RideOffer> offers = const [];
  final claims = <Completer<ClaimResult>>[];

  void publish(List<RideOffer> next) {
    offers = List<RideOffer>.unmodifiable(next);
    _nearby.add(offers);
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
  Future<ClaimResult> claimOffer(String offerId) {
    final claim = Completer<ClaimResult>();
    claims.add(claim);
    return claim.future;
  }
}

/// A short Radar trip that ends near the 07:40 pickup: it fits the gap.
final _toward = RideOffer(
  id: 'toward',
  category: 'Comfort',
  fare: Money(minorUnits: 8810, currency: 'SEK'),
  rating: '4.92',
  riderName: 'Sara',
  pickupMinutes: 2,
  pickupKm: 0.8,
  tripMinutes: 6,
  tripKm: 3.1,
  pickup: 'Tegnérgatan, Stockholm',
  dropoff: 'Odengatan, Stockholm',
  pickupPosition: const GeoPoint(59.3335, 18.0610),
  dropoffPosition: const GeoPoint(59.3380, 18.0700),
  isNearby: true,
  followsDestination: false,
);

Future<void> _frames(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

/// Home with the 07:40 ride accepted, online, with "toward" on the deck.
/// With [deck] false it returns once the Radar is on.
Future<_Dispatch> _pumpHome(
  WidgetTester tester, {
  List<RideOffer>? offers,
  bool deck = true,
  bool acceptedRide = true,
}) async {
  if (acceptedRide) {
    ScheduledRideStore.answer('Gamla vägen, Stockholm', accepted: true);
  }
  final dispatch = _Dispatch()..publish(offers ?? [_toward]);
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  await tester.binding.setSurfaceSize(const Size(375, 812));
  addTearDown(() => tester.binding.setSurfaceSize(null));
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
  // Radar on, as the driver does.
  tester
      .widget<GestureDetector>(
        find.byKey(const ValueKey<String>('trip-radar-touch-target')),
      )
      .onTap!
      .call();
  await _frames(tester, const Duration(milliseconds: 1500));
  if (!deck) {
    return dispatch;
  }
  await _frames(
    tester,
    DriverOfferRules.current.exclusiveAcceptTime +
        const Duration(milliseconds: 3500),
  );
  expect(
    find.byKey(const ValueKey<String>('radar-offer-card-toward')),
    findsOneWidget,
  );
  return dispatch;
}

Future<void> _end(WidgetTester tester) async {
  tester.takeException();
  await tester.pumpWidget(const SizedBox());
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
  });
  tearDown(() => ScheduledRideRules.current = const ScheduledRideRules());

  testWidgets('seed 1: a Home Radar Match on a booked ride waits, and the '
      'full Radar list sends no second Match meanwhile', (tester) async {
    // The booked ride comes as a Radar card (as reservation-gamla-vagen in
    // the demo); a live trip is on the Radar too.
    final booked = RideOffer(
      id: 'booked',
      category: 'Comfort',
      fare: Money(minorUnits: 12800, currency: 'SEK'),
      rating: '4.9',
      riderName: 'Alva',
      pickupMinutes: 16,
      pickupKm: 2.1,
      tripMinutes: 19,
      tripKm: 9.4,
      pickup: 'Gamla vägen, Stockholm',
      dropoff: 'Solna centrum, Solna',
      pickupPosition: const GeoPoint(59.3335, 18.0610),
      dropoffPosition: const GeoPoint(59.3600, 18.0000),
      isNearby: true,
      followsDestination: false,
      bookedTime: '07:40',
    );
    final dispatch = await _pumpHome(
      tester,
      offers: [booked, _toward],
      deck: false,
      acceptedRide: false,
    );
    await _frames(
      tester,
      DriverOfferRules.current.exclusiveAcceptTime +
          const Duration(milliseconds: 3500),
    );
    final homeMatch = find.byKey(const ValueKey<String>('radar-match-booked'));
    // The first 0.4 s after the sheet is up take no touch (owner 24 Dec).
    await _frames(tester, const Duration(milliseconds: 900));
    expect(homeMatch.hitTestable(), findsOneWidget);
    await tester.tap(homeMatch.hitTestable());
    await tester.pump();
    expect(dispatch.claims, hasLength(1), reason: 'the booked Match is sent');

    // The machine went on by the radar ring to the full list. Under the
    // Radar trips' sheet the ring takes no touch now (owner 24 Dec), and the
    // island is held during a claim: there is no way to a second Match.
    final ring = find.byKey(const ValueKey<String>('trip-radar-touch-target'));
    expect(ring.hitTestable(), findsNothing);
    for (var i = 0; i < 2; i++) {
      final r = tester.getRect(ring.first);
      await tester.tapAt(Offset(r.center.dx, r.top + 12));
      await _frames(tester, const Duration(milliseconds: 800));
      // The island: its offers line or the claim's own notice.
      await tester.tapAt(
        Offset(tester.getSize(find.byType(DriverHome)).width / 2, 60),
      );
      await _frames(tester, const Duration(milliseconds: 800));
    }
    expect(find.byType(RideRequests), findsNothing);
    for (final match
        in find
            .byWidgetPredicate(
              (w) =>
                  w is GestureDetector && '${w.key}'.contains('radar-match-'),
            )
            .evaluate()) {
      expect((match.widget as GestureDetector).onTap, isNull);
    }
    await tester.pump();
    expect(
      dispatch.claims,
      hasLength(1),
      reason: 'one ride at a time: no second Match while the first waits',
    );
    await _end(tester);
  });
}
