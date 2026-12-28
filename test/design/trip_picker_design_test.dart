import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';

import '../support/trip_picker_fixtures.dart';
import 'design_pages_harness.dart';

/// The support trip picker in the new design (approved pictures wtrip5 and
/// wtrip3, the calendar): 393 x 852, English (and Swedish, the pictures'
/// language), its pictures when DESIGN_SHOTS is set. Example trips only.
void main() {
  setUpAll(loadDesignFonts);
  tearDown(() => DriverAppTexts.language = 'en');

  Future<GlobalKey> pump(WidgetTester t) async {
    final key = await pumpDesignPage(
      t,
      TripPickerPage(clock: () => pickerNow, load: () async => pickerTrips()),
    );
    await t.pumpAndSettle();
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pumpAndSettle();
    return key;
  }

  for (final lang in ['en', 'sv']) {
    testWidgets('trip picker 393 x 852 $lang (wtrip5)', (t) async {
      DriverAppTexts.language = lang;
      final key = await pump(t);
      expect(find.text(tr.tripPickerTitle), findsOneWidget);
      expect(find.text(tr.tripPickerChoose), findsWidgets);
      expect(t.takeException(), isNull);
      await designShot(t, key, 'trip_picker_$lang');
    });

    testWidgets('trip picker calendar 393 x 852 $lang (wtrip3)', (t) async {
      DriverAppTexts.language = lang;
      final key = await pump(t);
      await t.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
      await t.pumpAndSettle();
      await t.tap(find.text(tr.tripPickerSeveralDays));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-14')));
      await t.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-20')));
      await t.pumpAndSettle();
      expect(find.text(tr.tripPickerShow(2)), findsOneWidget);
      expect(t.takeException(), isNull);
      await designShot(t, key, 'trip_picker_calendar_$lang');
    });
  }
}
