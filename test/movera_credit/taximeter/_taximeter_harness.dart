import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../_credit_harness.dart';

/// Contract v0.18.209 `moveraCredit.taximeter` (owner 2026-12-11): the
/// server's `TripProjection.taximeter` / `CompletePreview.taximeter`
/// `{ fixedPrice, collectFromRider, moveraPart, final }`.
Map<String, dynamic> taximeter({
  required int fixed,
  required int collect,
  required int movera,
  required bool isFinal,
}) => {
  'fixedPrice': sek(fixed),
  'collectFromRider': sek(collect),
  'moveraPart': sek(movera),
  'final': isFinal,
};

/// Opens the live trip at [stage] with the sheet at its middle point.
Future<void> openTripAt(
  WidgetTester tester,
  CreditHarness h,
  ActiveRideStage stage,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final session = DriverSessionController(initialOnline: true);
  addTearDown(session.dispose);
  await tester.pumpWidget(
    DriverRuntimeScope(
      session: session,
      homeBuilder: () => const SizedBox(),
      account: h.account,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: AcceptRide(
            tripId: 'live-trip',
            initialStage: stage,
            riderName: 'Passenger',
            fare: '250,00 kr',
            riderFare: '250,00 kr',
            paidByCash: true,
            cashToCollect: '250,00 kr',
            category: 'Economy',
            matchedVia: WaybillRecord.moveraRadarSource,
            pickupAddress: 'Sergels torg',
            pickupArea: '',
            pickupPosition: const LatLng(59.3326, 18.0649),
            dropoffAddress: 'Klockarvägen 37, Södertälje',
            dropoffPosition: const LatLng(59.2411, 17.6031),
            locationRepository: NoGps(),
            activeRideRepository: MemoryActiveRideRepository(),
            sessionController: session,
            waybillRepository: InMemoryWaybillRepository.instance,
          ),
        ),
      ),
    ),
  );
  await CreditHarness.frames(tester, 20);
  tester
      .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
      .controller!
      .animatePanelToSnapPoint();
  await CreditHarness.frames(tester, 16);
}

/// [text] inside the first card with [key] (the trip screen builds the
/// card in the middle sheet and in the full sheet).
Finder inCard(String key, String text) => find.descendant(
  of: find.byKey(ValueKey<String>(key)).first,
  matching: find.text(text),
);
