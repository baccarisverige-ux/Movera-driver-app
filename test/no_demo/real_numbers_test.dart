import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/analytics/acceptance%20rate/acceptance_rate.dart';
import 'package:movera/presentation/driver/analytics/analytics.dart';

import '../price_display/live_fake.dart';

/// Owner 24 December: "And no demo anymore. Must works." The approved
/// screens show the server's numbers in the real app.
void main() {
  // `Driver.performance` as the contract gives it on GET /driver/profile.
  Map<String, Object?> performance({
    int answerable = 100,
    int accepted = 92,
    int? pct = 92,
  }) => {
    'windowDays': 30,
    'from': '2026-11-24T00:00:00Z',
    'offersAnswerable': answerable,
    'offersAccepted': accepted,
    'tripsCancelled': 3,
    'ratingCount': 40,
    'acceptancePct': pct,
    'cancellationPct': 3,
    'rating': 5.0,
  };

  Future<void> page(WidgetTester tester, Map<String, Object?> json) =>
      tester.pumpWidget(
        MaterialApp(
          home: AcceptanceRate(
            performance: DriverPerformanceConfig.fromServer(json),
          ),
        ),
      );

  testWidgets('Acceptance rate: the counts of the server, 92 and 8', (
    tester,
  ) async {
    await page(tester, performance());
    expect(find.text('92'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    // Two hundred offers: counts, not shares.
    await page(tester, performance(answerable: 200, accepted: 184));
    expect(find.text('184'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('92%', findRichText: true), findsOneWidget);
  });

  testWidgets('too few offers, or an older server: as before', (tester) async {
    await page(tester, performance(answerable: 4, accepted: 3, pct: null));
    expect(find.text('3'), findsNothing);
    expect(find.text('1'), findsNothing);
    await page(tester, {'acceptancePct': 92});
    expect(find.text('92%', findRichText: true), findsNWidgets(2));
    expect(find.text('8%'), findsOneWidget);
  });

  testWidgets('Analytics live: no "will show here once" above his numbers', (
    tester,
  ) async {
    installLive();
    DriverPerformanceConfig.live.value = DriverPerformanceConfig.fromServer(
      performance(),
    );
    addTearDown(() {
      uninstallLive();
      DriverPerformanceConfig.live.value = null;
      DriverPerformanceConfig.featureOn = true;
    });
    await tester.pumpWidget(const MaterialApp(home: Analytics()));
    expect(find.text(tr.liveAnalyticsSoon), findsNothing);
    expect(find.text('92%', findRichText: true), findsWidgets);
    // Admin switched the numbers off: the words stay.
    DriverPerformanceConfig.featureOn = false;
    await tester.pumpWidget(
      const MaterialApp(home: Analytics(key: ValueKey('off'))),
    );
    expect(find.text(tr.liveAnalyticsSoon), findsOneWidget);
  });

  test('a ride brought back without a drop-off address names no city', () {
    final ride = AcceptRide.fromPersisted(
      const PersistedActiveRide(
        tripId: 'trip-1',
        stage: ActiveRideStage.onTrip,
        pickupLat: 48.85,
        pickupLng: 2.35,
        dropoffLat: 48.86,
        dropoffLng: 2.36,
      ),
    );
    expect(ride.dropoffAddress, tr.addressUnavailable);
  });
}
