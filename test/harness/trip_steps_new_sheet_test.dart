// The phone run's own steps (integration_test/staging/trip_steps.dart) on the
// real ride page. The run itself needs a phone in Test Lab and the staging
// server, so a new look of the ride could break its finders unseen: here the
// same steps are done on the demo ride and on a ride paid in the car.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/pickup_pin_sheet.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/staging/driver_steps.dart';
import '../../integration_test/staging/trip_steps.dart';
import '../movera_credit/_credit_harness.dart';

Finder _stage(String name) => byKey('active-ride-panel-$name');

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _demoRide(WidgetTester tester) async {
  _phone(tester);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: AcceptRide(
          locationRepository: NoGps(),
          activeRideRepository: MemoryActiveRideRepository(),
          waybillRepository: InMemoryWaybillRepository.instance,
        ),
      ),
    ),
  );
  await CreditHarness.frames(tester, 20);
}

void main() {
  final before = DriverRuntimeConfig.current;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    InMemoryWaybillRepository.instance.reset();
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      liveMapTicker: false,
    );
  });
  tearDown(() {
    DriverRuntimeConfig.current = before;
    InMemoryWaybillRepository.instance.reset();
  });

  testWidgets('the sheet is opened by its head, and to the top', (
    tester,
  ) async {
    await _demoRide(tester);
    expect(tripSheetFace(), 'compact');
    await openTripFace(tester, 'middle');
    expect(tripSheetFace(), isNot('compact'));
    await openTripFace(tester, 'full');
    expect(tripSheetFace(), 'full');
    await openTripFace(tester, 'compact');
    expect(tripSheetFace(), 'compact');
    await CreditHarness.close(tester);
  });

  testWidgets('Arrived, then Start trip, are taken', (tester) async {
    await _demoRide(tester);
    expect(await tapTripControl(tester, 'active-ride-arrived-button'), isTrue);
    await CreditHarness.frames(tester, 20);
    expect(_stage('waitingForRider'), findsOneWidget);
    expect(await holdPrimary(tester), isTrue);
    expect(_stage('onTrip'), findsOneWidget);
    await CreditHarness.close(tester);
  });

  testWidgets('safety opens with the sheet up, as after a call', (
    tester,
  ) async {
    await _demoRide(tester);
    await openTripFace(tester, 'middle');
    expect(
      await tapTripControl(
        tester,
        'active-ride-safety-button',
        face: 'compact',
      ),
      isTrue,
    );
    await CreditHarness.frames(tester, 20);
    expect(find.byType(SafetyToolKits), findsOneWidget);
    expect(find.byKey(const ValueKey('safety-sos')), findsOneWidget);
    await backToTrip(tester);
    expect(onTripTop(), isTrue);
    await CreditHarness.close(tester);
  });

  testWidgets('call, chat and the waybill are in reach', (tester) async {
    await _demoRide(tester);
    for (final (key, face) in const [
      ('active-ride-message-rider', 'middle'),
      ('active-ride-call-rider', 'middle'),
      ('current-waybill-shortcut', 'full'),
      ('current-trip-more', 'full'),
    ]) {
      expect(
        await revealTripControl(tester, byKey(key), face: face),
        isTrue,
        reason: key,
      );
    }
    await CreditHarness.close(tester);
  });

  testWidgets('Finish trip, then Collect cash, open the cash page', (
    tester,
  ) async {
    _phone(tester);
    final h = CreditHarness();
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
              initialStage: ActiveRideStage.onTrip,
              fare: '250,00 kr',
              riderFare: '250,00 kr',
              paidByCash: true,
              cashToCollect: '250,00 kr',
              pickupAddress: 'Sergels torg',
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
    // The run looks for the button right after the drive, sheet down.
    expect(tripSheetFace(), 'compact');
    expect(
      await revealTripControl(tester, byKey('active-ride-finish-trip')),
      isTrue,
    );
    expect(await holdTripControl(tester, 'active-ride-finish-trip'), isTrue);
    expect(await tapTripControl(tester, 'active-ride-collect-cash'), isTrue);
    await CreditHarness.frames(tester, 10);
    expect(byKey('cash-collect-sheet'), findsOneWidget);
    await CreditHarness.close(tester);
    await h.dispose();
  });

  testWidgets('the rider\'s code is typed and sent', (tester) async {
    _phone(tester);
    final sent = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPickupPinSheet(
                context,
                submit: (pin) async {
                  sent.add(pin);
                  return const PickupPinOutcome(PickupPinResult.ok);
                },
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await CreditHarness.frames(tester, 12);
    expect(byKey('pickup-pin-field'), findsOneWidget);
    await answerStepSheets(tester, pin: '4821');
    await CreditHarness.frames(tester, 30);
    expect(sent, ['4821']);
    expect(byKey('pickup-pin-field'), findsNothing);
    await CreditHarness.close(tester);
  });

  testWidgets('stars, waybill and Done on Ride completed take a touch', (
    tester,
  ) async {
    _phone(tester);
    InMemoryWaybillRepository.instance.setLastForTesting(
      WaybillRecord(
        tripId: 'ride-001',
        statusLabel: 'Completed',
        issuedAt: DateTime(2026, 12, 24, 10),
        fare: '126,75 kr',
        service: 'Comfort',
        riderName: 'Rider',
        pickup: 'Central Station',
        dropoff: 'Södermalm',
        source: WaybillRecord.moveraRadarSource,
        driverName: 'Driver',
        vehicle: 'Vehicle',
        licensePlate: 'ABC 123',
        passengerCapacity: 4,
      ),
    );
    final session = DriverSessionController(initialOnline: true);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: DriverRideCompleted(
            sessionController: session,
            waybillRepository: InMemoryWaybillRepository.instance,
          ),
        ),
      ),
    );
    await CreditHarness.frames(tester, 30);
    for (final key in const [
      'rider-rating-star-5',
      'ride-completed-waybill',
      'ride-completed-done',
    ]) {
      expect(byKey(key), findsOneWidget, reason: key);
      await tester.ensureVisible(byKey(key));
      await tester.pump(const Duration(milliseconds: 300));
      expect(byKey(key).hitTestable(), findsOneWidget, reason: key);
    }
    await CreditHarness.close(tester);
  });
}
