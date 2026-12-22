import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart' as all;
import 'package:intl/date_time_patterns.dart' as all;
import 'package:intl/intl.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_date_data.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

/// The web build carries the dates of the app's three languages only
/// (web size, 2026-12-22). They must stay the package's own.
void main() {
  tearDown(DriverAppTexts.reset);

  test('the three languages are the same as in package:intl', () {
    final symbols = all.dateTimeSymbolMap();
    final patterns = all.dateTimePatternMap();
    for (final mine in driverDateSymbols) {
      expect(
        mine.serializeToMap(),
        symbols[mine.NAME]!.serializeToMap(),
        reason: mine.NAME,
      );
      expect(driverDatePatterns[mine.NAME], patterns[mine.NAME]);
    }
    expect(
      [for (final s in driverDateSymbols) s.NAME],
      ['en', 'en_GB', 'fr', 'sv'],
    );
  });

  test('a date with the bare language code, or with none, still works', () {
    loadDriverDateData();
    final at = DateTime(2026, 10, 5);
    expect(DateFormat('d MMMM', 'en').format(at), '5 October');
    expect(DateFormat('d MMMM').format(at), '5 October');
    expect(DateFormat('d MMMM', 'fr').format(at), '5 octobre');
    expect(DateFormat('d MMMM', 'sv').format(at), '5 oktober');
  });

  test('every date form of the app, in every language', () {
    final at = DateTime(2026, 10, 5, 14, 5);
    List<String> said(String language) {
      DriverAppTexts.language = language;
      return [
        DriverDates.time(at),
        DriverDates.dayMonth(at),
        DriverDates.dayMonthYear(at),
        DriverDates.weekdayShort(at),
        DriverDates.weekdayDayMonth(at),
        DriverDates.weekdayTime(at),
        DriverDates.weekday(at),
        DriverDates.numericDate(at),
        DriverDates.monthNameYear(at),
        DriverDates.monthYear(at),
      ];
    }

    expect(said('en'), [
      '14:05',
      '5 Oct',
      '5 Oct 2026',
      'Mon',
      'Mon 5 Oct',
      'Mon 14:05',
      'Monday',
      '5/10/2026',
      'October 2026',
      '10/2026',
    ]);
    expect(said('fr'), [
      '14:05',
      '5 oct.',
      '5 oct. 2026',
      'lun.',
      'lun. 5 oct.',
      'lun. 14:05',
      'lundi',
      '05/10/2026',
      'octobre 2026',
      'octobre 2026',
    ]);
    expect(said('sv'), [
      '14:05',
      '5 okt.',
      '5 okt. 2026',
      'mån',
      'mån 5 okt.',
      'mån 14:05',
      'måndag',
      '2026-10-05',
      'oktober 2026',
      'oktober 2026',
    ]);
  });
}
