// The support trip picker, driver new design P2 (wtrip5, calendar wtrip3):
// what it lists, and that it hands back the chosen trip's id and nothing
// else. C connects "Problem with a ride" to it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';

import 'trip_picker_fixtures.dart';

void main() {
  setUp(() => DriverAppTexts.language = 'en');

  Future<List<String?>> open(WidgetTester tester) async {
    final picked = <String?>[];
    await tester.binding.setSurfaceSize(const Size(393, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => picked.add(
              (await Navigator.of(c).push<TripHistoryRecord>(
                MaterialPageRoute(
                  builder: (_) => TripPickerPage(
                    clock: () => pickerNow,
                    load: () async => pickerTrips(),
                  ),
                ),
              ))?.tripId,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return picked;
  }

  List<String> shownIds(WidgetTester tester) => [
    for (final w in tester.widgetList(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('trip-picker-row-'),
      ),
    ))
      (w.key! as ValueKey<String>).value.substring('trip-picker-row-'.length),
  ];

  testWidgets('the latest trips, newest first, with today and yesterday', (
    tester,
  ) async {
    await open(tester);
    expect(find.text(tr.tripPickerTitle), findsOneWidget);
    expect(find.text(tr.tripPickerLatest), findsOneWidget);
    expect(find.text(tr.payoutPrevWeek), findsOneWidget);
    expect(find.text(tr.acctPickDate), findsOneWidget);
    expect(shownIds(tester).take(3), ['MV-48213', 'MV-48190', 'MV-48157']);
    expect(shownIds(tester), hasLength(10));
    expect(find.text('Centralstationen, Stockholm'), findsOneWidget);
    expect(find.text('${tr.today} • 21:14'), findsOneWidget);
    expect(find.text('${tr.yesterday} • 22:31'), findsOneWidget);
    expect(find.text('244 kr • MV-48213'), findsOneWidget);
    // A cancelled trip shows how it ended (the contract words), no id.
    expect(
      find.text('0 kr • ${tr.swTripStatusCancelledByRider}'),
      findsOneWidget,
    );
  });

  testWidgets('Choose hands back that trip id and closes the page', (
    tester,
  ) async {
    final picked = await open(tester);
    await tester.tap(find.byKey(const ValueKey('trip-picker-choose-MV-48190')));
    await tester.pumpAndSettle();
    expect(picked, ['MV-48190']);
    expect(find.byType(TripPickerPage), findsNothing);
  });

  testWidgets('back closes without a trip', (tester) async {
    final picked = await open(tester);
    await tester.tap(find.byTooltip(tr.back));
    await tester.pumpAndSettle();
    expect(picked, [null]);
  });

  testWidgets('Previous week lists only 14 to 20 December', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('trip-picker-previous-week')));
    await tester.pumpAndSettle();
    expect(shownIds(tester), ['MV-47001', 'MV-46950']);
    expect(find.text(tr.tripPickerLatest), findsNothing);
  });

  testWidgets('Pick a date: one day, then Show n trips', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
    await tester.pumpAndSettle();
    expect(find.text(tr.tripPickerOneDay), findsOneWidget);
    expect(find.text(tr.tripPickerSeveralDays), findsOneWidget);
    expect(find.text(tr.tripPickerWholeWeek), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-23')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.tripPickerShow(4)));
    await tester.pumpAndSettle();
    expect(shownIds(tester), ['MV-47988', 'MV-47941', 'MV-47902', 'MV-47880']);
  });

  testWidgets('Pick a date: several days, a range of days', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.tripPickerSeveralDays));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-14')));
    await tester.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-20')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.tripPickerShow(2)));
    await tester.pumpAndSettle();
    expect(shownIds(tester), ['MV-47001', 'MV-46950']);
  });

  testWidgets('Pick a date: whole week takes Monday to Sunday', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.tripPickerWholeWeek));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-16')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.tripPickerShow(2)));
    await tester.pumpAndSettle();
    expect(shownIds(tester), ['MV-47001', 'MV-46950']);
  });

  testWidgets('days after today cannot be picked', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-28')));
    await tester.pumpAndSettle();
    // Still the first day's choice: nothing chosen, Show 0 trips is off.
    final show = tester.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const ValueKey('trip-picker-show')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(show.onPressed, isNull);
  });
}
