// Flutter's own words (date picker, "Back", "Copy", ...) in the app's three
// languages. GlobalMaterialLocalizations.delegate and its two sisters carry
// about 80 languages into the web build; the app shows English, French and
// Swedish. These delegates give the very same objects for those three
// (test/l10n/driver_framework_texts_test.dart compares them).
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:movera/core/l10n/driver_date_data.dart';

const driverFrameworkTexts = <LocalizationsDelegate<dynamic>>[
  _Material(),
  _Widgets(),
  _Cupertino(),
];

bool _ours(Locale locale) =>
    const {'en', 'fr', 'sv'}.contains(locale.languageCode);

class _Widgets extends LocalizationsDelegate<WidgetsLocalizations> {
  const _Widgets();

  @override
  bool isSupported(Locale locale) => _ours(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture(switch (locale.languageCode) {
        'fr' => const WidgetsLocalizationFr(),
        'sv' => const WidgetsLocalizationSv(),
        _ => const WidgetsLocalizationEn(),
      });

  @override
  bool shouldReload(_Widgets old) => false;
}

class _Material extends LocalizationsDelegate<MaterialLocalizations> {
  const _Material();

  @override
  bool isSupported(Locale locale) => _ours(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    loadDriverDateData();
    final code = locale.languageCode;
    final make = switch (code) {
      'fr' => MaterialLocalizationFr.new,
      'sv' => MaterialLocalizationSv.new,
      _ => MaterialLocalizationEn.new,
    };
    return SynchronousFuture(
      make(
        fullYearFormat: DateFormat.y(code),
        compactDateFormat: DateFormat.yMd(code),
        shortDateFormat: DateFormat.yMMMd(code),
        mediumDateFormat: DateFormat.MMMEd(code),
        longDateFormat: DateFormat.yMMMMEEEEd(code),
        yearMonthFormat: DateFormat.yMMMM(code),
        shortMonthDayFormat: DateFormat.MMMd(code),
        decimalFormat: NumberFormat.decimalPattern(code),
        twoDigitZeroPaddedFormat: NumberFormat('00', code),
      ),
    );
  }

  @override
  bool shouldReload(_Material old) => false;
}

class _Cupertino extends LocalizationsDelegate<CupertinoLocalizations> {
  const _Cupertino();

  @override
  bool isSupported(Locale locale) => _ours(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    loadDriverDateData();
    final code = locale.languageCode;
    final make = switch (code) {
      'fr' => CupertinoLocalizationFr.new,
      'sv' => CupertinoLocalizationSv.new,
      _ => CupertinoLocalizationEn.new,
    };
    return SynchronousFuture(
      make(
        fullYearFormat: DateFormat.y(code),
        dayFormat: DateFormat.d(code),
        weekdayFormat: DateFormat.E(code),
        mediumDateFormat: DateFormat.MMMEd(code),
        singleDigitHourFormat: DateFormat('HH', code),
        singleDigitMinuteFormat: DateFormat.m(code),
        doubleDigitMinuteFormat: DateFormat('mm', code),
        singleDigitSecondFormat: DateFormat.s(code),
        decimalFormat: NumberFormat.decimalPattern(code),
      ),
    );
  }

  @override
  bool shouldReload(_Cupertino old) => false;
}
