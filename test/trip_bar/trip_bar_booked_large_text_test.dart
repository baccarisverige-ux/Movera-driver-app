import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_bottom_bar.dart';
import 'package:movera/widgets/offer_badges.dart';

import '../plan/_logo_map.dart' show loadRealFonts;

/// Tapping machine fault 4 (seeds 45, 61, 152, 177): with a booked-ride
/// badge the trip bar's top row ran 9 px past the right edge at text 1.3
/// (89 px at 2.0). The badge now shrinks, never cut; at text 1.0 it is as
/// before.
/// At text 1.0 the next address keeps all the room it has on main: the
/// width left after the badge at its own size, the settings button and the
/// paddings (release session: a Flexible badge took half the free width).
Future<void> _pumpBar(WidgetTester tester, double width, String? booked) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: TripBottomBar(
            instruction: 'Navigate to pickup',
            address: 'Hornsgatan 100, Stockholm, a long address line',
            bookedTime: booked,
            onPreferences: () {},
            onTap: () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final width in <double>[320, 390, 700]) {
    testWidgets('text 1.0, $width px: the address keeps all the rest', (
      tester,
    ) async {
      // The badge at its own size, alone (as main's Row gives it).
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UnconstrainedBox(
              child: OfferBadge.reservation(
                '07:40',
                key: const ValueKey<String>('alone'),
              ),
            ),
          ),
        ),
      );
      final natural = tester.getSize(find.byKey(const ValueKey('alone'))).width;
      await _pumpBar(tester, width, '07:40');
      final address = find.byKey(const ValueKey('trip-bar-next-address'));
      // As drawn (after any shrink), with its 4 px.
      final shown = tester
          .getRect(find.byKey(const ValueKey<String>('trip-bar-booked')))
          .width;
      // No half-and-half: the text gets everything the badge does not use.
      expect(
        tester.getSize(address).width,
        moreOrLessEquals(width - 20 - 8 - shown - 4 - 48 - 8, epsilon: 0.5),
      );
      final cap = (width - 20 - 8 - 48 - 8) / 2;
      if (natural + 4 <= cap) {
        // It fits: exactly as on main, the badge at its own size.
        expect(shown, moreOrLessEquals(natural, epsilon: 0.5));
      }
    });
  }

  // Release session (badge limit): at text 1.0 the badge keeps its own
  // width as long as the next address keeps about 80 px; only past that it
  // shrinks. Half the room was too little at 360 and 320 px.
  for (final width in <double>[320, 360]) {
    testWidgets('text 1.0, $width px: the badge keeps its own width while '
        'the address keeps 80 px', (tester) async {
      // The phone's own fonts: the test font is about twice as wide.
      await loadRealFonts();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UnconstrainedBox(
              child: OfferBadge.reservation(
                '07:40',
                key: const ValueKey<String>('alone'),
              ),
            ),
          ),
        ),
      );
      final natural = tester.getSize(find.byKey(const ValueKey('alone'))).width;
      await _pumpBar(tester, width, '07:40');
      final badge = find.byKey(const ValueKey<String>('trip-bar-booked'));
      final address = find.byKey(const ValueKey('trip-bar-next-address'));
      final room = width - 20 - 8 - 48 - 8;
      // ignore: avoid_print
      print('$width: badge $natural, room $room');
      expect(room - natural - 4, greaterThanOrEqualTo(80), reason: 'premise');
      expect(
        tester.getRect(badge).width,
        moreOrLessEquals(natural, epsilon: 0.5),
      );
      expect(tester.getSize(address).width, greaterThanOrEqualTo(80));
      expect(tester.takeException(), isNull);
    });
  }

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
