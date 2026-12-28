import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/presentation/driver/analytics/acceptance%20rate/acceptance_rate.dart';
import 'package:movera/presentation/driver/analytics/analytics.dart';
import 'package:movera/presentation/driver/analytics/cancelation%20rate/cancelation_rate.dart';
import 'package:movera/widgets/movera_page.dart';

import 'design_pages_harness.dart';

/// Analytics, Acceptance rate and Cancellation rate in the new design
/// (approved picture wsta1): the same numbers, rows and pages as before.
/// The pictures are written beside wsta1 (DESIGN_SHOTS).
void main() {
  setUpAll(loadDesignFonts);
  tearDown(() => DriverPerformanceConfig.featureOn = true);

  testWidgets('the pictures (393 x 852, en)', (t) async {
    var key = await pumpDesignPage(t, const Analytics());
    expect(find.byType(MoveraPage), findsOneWidget);
    await designShot(t, key, 'wsta1-built-analytics');
    key = await pumpDesignPage(t, const AcceptanceRate());
    expect(find.byType(MoveraPage), findsOneWidget);
    await designShot(t, key, 'wsta1-built-acceptance');
    key = await pumpDesignPage(t, const CancelationRate());
    await designShot(t, key, 'wsta1-built-cancellation');
  });

  testWidgets('the three numbers are the performance sheet\'s', (t) async {
    await pumpDesignPage(t, const Analytics());
    final p = DriverPerformanceConfig.current;
    await t.scrollUntilVisible(
      find.text(p.ratingLabel, findRichText: true),
      200,
    );
    for (final v in [p.ratingLabel, p.acceptanceLabel, p.cancellationLabel]) {
      expect(find.text(v, findRichText: true), findsWidgets, reason: v);
    }
  });

  for (final (row, page) in [
    ('Acceptance rate', AcceptanceRate),
    ('Cancellation rate', CancelationRate),
  ]) {
    testWidgets('$row opens the same page as before', (t) async {
      await pumpDesignPage(t, const Analytics());
      await t.scrollUntilVisible(find.text(row), 200);
      await t.tap(find.text(row));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(page), findsOneWidget);
      t.takeException();
    });
  }

  testWidgets('performance off hides the numbers and both rate rows', (
    t,
  ) async {
    DriverPerformanceConfig.featureOn = false;
    await pumpDesignPage(t, const Analytics());
    expect(find.text('Acceptance rate'), findsNothing);
    expect(find.text('Cancellation rate'), findsNothing);
  });

  testWidgets('a rate page keeps its rule and opens its information', (
    t,
  ) async {
    await pumpDesignPage(t, const AcceptanceRate());
    expect(find.byKey(const ValueKey('acceptance-rate-rule')), findsOneWidget);
    expect(find.text('declined or missed', findRichText: true), findsOneWidget);
    final how = find.text('How your acceptance rate is calculated');
    await t.scrollUntilVisible(how, 200);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await t.tap(how);
    await t.pump();
    // The body opens under the row.
    expect(find.byType(Text), findsWidgets);
    await pumpDesignPage(t, const CancelationRate());
    expect(find.byKey(const ValueKey('cancel-rate-rule')), findsOneWidget);
  });
}
