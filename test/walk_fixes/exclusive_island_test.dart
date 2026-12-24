import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/components/reservation_island_face.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

/// Walk 2026-12-24 point 4 (REPORT-B, pictures 08, 33, 39 beside
/// wexc-final.png): the Exclusive island is a blue filled tick and one line
/// "Exclusive · Pickup N min" in the island's dark words, also for an
/// Exclusive that dispatch sends (it said "⚡ Exclusive ride").
class _Dispatch implements DispatchRepository {
  final _nearby = StreamController<List<RideOffer>>.broadcast();
  List<RideOffer> offers = const [];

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
  Future<ClaimResult> claimOffer(String offerId) async =>
      const ClaimResult.unavailable();

  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async => true;

  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();
}

const _exclusive = RideOffer(
  id: 'ex-1',
  tripId: 'trip-ex-1',
  riderName: 'Nils',
  category: 'Comfort',
  fare: Money(minorUnits: 7960, currency: 'SEK'),
  rating: '5.0',
  pickupMinutes: 3,
  pickupKm: 0.9,
  tripMinutes: 14,
  tripKm: 7.6,
  pickup: 'Kungsgatan 42, Stockholm',
  dropoff: 'Hornstull, Stockholm',
  pickupPosition: GeoPoint(59.3360, 18.0600),
  dropoffPosition: GeoPoint(59.3160, 18.0340),
  isNearby: true,
  followsDestination: false,
  kind: OfferKind.exclusive,
);

Future<void> _frames(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
  });

  testWidgets(
    'a dispatched Exclusive shows the Exclusive face, not "Exclusive ride"',
    (tester) async {
      final maps = GoogleMapsFlutterPlatform.instance;
      GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
      addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final dispatch = _Dispatch();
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
      dispatch.offers = const [_exclusive];
      dispatch._nearby.add(dispatch.offers);
      await _frames(tester, const Duration(seconds: 3));
      expect(
        IslandMessages.posted.map((m) => m.title),
        isNot(contains(HomeIslandNotices.exclusiveRide.title)),
      );
      expect(
        find.byKey(const ValueKey<String>('island-exclusive-face')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await _frames(tester, const Duration(seconds: 2));
    },
  );

  testWidgets('the face: a blue filled tick and one line of dark words', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: DigitalExclusiveFace(pickupMinutes: 4)),
        ),
      ),
    );
    final tick = tester.widget<SvgPicture>(
      find.byKey(const ValueKey<String>('island-exclusive-icon')),
    );
    expect(
      tick.colorFilter,
      const ColorFilter.mode(Color(0xFF058CFF), BlendMode.srcIn),
    );
    expect(
      (tick.bytesLoader as SvgAssetLoader).assetName,
      'assets/icons/solar_check_circle_bold.svg',
    );
    final words = tester.widget<Text>(
      find.byKey(const ValueKey<String>('island-exclusive')),
    );
    final span = words.textSpan!;
    final styles = <Color?>{};
    span.visitChildren((s) {
      if (s is TextSpan && (s.text ?? '').isNotEmpty) {
        styles.add(s.style?.color);
      }
      return true;
    });
    expect(styles, hasLength(1), reason: 'one colour for every word');
    expect(span.toPlainText(), 'Exclusive · Pickup 4 min');
  });
}
