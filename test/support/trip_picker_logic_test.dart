import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/support/trip_picker_logic.dart';

TripHistoryRecord _trip(String id, DateTime? at) => TripHistoryRecord(
  tripId: id,
  riderName: 'R',
  whenLabel: '',
  pickup: 'A',
  dropoff: 'B',
  fare: '100 kr',
  category: 'Movera',
  distance: '1 km',
  duration: '5 min',
  completedAt: at,
);

List<String> _ids(List<TripHistoryRecord> l) => [for (final r in l) r.tripId];

void main() {
  // Fixed clocks only: never the real one (the 00:02 rule).
  final newYear = DateTime(2027, 1, 1, 0, 2); // a Friday, 00:02

  group('day of a trip', () {
    test('two minutes after midnight: 23:58 is yesterday, 00:01 today', () {
      expect(
        tripPickerDay(DateTime(2026, 12, 31, 23, 58), now: newYear),
        TripPickerDay.yesterday,
      );
      expect(
        tripPickerDay(DateTime(2027, 1, 1, 0, 1), now: newYear),
        TripPickerDay.today,
      );
      expect(
        tripPickerDay(DateTime(2026, 12, 30, 12), now: newYear),
        TripPickerDay.earlier,
      );
    });

    test('the first of March: yesterday is the last day of February', () {
      expect(
        tripPickerDay(
          DateTime(2027, 2, 28, 22),
          now: DateTime(2027, 3, 1, 0, 2),
        ),
        TripPickerDay.yesterday,
      );
    });
  });

  group('trips shown', () {
    final all = [
      _trip('old', DateTime(2026, 12, 20, 10)), // Sunday the week before last
      _trip('mon', DateTime(2026, 12, 21, 0, 0)), // Monday, last week
      _trip('sun', DateTime(2026, 12, 27, 23, 59)), // Sunday, last week
      _trip('this', DateTime(2026, 12, 28, 0, 1)), // Monday, this week
      _trip('new', DateTime(2027, 1, 1, 0, 1)),
      _trip('undated', null),
    ];

    test('recent: newest first, an undated trip last, limit kept', () {
      expect(_ids(tripsForPicker(all, const RecentTrips(), now: newYear)), [
        'new',
        'this',
        'sun',
        'mon',
        'old',
        'undated',
      ]);
      expect(
        _ids(tripsForPicker(all, const RecentTrips(limit: 2), now: newYear)),
        ['new', 'this'],
      );
    });

    test('previous week: Monday 00:00 to Sunday 23:59, across New Year', () {
      expect(_ids(tripsForPicker(all, const PreviousWeek(), now: newYear)), [
        'sun',
        'mon',
      ]);
    });

    test('previous week on a Monday at 00:02 is the week just ended', () {
      expect(
        _ids(
          tripsForPicker(
            all,
            const PreviousWeek(),
            now: DateTime(2026, 12, 28, 0, 2),
          ),
        ),
        ['sun', 'mon'],
      );
    });

    test('a chosen day: only that day, newest first', () {
      expect(
        _ids(tripsForPicker(all, OnDay(DateTime(2026, 12, 27)), now: newYear)),
        ['sun'],
      );
      expect(
        tripsForPicker(all, OnDay(DateTime(2026, 12, 29)), now: newYear),
        isEmpty,
      );
    });
  });
}
