// The support trip picker, driver new design P2 (wtrip5, calendar wtrip3):
// what it lists, and that it hands back the chosen trip's id and nothing
// else. C connects "Problem with a ride" to it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
              (await Navigator.of(c).push<TripPick>(
                MaterialPageRoute(
                  builder: (_) => TripPickerPage(
                    clock: () => pickerNow,
                    load: () async => pickerTrips(),
                  ),
                ),
              ))?.trip?.tripId,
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
    // driver-support-2: one row of filters; "Previous week" is in the
    // calendar now.
    for (final filter in [
      tr.rcDateLabel,
      tr.filterAll,
      tr.tripPickerFinished,
      tr.tripPickerCancelled,
    ]) {
      expect(find.text(filter), findsOneWidget, reason: filter);
    }
    expect(find.text(tr.payoutPrevWeek), findsNothing);
    expect(shownIds(tester).take(3), ['MV-48213', 'MV-48190', 'MV-48157']);
    expect(shownIds(tester), hasLength(10));
    expect(find.text('Centralstationen, Stockholm'), findsOneWidget);
    expect(find.text('${tr.today} • 21:14'), findsOneWidget);
    expect(find.text('${tr.yesterday} • 22:31'), findsOneWidget);
    // No money: the row has only his earnings, never the trip's total.
    expect(find.text('MV-48213'), findsOneWidget);
    expect(find.textContaining('kr'), findsNothing);
    // A cancelled trip shows how it ended (the contract words).
    expect(
      find.text('MV-47988 • ${tr.swTripStatusCancelledByRider}'),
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

  testWidgets('Previous week: one tap in the calendar, only 14 to 20 '
      'December', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trip-picker-previous-week')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.tripPickerShow(2)));
    await tester.pumpAndSettle();
    expect(shownIds(tester), ['MV-47001', 'MV-46950']);
  });

  testWidgets('the days and the status work together; the cross on the chip '
      'takes only the days away', (tester) async {
    await open(tester);
    Future<void> tapKey(String key) async {
      // The test font is wide: the row of filters scrolls.
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    await tapKey('trip-picker-status-cancelled');
    expect(shownIds(tester), ['MV-47988']);
    await tapKey('trip-picker-status-finished');
    expect(shownIds(tester), hasLength(9));
    expect(shownIds(tester), isNot(contains('MV-47988')));

    await tapKey('trip-picker-pick-date');
    await tapKey('trip-picker-day-2026-12-23');
    // The calendar counts what the list will show.
    await tester.tap(find.text(tr.tripPickerShow(3)));
    await tester.pumpAndSettle();
    expect(shownIds(tester), ['MV-47941', 'MV-47902', 'MV-47880']);
    expect(find.text('23 Dec'), findsOneWidget);
    expect(find.text(tr.rcDateLabel), findsNothing);
    await tapKey('trip-picker-status-cancelled');
    expect(shownIds(tester), ['MV-47988']);

    await tapKey('trip-picker-clear-date');
    expect(find.text(tr.rcDateLabel), findsOneWidget);
    expect(find.text('23 Dec'), findsNothing);
    expect(shownIds(tester), ['MV-47988']);
    await tapKey('trip-picker-status-all');
    expect(shownIds(tester), hasLength(10));
  });

  testWidgets('no trip for the filters: the page says so', (tester) async {
    await open(tester);
    final cancelled = find.byKey(
      const ValueKey('trip-picker-status-cancelled'),
    );
    await tester.ensureVisible(cancelled);
    await tester.pumpAndSettle();
    await tester.tap(cancelled);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('trip-picker-pick-date')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trip-picker-pick-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trip-picker-day-2026-12-24')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trip-picker-show')));
    await tester.pumpAndSettle();
    expect(shownIds(tester), isEmpty);
    expect(find.text(tr.tripPickerNone), findsOneWidget);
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
