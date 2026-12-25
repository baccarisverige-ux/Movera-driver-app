import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/session/driving_time_clock.dart';
import 'package:movera/presentation/driver/driving%20logs/driving_logs.dart';

import 'rides_b_harness.dart';

/// Driving logs in the new design (approved picture wlog3): the server's
/// count (Driver.drivingTime) and nothing invented.
void main() {
  setUpAll(loadDesignFonts);

  final now = DateTime(2026, 12, 24, 0, 33);

  DrivingTimeClock clock({int driven = 320, bool reached = false}) =>
      DrivingTimeClock(now: () => now, rule: const DrivingRestRule())
        ..loadServer(
          drivenMinutes: driven,
          maxMinutes: 720,
          reached: reached,
          canDriveAt: reached ? now.add(const Duration(hours: 6)) : null,
          resetAfterOfflineHours: 6,
        );

  String text(WidgetTester t, String key) =>
      (t.widget<Text>(find.byKey(ValueKey(key)))).data!;

  testWidgets('the picture (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(
      t,
      DrivingLogs(clock: clock(), live: true),
    );
    expect(find.text('Driving logs'), findsOneWidget);
    expect(text(t, 'driving-logs-left'), '6 h 40 min');
    expect(text(t, 'driving-logs-driven'), '5 h 20 min');
    expect(text(t, 'driving-logs-limit'), '12 h');
    expect(text(t, 'driving-logs-rest'), '6 h');
    expect(text(t, 'driving-logs-state'), 'You can drive now');
    // The bar is the part already driven, as in the picture (5 h 20 of 12 h).
    expect(
      t
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      closeTo(320 / 720, 0.001),
    );
    // SPEC-BUILD P5: the "soon" sentence is not shown any more.
    expect(find.textContaining('once Movera counts them'), findsNothing);
    await designShot(t, key, 'wlog3-built');
  });

  testWidgets('no limit (maxMinutes 0): only what he drove', (t) async {
    final free = clock()
      ..loadServer(drivenMinutes: 725, maxMinutes: 0, reached: false);
    await pumpDesignPage(t, DrivingLogs(clock: free, live: true));
    expect(text(t, 'driving-logs-driven'), '12 h 05 min');
    expect(text(t, 'driving-logs-state'), 'You can drive now');
    for (final key in ['left', 'limit', 'rest']) {
      expect(find.byKey(ValueKey('driving-logs-$key')), findsNothing);
    }
    expect(find.text('left to drive'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('at the limit it says until when he rests, from the server', (
    t,
  ) async {
    await pumpDesignPage(
      t,
      DrivingLogs(clock: clock(driven: 720, reached: true), live: true),
    );
    expect(text(t, 'driving-logs-left'), '0 h 00 min');
    expect(text(t, 'driving-logs-state'), contains('06:33'));
    expect(find.text('You can drive now'), findsNothing);
  });

  testWidgets('the demo build still shows only the marked example', (t) async {
    await pumpDesignPage(t, DrivingLogs(clock: clock(), live: false));
    expect(find.text('Driving log preview'), findsOneWidget);
    expect(find.byKey(const ValueKey('driving-logs-left')), findsNothing);
  });

  testWidgets('back goes back', (t) async {
    final key = await pumpDesignPage(
      t,
      Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DrivingLogs(clock: clock(), live: true),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    expect(key.currentContext, isNotNull);
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byType(DrivingLogs), findsOneWidget);
    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    expect(find.byType(DrivingLogs), findsNothing);
  });
}
