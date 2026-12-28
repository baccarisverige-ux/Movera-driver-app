import '../history/trip_history.dart';

/// Which day a trip in the support trip picker belongs to (wtrip5:
/// "Today • 21:14", "Yesterday • 22:31", else the date). The words come
/// from the page; this only decides the day, always against a given [now].
enum TripPickerDay { today, yesterday, earlier }

/// What the trip picker shows: the driver's recent trips, the week before
/// this one, or one chosen day (wtrip5, calendar wtrip3).
sealed class TripPickerFilter {
  const TripPickerFilter();
}

class RecentTrips extends TripPickerFilter {
  const RecentTrips({this.limit = 20});
  final int limit;
}

/// The calendar week (Monday to Sunday) before the week of `now`.
class PreviousWeek extends TripPickerFilter {
  const PreviousWeek();
}

class OnDay extends TripPickerFilter {
  const OnDay(this.day);
  final DateTime day;
}

DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

TripPickerDay tripPickerDay(DateTime at, {required DateTime now}) {
  final local = at.toLocal();
  final today = _dayOf(now);
  final day = _dayOf(local);
  if (day == today) return TripPickerDay.today;
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return TripPickerDay.yesterday;
  }
  return TripPickerDay.earlier;
}

/// The trips for [filter], newest first. A trip with no completion time
/// cannot be placed on a day: it is only shown among the recent trips.
List<TripHistoryRecord> tripsForPicker(
  List<TripHistoryRecord> all,
  TripPickerFilter filter, {
  required DateTime now,
}) {
  final dated = [
    for (final r in all)
      if (r.completedAt != null) r,
  ]..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
  switch (filter) {
    case RecentTrips(:final limit):
      final undated = [
        for (final r in all)
          if (r.completedAt == null) r,
      ];
      return [...dated, ...undated].take(limit).toList();
    case PreviousWeek():
      final today = _dayOf(now);
      final thisMonday = DateTime(
        today.year,
        today.month,
        today.day - (today.weekday - DateTime.monday),
      );
      final lastMonday = DateTime(
        thisMonday.year,
        thisMonday.month,
        thisMonday.day - 7,
      );
      return [
        for (final r in dated)
          if (!_dayOf(r.completedAt!.toLocal()).isBefore(lastMonday) &&
              _dayOf(r.completedAt!.toLocal()).isBefore(thisMonday))
            r,
      ];
    case OnDay(:final day):
      final want = _dayOf(day);
      return [
        for (final r in dated)
          if (_dayOf(r.completedAt!.toLocal()) == want) r,
      ];
  }
}
