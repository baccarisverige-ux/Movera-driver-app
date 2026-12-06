import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';

import '../../integration_test/headless_map_platform.dart';
import '_guest_fixtures.dart';

/// D6 (guest booking, v0.18.205 `guestBooking.history`): History shows the
/// guest with "Guest of `holder`"; the waybill keeps Passenger = the account
/// holder and adds a "Guest" row.
void main() {
  setUp(() => DriverAppTexts.language = 'en');

  TripHistoryRecord row({String? guest}) => TripHistoryRecord(
    tripId: 'trp_guest',
    riderName: 'Maria',
    guestName: guest,
    whenLabel: 'today',
    pickup: 'A, Stockholm',
    dropoff: 'B, Stockholm',
    fare: '180,00 kr',
    paymentMethod: 'Cash',
    category: 'Comfort',
    status: TripStatus.completed,
    completedAt: DateTime(2026, 12, 6, 9, 41),
  );

  Future<void> history(WidgetTester tester, TripHistoryRecord record) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final original = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
    await tester.pumpWidget(
      guestApp(
        DriverRideHistoryDetail(
          record: record,
          loadRideChecks: (_) async => const [],
          loadPath: (_) async => null,
          loadTip: (_) async => null,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  }

  testWidgets('History detail: the guest + "Guest of Maria"', (tester) async {
    await history(tester, row(guest: 'Ali Omar'));
    expect(find.text('Ali Omar'), findsOneWidget);
    expect(find.text('Guest of Maria'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('History detail, ordinary ride: no guest row', (tester) async {
    await history(tester, row());
    expect(find.textContaining('Guest of'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> waybill(WidgetTester tester, WaybillRecord record) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      guestApp(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showMoveraWaybillSheet(context, record),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('Waybill: Passenger stays Maria, adds "Guest: Ali Omar"', (
    tester,
  ) async {
    await waybill(tester, guestWaybill());
    expect(find.text('Passenger'), findsOneWidget);
    expect(find.text('Maria'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Ali Omar'), findsOneWidget);
    // The Guest row comes right after Passenger.
    final passengerY = tester.getTopLeft(find.text('Passenger')).dy;
    final guestY = tester.getTopLeft(find.text('Guest')).dy;
    expect(guestY, greaterThan(passengerY));
  });

  testWidgets('Waybill, ordinary ride: no Guest row', (tester) async {
    await waybill(tester, guestWaybill(guest: null));
    expect(find.text('Passenger'), findsOneWidget);
    expect(find.text('Guest'), findsNothing);
  });
}
