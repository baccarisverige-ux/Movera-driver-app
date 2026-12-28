// Owner 2026-12-25: from every place that opens it, the page Destination is
// the same sheet with the same line "Trips in your direction", and it closes
// back to where the driver was. One test for each place.
// Pictures: --dart-define=RIDE_SHOTS=/a/folder.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/presentation/driver/home/home.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_suite/_helpers.dart' show pumpHome, registerCommonSetUp;
import '../widget/home_top_harness.dart' show endTop, topFrames;

const _line = 'Trips in your direction';

/// The one look, whoever opened it.
void _samePage(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  expect(find.byType(DriverDestinationPicker), findsOneWidget);
  final sheet = byKey('destination-sheet');
  expect(sheet, findsOneWidget);
  Finder inside(Finder f) => find.descendant(of: sheet, matching: f);
  expect(inside(find.text('Destination')), findsOneWidget);
  expect(inside(find.text('Choose one address')), findsOneWidget);
  expect(inside(find.text(_line)), findsOneWidget);
  expect(inside(byKey('destination-sheet-handle')), findsOneWidget);
  expect(inside(byKey('destination-search')).hitTestable(), findsOneWidget);
  expect(inside(byKey('destination-card')), findsOneWidget);
  // The keyboard is open and the cursor in the field, as in the picture.
  final field = tester.widget<TextField>(byKey('destination-search'));
  expect(field.focusNode!.hasFocus, isTrue);
  expect(tester.testTextInput.isVisible, isTrue);
  // It lies over the page behind, to the end of the screen.
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final at = tester.getRect(sheet);
  expect(at.top, greaterThan(0));
  expect(at.left, 0);
  expect(at.width, screen.width);
  expect(at.bottom, screen.height);
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(byKey('destination-picker-back'));
  await topFrames(tester, 8);
  expect(find.byType(DriverDestinationPicker), findsNothing);
  expect(tester.takeException(), isNull);
}

void main() {
  group('Home', () {
    registerCommonSetUp();

    Future<void> open(WidgetTester tester) async {
      await tester.tap(byKey('destination-mode-open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));
    }

    Future<void> phone(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 874);
      addTearDown(tester.view.reset);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpHome(tester, const Size(402, 874));
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('its search button', (tester) async {
      await phone(tester);
      await open(tester);
      _samePage(tester);
      await _back(tester);
      expect(find.byType(DriverHome), findsOneWidget);
      expect(byKey('destination-mode-open').hitTestable(), findsOneWidget);
    });

    testWidgets('its search button when a destination is already set', (
      tester,
    ) async {
      await phone(tester);
      await open(tester);
      await tester.tap(byKey('destination-result-solna'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      await tester.tap(byKey('destination-confirm'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 420));
      }
      expect(find.byType(DriverDestinationPicker), findsNothing);
      await open(tester);
      _samePage(tester);
      await _back(tester);
      expect(find.byType(DriverHome), findsOneWidget);
    });
  });

  group('a ride', () {
    Future<void> ride(WidgetTester tester) => pumpSheet(
      tester,
      (_) => sheetRide(stage: ActiveRideStage.onTrip),
      top: 59,
    );

    testWidgets('the round button of the closed trip sheet', (tester) async {
      await ride(tester);
      expect(sheetAt(tester), lessThan(.1));
      await tester.tap(byKey('ride-sheet-search'));
      await topFrames(tester, 8);
      _samePage(tester);
      await shoot(tester, 'destination/place-closed-sheet');
      await _back(tester);
      expect(sheetAt(tester), lessThan(.1));
      expect(byKey('ride-sheet-search').hitTestable(), findsOneWidget);
      await endTop(tester);
    });

    testWidgets('the rolling button: over the open trip sheet, and back to '
        'it as it was', (tester) async {
      await ride(tester);
      await openSheet(tester);
      final open = sheetAt(tester);
      final top = sheetTop(tester);
      expect(open, greaterThan(.1));
      for (var i = 0; i < 2; i++) {
        await tester.drag(byKey('ride-roll-button'), const Offset(0, -45));
        await topFrames(tester, 5);
      }
      await shoot(tester, 'destination/place-open-sheet-before');
      await tester.tap(byKey('ride-roll-button'));
      await topFrames(tester, 8);
      _samePage(tester);
      // It covers the trip sheet: nothing of it can be touched.
      expect(tester.getRect(byKey('destination-sheet')).top, lessThan(top));
      expect(byKey('ride-roll-button').hitTestable(), findsNothing);
      await shoot(tester, 'destination/place-open-sheet');
      // Pulled down, half way: the trip sheet stands behind.
      final hand = await tester.startGesture(
        tester.getCenter(byKey('destination-sheet-handle')),
      );
      await hand.moveBy(const Offset(0, 30));
      await hand.moveBy(const Offset(0, 300));
      await tester.pump();
      await shoot(tester, 'destination/place-open-sheet-pulled');
      await hand.moveBy(const Offset(0, 300));
      await hand.up();
      await topFrames(tester, 8);
      expect(find.byType(DriverDestinationPicker), findsNothing);
      expect(sheetAt(tester), closeTo(open, .001));
      expect(sheetTop(tester), closeTo(top, .5));
      expect(byKey('ride-roll-button').hitTestable(), findsOneWidget);
      await endTop(tester);
    });

    testWidgets('"Destination" in the menu of the trip card', (tester) async {
      await ride(tester);
      await pullSheet(tester);
      await tester.ensureVisible(byKey('current-trip-more'));
      await topFrames(tester, 3);
      final open = sheetAt(tester);
      await tester.tap(byKey('current-trip-more'));
      await topFrames(tester, 8);
      await tester.ensureVisible(byKey('trip-destination-option'));
      await topFrames(tester, 2);
      await tester.tap(byKey('trip-destination-option'));
      await topFrames(tester, 10);
      _samePage(tester);
      expect(byKey('trip-destination-option'), findsNothing);
      await shoot(tester, 'destination/place-trip-card-menu');
      await _back(tester);
      expect(sheetAt(tester), closeTo(open, .001));
      await endTop(tester);
    });
  });
}
