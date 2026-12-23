import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_bottom_bar.dart';

/// Tapping machine fault 4 (seeds 45, 61, 152, 177): with a booked-ride
/// badge the trip bar's top row ran 9 px past the right edge at text 1.3
/// (89 px at 2.0). The badge now shrinks, never cut; at text 1.0 it is as
/// before.
void main() {
  for (final scale in <double>[1.0, 1.3, 2.0, 3.12]) {
    for (final width in <double>[320, 390]) {
      testWidgets('trip bar with a booked ride at text $scale, $width px', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: TripBottomBar(
                  instruction: 'Navigate to pickup',
                  address: 'Hornsgatan 100, Stockholm',
                  bookedTime: '07:40',
                  onPreferences: () {},
                  onTap: () {},
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final badge = find.byKey(const ValueKey<String>('trip-bar-booked'));
        expect(badge, findsOneWidget);
        expect(tester.getRect(badge).right, lessThanOrEqualTo(width));
        expect(find.byTooltip('Trip settings').hitTestable(), findsOneWidget);
      });
    }
  }
}
