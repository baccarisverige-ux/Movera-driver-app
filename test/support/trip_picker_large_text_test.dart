// The support trip picker at large text (SPEC-BUILD rule 5): text 2.0 on
// the smallest phone, every language: nothing overflows, every row keeps
// its Choose button, the calendar still picks and shows.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';

import 'trip_picker_fixtures.dart';

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  for (final lang in ['en', 'sv', 'fr']) {
    testWidgets('$lang 320 x 568 text 2.0: list and calendar', (t) async {
      DriverAppTexts.language = lang;
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(2),
            ),
            child: TripPickerPage(
              clock: () => pickerNow,
              load: () async => pickerTrips(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final choose = find.byKey(const ValueKey('trip-picker-choose-MV-48213'));
      expect(choose, findsOneWidget);
      expect(t.getSize(choose).height, greaterThanOrEqualTo(44));
      await t.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final day = find.byKey(const ValueKey('trip-picker-day-2026-12-23'));
      expect(t.getSize(day).height, greaterThanOrEqualTo(44));
      expect(t.getSize(day).width, greaterThanOrEqualTo(44));
      await t.tap(day);
      await t.pumpAndSettle();
      final show = find.text(tr.tripPickerShow(4));
      await t.scrollUntilVisible(
        show,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await t.tap(show);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('trip-picker-row-MV-47988')),
        findsOneWidget,
      );
    });
  }
}
