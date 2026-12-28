import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

/// The way to the trip's options (waybill, destination, safety, cancel or
/// end early) since decision 318: the trip sheet up, then "more" on the
/// trip card. The top of the ride opens nothing. An on-trip offer lies over
/// the sheet: it is answered first.
Future<void> openTripOptions(WidgetTester tester) async {
  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  final more = find.byKey(const ValueKey<String>('current-trip-more'));
  for (var attempt = 0; attempt < 4; attempt++) {
    await refuseTripOffer(tester);
    tester
        .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .last
        .controller!
        .open();
    await frames(16);
    if (more.evaluate().isNotEmpty) break;
  }
  await tester.ensureVisible(more.first);
  await frames(2);
  await tester.tap(more.first);
  await tester.pump();
}

/// Refuses the on-trip offer lying over the ride, when there is one.
Future<void> refuseTripOffer(WidgetTester tester) async {
  final deny = find.byKey(const ValueKey('on-trip-radar-deny')).hitTestable();
  if (deny.evaluate().isEmpty) return;
  await tester.tap(deny);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The island's old tools (Ride check demo and more): no touch opens them
/// any more, their words and actions are still checked.
void openIslandTools(WidgetTester tester) => unawaited(
  tester
      .state<AdaptiveTripIslandState>(find.byType(AdaptiveTripIsland).first)
      .showTools(),
);
