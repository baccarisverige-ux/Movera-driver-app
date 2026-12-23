import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_framework_texts.dart';
import 'package:movera/l10n/app_localizations.dart';

/// The app gives Flutter's own words in its three languages only (web size,
/// 2026-12-23). They must stay the ones Flutter itself gives.
void main() {
  final day = DateTime(2026, 2, 8, 9, 5, 7);

  List<Object?> material(MaterialLocalizations m) => [
    m.runtimeType,
    m.formatYear(day),
    m.formatCompactDate(day),
    m.formatShortDate(day),
    m.formatMediumDate(day),
    m.formatFullDate(day),
    m.formatMonthYear(day),
    m.formatShortMonthDay(day),
    m.parseCompactDate(m.formatCompactDate(day)),
    m.narrowWeekdays,
    m.firstDayOfWeekIndex,
    m.formatDecimal(1234567),
    m.formatHour(const TimeOfDay(hour: 9, minute: 5)),
    m.formatMinute(const TimeOfDay(hour: 9, minute: 5)),
    m.formatTimeOfDay(const TimeOfDay(hour: 19, minute: 5)),
    m.scriptCategory,
    m.okButtonLabel,
    m.dateHelpText,
    m.pageRowsInfoTitle(1, 10, 20, false),
    m.selectedRowCountTitle(2),
    m.tabLabel(tabIndex: 1, tabCount: 3),
  ];

  List<Object?> cupertino(CupertinoLocalizations c) => [
    c.runtimeType,
    c.datePickerYear(2026),
    c.datePickerMonth(2),
    c.datePickerDayOfMonth(8, 7),
    c.datePickerMediumDate(day),
    c.datePickerHour(9),
    c.datePickerMinute(5),
    c.timerPickerHour(9),
    c.timerPickerMinute(5),
    c.timerPickerSecond(7),
    c.timerPickerHourLabel(9),
    c.datePickerDateOrder,
    c.datePickerDateTimeOrder,
    c.copyButtonLabel,
  ];

  test('every language of the app has them', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final delegate in driverFrameworkTexts) {
        expect(delegate.isSupported(locale), isTrue, reason: '$locale');
      }
    }
  });

  for (final locale in AppLocalizations.supportedLocales) {
    test('${locale.languageCode}: the same words and dates as Flutter\'s own '
        'delegates', () async {
      Future<T> of<T>(Iterable<LocalizationsDelegate<dynamic>> from) async =>
          await from.whereType<LocalizationsDelegate<T>>().single.load(locale);
      // Ours first: it must not live on what Flutter's delegate loads.
      final mine = (
        material(await of<MaterialLocalizations>(driverFrameworkTexts)),
        cupertino(await of<CupertinoLocalizations>(driverFrameworkTexts)),
        await of<WidgetsLocalizations>(driverFrameworkTexts),
      );
      const flutters = GlobalMaterialLocalizations.delegates;
      expect(mine.$1, material(await of<MaterialLocalizations>(flutters)));
      expect(mine.$2, cupertino(await of<CupertinoLocalizations>(flutters)));
      final widgets = await of<WidgetsLocalizations>(flutters);
      expect(mine.$3.runtimeType, widgets.runtimeType);
      expect(mine.$3.textDirection, widgets.textDirection);
    });
  }
}
