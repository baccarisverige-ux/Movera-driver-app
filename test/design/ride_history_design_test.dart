import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/ride%20history/cash_balance_sheet.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:movera/widgets/movera_page.dart';

import '../widget/home_suite/_helpers.dart';
import 'design_pages_harness.dart';

/// Earnings & history in the new design (approved picture whis1): the same
/// periods, totals, rows, keys and pages as before.
void main() {
  setUpAll(loadDesignFonts);
  setUpAll(loadDeferredScreens);

  testWidgets('the pictures (393 x 852, en)', (t) async {
    await seedCompletedRideForHistory();
    var key = await pumpDesignPage(t, const DriverRideHistory());
    expect(find.byType(MoveraPage), findsOneWidget);
    await designShot(t, key, 'whis1-built-history');
    await t.tap(find.byKey(const ValueKey('history-view-all-rides')));
    await t.pumpAndSettle();
    await designShot(t, key, 'whis1-built-all-rides');
  });

  testWidgets('the handlers: periods, all rides, back, a ride, the sheet', (
    t,
  ) async {
    await seedCompletedRideForHistory();
    await pumpDesignPage(t, const DriverRideHistory());
    expect(find.text('Earnings & history'), findsOneWidget);
    expect(find.text('View all 1 rides'), findsOneWidget);

    await t.tap(find.text('Month'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('history-month-back')), findsOneWidget);
    await t.tap(find.text('Today'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('history-month-back')), findsNothing);

    await t.tap(find.byKey(const ValueKey('history-all-rides-button')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('history-all-rides')), findsOneWidget);
    expect(find.text('All rides'), findsWidgets);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('history-overview')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('history-other-earnings')));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    Navigator.of(t.element(find.byType(BottomSheet))).pop();
    await t.pumpAndSettle();
  });

  testWidgets('a ride opens the same trip page', (t) async {
    await seedCompletedRideForHistory();
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => const MaterialApp(home: DriverRideHistory()),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('ride-001')), 200);
    await t.tap(find.byKey(const ValueKey('ride-001')));
    await t.pumpAndSettle();
    expect(find.byType(DriverRideHistoryDetail), findsOneWidget);
  });

  testWidgets('Other earnings: the picture, the trips, the total', (t) async {
    TripHistoryRecord trip(String id, String fare, String cash) =>
        TripHistoryRecord(
          tripId: id,
          riderName: 'Anna',
          whenLabel: '21/11/2026, 15:00',
          pickup: 'Central Station',
          dropoff: 'Arlanda',
          fare: fare,
          category: 'Comfort',
          paymentMethod: 'Cash',
          cashCollected: cash,
        );
    final key = await pumpDesignPage(
      t,
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: CashBalanceSheet(
            live: false,
            trips: [
              trip('a', '150,00 kr', '250,00 kr'),
              trip('b', '200,00 kr', '120,00 kr'),
            ],
          ),
        ),
      ),
    );
    await designShot(t, key, 'wall3-14-built-other-earnings');
    expect(find.text('Other earnings'), findsOneWidget);
    expect(find.byKey(const ValueKey('cash-balance-trip-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('cash-balance-trip-b')), findsOneWidget);
    expect(find.byKey(const ValueKey('cash-balance-total')), findsOneWidget);
    // −100 + 80: the driver owes Movera 20 kr, as today.
    expect(
      find.text('Total you owe Movera', findRichText: true),
      findsOneWidget,
    );
  });
}
