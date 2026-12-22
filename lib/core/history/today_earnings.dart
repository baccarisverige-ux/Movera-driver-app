import 'package:flutter/foundation.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/money/money.dart';

/// Today's earnings for the island's TODAY face, on Home and on the trip
/// screen (driver-u125): the trips completed today on this phone, counted
/// as Ride history counts its Today. It was a sample figure before.
class TodayEarnings {
  TodayEarnings._();

  /// Shown while the total is not known, or when a fare is unreadable.
  static const String unknown = '—';

  static final ValueNotifier<String?> _label = ValueNotifier<String?>(null);

  /// Today's total, e.g. `261,00 kr`; null until read or when unknown.
  static ValueListenable<String?> get label => _label;

  /// Reads the recorded trips again; the TODAY face calls it as it opens.
  static Future<void> refresh({
    Future<List<TripHistoryRecord>> Function()? read,
  }) async {
    final resets = _resets;
    void show(String? value) {
      // Job 40: signed out meanwhile, this is the last driver's total.
      if (resets == _resets) _label.value = value;
    }

    // A live build shows the server's figure, in its currency: this
    // device's trips are not all the driver's trips (audit R3).
    final live = LiveDriverServices.instance;
    if (live != null && read == null) {
      try {
        show((await live.earnings.today())?.formatted);
      } catch (_) {
        show(null);
      }
      return;
    }
    try {
      final records = await (read ?? PrefsTripHistoryRepository().list)();
      show(totalOf(records, DateTime.now()));
    } catch (_) {
      show(null);
    }
  }

  /// The trips on [now]'s day: completed fares, and the cancel and
  /// no-show fees the driver earned (driver-r5-13); null when one cannot
  /// be read (Ride history then says "unavailable").
  static String? totalOf(Iterable<TripHistoryRecord> records, DateTime now) {
    var total = 0;
    String? currency;
    for (final record in records) {
      final at = record.completedAt;
      if (at == null) {
        continue;
      }
      final local = at.toLocal();
      if (local.year != now.year ||
          local.month != now.month ||
          local.day != now.day) {
        continue;
      }
      final fare = record.earnedMoney;
      if (fare == null) {
        return null;
      }
      // Never add kronor to euros (audit R3): mixed currencies are
      // unknown, and one currency is shown as itself.
      if (fare.minorUnits != 0) {
        if (currency != null && currency != fare.currency) return null;
        currency = fare.currency;
      }
      total += fare.minorUnits;
    }
    return Money(
      minorUnits: total,
      currency: currency ?? Money.zoneCurrency,
    ).formatted;
  }

  static int _resets = 0;

  static void reset() {
    _resets++;
    _label.value = null;
  }
}
