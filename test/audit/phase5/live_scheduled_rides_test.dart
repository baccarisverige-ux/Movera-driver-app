import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

import 'live_fixture.dart';

/// Audit Phase 1 R1 (S2): a live build listed the demo's sample
/// reservations (Lars, Södermalm → Bromma, 184 kr) as if they were real.
void main() {
  tearDown(() {
    LiveDriverServices.instance = null;
    ScheduledRideStore.reset();
  });

  testWidgets('live build: no sample rides, an honest empty state', (
    tester,
  ) async {
    installLive();
    ScheduledRideStore.reset();
    await tester.pumpWidget(const MaterialApp(home: ScheduledRidesScreen()));
    expect(find.text(tr.schedNoneYet), findsOneWidget);
    // Owner: an icon above the text, like the Radar list's empty state.
    final icon = tester.widget<MoveraPageIcon>(
      find.byKey(const ValueKey<String>('scheduled-rides-empty-icon')),
    );
    expect(icon.icon, MoveraIcon.calendar);
    expect(icon.size, 34);
    expect(
      tester.getTopLeft(find.byWidget(icon)).dy,
      lessThan(tester.getTopLeft(find.text(tr.schedNoneYet)).dy),
    );
    expect(find.textContaining('Preview — not binding'), findsNothing);
    expect(ScheduledRideStore.upcoming, isEmpty);
    await tester.tap(find.text(tr.schedAcceptedTab));
    await tester.pump();
    expect(find.textContaining('Bromma'), findsNothing);
    expect(find.text(tr.schedNoneYet), findsOneWidget);
  });

  testWidgets('demo build keeps its labelled samples', (tester) async {
    ScheduledRideStore.reset();
    await tester.pumpWidget(const MaterialApp(home: ScheduledRidesScreen()));
    expect(find.text(tr.schedNoneYet), findsNothing);
  });
}
