import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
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
}
