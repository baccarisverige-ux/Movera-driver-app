import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show endTop, topFrames;

/// A ride's Safety tools ended 34 above the bottom of an iPhone's screen and
/// the ride showed under them. Their white reaches the edge; what is on them
/// stays where it was.
void main() {
  for (final (size, bottom) in const [
    (Size(402, 874), 34.0),
    (Size(375, 667), 0.0),
    (Size(320, 568), 0.0),
  ]) {
    testWidgets('the white reaches the bottom edge, ${size.width.toInt()}x'
        '${size.height.toInt()}, inset $bottom', (tester) async {
      await pumpSheet(
        tester,
        (_) => sheetRide(stage: ActiveRideStage.onTrip, justAccepted: false),
        size: size,
        top: bottom == 0 ? 20 : 59,
        bottom: bottom,
      );
      await topFrames(tester, 5);
      unawaited(
        showSafetyToolKitSheet<void>(
          tester.element(find.byType(AcceptRide)),
          duringTrip: true,
        ),
      );
      await topFrames(tester, 12);
      final white = tester.getRect(
        find
            .descendant(
              of: find.byType(SafetyToolKits),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    (w.decoration as BoxDecoration?)?.color == Colors.white,
              ),
            )
            .first,
      );
      expect(white.bottom, closeTo(size.height, .01));
      expect(white.width, size.width);
      final last = tester.getRect(byKey('safety-preferences'));
      // As before: 24 and twice the inset under the last row.
      expect(size.height - last.bottom, closeTo(24 + 2 * bottom, .01));
      expect(tester.takeException(), isNull);
      await endTop(tester);
    });
  }
}
