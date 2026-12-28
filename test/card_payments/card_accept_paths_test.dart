import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// Fable review 2026-12-14: the Radar list (ride_requests.dart) and the
/// Home Radar card (home_offer_radar.dart) pass the server's wire
/// paymentMethod into the trip, so a card ride says "Paid by card – collect
/// nothing"; a cash ride keeps its cash box. Fails before: both paths left
/// paymentMethod null.
RideOffer _offer(String method) => RideOffer(
  id: 'far',
  category: 'Comfort',
  fare: const Money(minorUnits: 12000, currency: 'SEK'),
  driverEarnings: Money(minorUnits: 9000, currency: 'SEK'),
  rating: '4.92',
  riderName: 'Sara',
  pickupMinutes: 8,
  pickupKm: 3.5,
  tripMinutes: 12,
  tripKm: 6.1,
  pickup: 'Tegnérgatan, Stockholm',
  dropoff: 'Odengatan, Stockholm',
  pickupPosition: const GeoPoint(59.3335, 18.0610),
  dropoffPosition: const GeoPoint(59.3380, 18.0700),
  isNearby: true,
  followsDestination: false,
  payment: method == 'cash' ? 'Cash' : 'Card',
  paymentMethod: method,
);

/// Dispatch whose claims the test answers.
class _Dispatch implements DispatchRepository {
  _Dispatch(this.offers);

  final List<RideOffer> offers;
  final claims = <Completer<ClaimResult>>[];

  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;

  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream<List<RideOffer>>.multi((sink) {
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

Future<void> _frames(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

void _headless() {
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
}

AcceptRide _trip(WidgetTester tester) =>
    tester.widget<AcceptRide>(find.byType(AcceptRide, skipOffstage: false));

/// The collect sheet as the trip opens it (accept_ride_trip.dart:
/// `paidByCard: isCardPaymentMethod(widget.paymentMethod)`).
Future<void> _sheetOf(WidgetTester tester, AcceptRide trip) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: CashCollectSheet(
          fare: trip.fare,
          cash: trip.cashToCollect ?? trip.fare,
          riderName: 'Sara',
          live: true,
          paidByCard: isCardPaymentMethod(trip.paymentMethod),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  tearDown(DriverAppTexts.reset);
  setUp(() {
    DriverAppTexts.language = 'en';
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
    WaybillStore.reset();
  });

  Future<AcceptRide> viaList(WidgetTester tester, RideOffer offer) async {
    _headless();
    final dispatch = _Dispatch([offer]);
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) =>
            MaterialApp(home: RideRequests(dispatchRepository: dispatch)),
      ),
    );
    await tester.pump();
    final match = find.byKey(const ValueKey<String>('radar-match-far'));
    await tester.ensureVisible(match);
    await tester.tap(match);
    await tester.pump();
    dispatch.claims.single.complete(ClaimResult.success(offer));
    await _frames(tester, const Duration(seconds: 2));
    final trip = _trip(tester);
    tester.takeException();
    await tester.pumpWidget(const SizedBox());
    await _frames(tester, const Duration(seconds: 1));
    tester.takeException();
    return trip;
  }

  Future<AcceptRide> viaHome(WidgetTester tester, RideOffer offer) async {
    _headless();
    final dispatch = _Dispatch([offer]);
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
    tester
        .widget<GestureDetector>(
          find.byKey(const ValueKey<String>('trip-radar-touch-target')),
        )
        .onTap!
        .call();
    await _frames(
      tester,
      DriverOfferRules.current.exclusiveAcceptTime +
          const Duration(milliseconds: 5000),
    );
    // The first 0.4 s after the sheet is up take no touch (owner 24 Dec).
    await _frames(tester, const Duration(milliseconds: 900));
    await tester.tap(find.byKey(const ValueKey<String>('radar-match-far')));
    await tester.pump();
    dispatch.claims.single.complete(ClaimResult.success(offer));
    await _frames(tester, const Duration(seconds: 2));
    final trip = _trip(tester);
    tester.takeException();
    await tester.pumpWidget(const SizedBox());
    return trip;
  }

  final paths = <String, Future<AcceptRide> Function(WidgetTester, RideOffer)>{
    'Radar list': viaList,
    'Home Radar card': viaHome,
  };
  for (final path in paths.entries) {
    for (final method in ['card', 'apple_pay']) {
      testWidgets('${path.key}: a $method ride is paid by card', (
        tester,
      ) async {
        final trip = await path.value(tester, _offer(method));
        expect(trip.paymentMethod, method);
        expect(trip.paidByCash, isFalse);
        expect(isCardPaymentMethod(trip.paymentMethod), isTrue);
        await _sheetOf(tester, trip);
        expect(find.text(tr.paidByCardCollectNothing), findsOneWidget);
        expect(find.byKey(const ValueKey('cash-collect-case')), findsNothing);
      });
    }

    testWidgets('${path.key}: a cash ride keeps the cash box', (tester) async {
      final trip = await path.value(tester, _offer('cash'));
      expect(trip.paymentMethod, 'cash');
      expect(trip.paidByCash, isTrue);
      expect(isCardPaymentMethod(trip.paymentMethod), isFalse);
      expect(trip.cashToCollect, '120,00 kr');
      await _sheetOf(tester, trip);
      expect(find.byKey(const ValueKey('cash-collect-case')), findsOneWidget);
      expect(find.textContaining('120,00'), findsWidgets);
      expect(find.text(tr.paidByCardCollectNothing), findsNothing);
    });
  }
}
