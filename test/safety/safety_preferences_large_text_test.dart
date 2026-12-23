import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';

/// Tapping machine fault 2 (seeds 15, 72, 83, 84, 165, 170): at text 2.0 the
/// Safety preferences sheet was 151 px taller than the phone and the Ride
/// check row was cut off. From now on the sheet scrolls; at text 1.0 it
/// looks as before.
void main() {
  for (final scale in <double>[1.0, 1.6, 2.0, 3.12]) {
    testWidgets('Safety preferences at text $scale: no overflow, every row '
        'reachable', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, _) => MaterialApp(
            home: Scaffold(
              body: SafetyToolKits(
                duringTrip: false,
                launchEmergencyDial: () async => true,
                sendSos: () async => throw StateError('no SOS'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final open = find.byKey(const ValueKey('safety-preferences'));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final last = find.byKey(const ValueKey('ride-check-preference'));
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      expect(last.hitTestable(), findsOneWidget);
      expect(tester.getRect(last).bottom, lessThanOrEqualTo(844));
    });
  }
}
