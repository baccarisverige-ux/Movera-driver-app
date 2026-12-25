/// Contract v0.17.0 §25 (`contract.json#driverOnboarding.settings`), owner
/// decisions of 2026-10-29, driver group 2 items 1, 10, 11 and 14: the
/// admin's Drivers › Onboarding and Vehicles › Rules settings of the
/// driver's country, as `GET /driver/onboarding/settings` sends them. The
/// app follows them: the documents each account needs (with the admin's
/// own types and texts), which of them expire and when the warnings come,
/// and the car categories a car fits.
library;

import 'package:flutter/foundation.dart';
import 'package:movera/core/contracts/driver_onboarding_rules.dart';
import 'package:movera/l10n/app_localizations.dart';

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

List<String> _strings(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is String) item,
];

int _whole(Object? value, int fallback) =>
    value is num ? value.toInt() : fallback;

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// `LocalText { sv, fr, en }`.
@immutable
class LocalText {
  const LocalText({this.sv, this.fr, this.en});

  static LocalText? fromJson(Object? json) {
    final map = _map(json);
    final text = LocalText(
      sv: _text(map['sv']),
      fr: _text(map['fr']),
      en: _text(map['en']),
    );
    return text.isEmpty ? null : text;
  }

  final String? sv;
  final String? fr;
  final String? en;

  bool get isEmpty => sv == null && fr == null && en == null;

  /// The text in [language], else English, else any.
  String? inLanguage(String language) =>
      switch (language) {
        'sv' => sv,
        'fr' => fr,
        _ => en,
      } ??
      en ??
      sv ??
      fr;
}

/// `DocumentTypeInfo`: one type of the country's lists, a contract type
/// with the admin's texts or a type the admin made (`custom_…`).
@immutable
class OnboardingDocumentType {
  const OnboardingDocumentType({
    required this.type,
    required this.owner,
    required this.kind,
    required this.expires,
    this.custom = false,
    this.name,
    this.help,
    this.checklist = const [],
    this.tips = const [],
  });

  factory OnboardingDocumentType.fromJson(
    String type,
    Map<String, dynamic> json,
  ) => OnboardingDocumentType(
    type: type,
    owner: _text(json['owner']) ?? 'driver',
    kind: switch (json['kind']) {
      'acceptance' => DocumentKind.acceptance,
      'admin_check' => DocumentKind.adminCheck,
      _ => DocumentKind.file,
    },
    expires: json['expires'] == true,
    custom: json['custom'] == true || type.startsWith('custom_'),
    name: LocalText.fromJson(json['name']),
    help: LocalText.fromJson(json['help']),
    checklist: _lines(_map(json['guide'])['checklist']),
    tips: _lines(_map(json['guide'])['tips']),
  );

  static List<LocalText> _lines(Object? value) => [
    if (value is List)
      for (final line in value)
        if (LocalText.fromJson(line) case final text?) text,
  ];

  final String type;

  /// `driver`, `fleet` or `vehicle`.
  final String owner;
  final DocumentKind kind;
  final bool expires;
  final bool custom;
  final LocalText? name;

  /// The admin's help / checklist text, one point per line.
  final LocalText? help;

  /// Contract v0.18.3 (R8, "Admin edits all text"): the upload guide's
  /// checklist and tips of this type in the country
  /// (`DocumentTypeInfo.guide`), one line each; empty when the admin wrote
  /// none (the app's own text then).
  final List<LocalText> checklist;
  final List<LocalText> tips;
}

/// `VehicleCategoryRule`: what a car needs for one category.
@immutable
class VehicleCategoryRule {
  const VehicleCategoryRule({
    required this.category,
    required this.on,
    required this.minYear,
    required this.minSeats,
    required this.fuels,
  });

  factory VehicleCategoryRule.fromJson(Map<String, dynamic> json) =>
      VehicleCategoryRule(
        category: _text(json['category']) ?? '',
        on: json['on'] != false,
        minYear: _whole(json['minYear'], 1990),
        minSeats: _whole(json['minSeats'], 1),
        fuels: _strings(json['fuels']),
      );

  final String category;
  final bool on;
  final int minYear;
  final int minSeats;
  final List<String> fuels;

  /// The contract's problem for a car (`vehicleRules.problems`), or null
  /// when it fits. [fuel] null: not chosen yet.
  String? problemFor({required int year, required int seats, String? fuel}) {
    if (!on) return 'category_off';
    if (year < minYear) return 'year_too_old';
    if (seats < minSeats) return 'too_few_seats';
    final allFuels = OnboardingSettings.fuels.every(fuels.contains);
    if (fuel == null) return allFuels ? null : 'fuel_required';
    if (!fuels.contains(fuel)) return 'fuel_not_allowed';
    return null;
  }
}

/// `OnboardingSettings` of one country.
@immutable
class OnboardingSettings {
  const OnboardingSettings({
    required this.country,
    this.version = 0,
    this.driverDocuments = const [],
    this.fleetDocuments = const [],
    this.vehicleDocuments = const [],
    this.expiringTypes = const [],
    this.warnDays = const [30, 7, 1],
    this.blockAtExpiry = true,
    this.categories = const [],
    this.vehicleWarnDays = 30,
    this.autoHold = true,
    this.photosNeeded = true,
    this.documentTypes = const {},
    this.signUpFieldSwitches = const {},
    this.twoSidedTypesSaved,
  });

  factory OnboardingSettings.fromJson(Map<String, dynamic> json) {
    final documents = _map(json['documents']);
    final expiry = _map(json['expiry']);
    final vehicles = _map(json['vehicles']);
    final types = _map(json['documentTypes']);
    return OnboardingSettings(
      country: _text(json['country']) ?? '',
      version: _whole(json['version'], 0),
      driverDocuments: _strings(documents['driver']),
      fleetDocuments: _strings(documents['fleet']),
      vehicleDocuments: _strings(documents['vehicle']),
      expiringTypes: _strings(json['expiringTypes']),
      warnDays: [
        if (expiry['warnDays'] is List)
          for (final day in expiry['warnDays'] as List)
            if (day is num) day.toInt(),
      ],
      blockAtExpiry: expiry['blockAtExpiry'] != false,
      categories: [
        if (vehicles['categories'] is List)
          for (final row in vehicles['categories'] as List)
            if (row is Map)
              VehicleCategoryRule.fromJson(Map<String, dynamic>.from(row)),
      ],
      vehicleWarnDays: _whole(vehicles['warnDays'], 30),
      autoHold: vehicles['autoHold'] != false,
      photosNeeded: vehicles['photosNeeded'] != false,
      signUpFieldSwitches: {
        for (final entry in _map(json['signUpFields']).entries)
          if (entry.value is Map)
            entry.key: SignUpFieldSwitch(
              on: (entry.value as Map)['on'] == true,
              required: (entry.value as Map)['required'] == true,
            ),
      },
      twoSidedTypesSaved: json['twoSidedTypes'] is List
          ? _strings(json['twoSidedTypes'])
          : null,
      documentTypes: {
        for (final entry in types.entries)
          if (entry.value is Map)
            entry.key: OnboardingDocumentType.fromJson(
              entry.key,
              Map<String, dynamic>.from(entry.value as Map),
            ),
      },
    );
  }

  /// `contract.json#driverOnboarding.settings.fuels`.
  static const List<String> fuels = ['petrol', 'diesel', 'hybrid', 'electric'];

  /// Contract v0.18.3 `vehicleRules.extraCategories` (R2): an extra (the
  /// app's "Booster Seat") goes only with a ride category.
  static const List<String> extraCategories = ['child_seat'];

  static bool isExtra(String category) => extraCategories.contains(category);

  /// `settings.photoTypes`: the four car photos.
  static const List<String> photoTypes = [
    'vehicle_photo_front',
    'vehicle_photo_back',
    'vehicle_photo_side',
    'vehicle_photo_inside',
  ];

  final String country;

  /// v0.18.166 (`signupV2.signUpFields`): the admin's switches, by field.
  final Map<String, SignUpFieldSwitch> signUpFieldSwitches;

  /// v0.18.166 (`signupV2.twoSided`): null = the contract defaults.
  final List<String>? twoSidedTypesSaved;

  /// `contract.json#signupV2.signUpFields.defaults`.
  static const Map<String, Map<String, SignUpFieldSwitch>> signUpDefaults = {
    'SE': {
      'dateOfBirth': SignUpFieldSwitch.off,
      'personalNumber': SignUpFieldSwitch.required_,
      'taxiLicenseNumber': SignUpFieldSwitch(on: true, required: false),
      'language': SignUpFieldSwitch.required_,
      'address': SignUpFieldSwitch.required_,
    },
    'FR': {
      'dateOfBirth': SignUpFieldSwitch.required_,
      'personalNumber': SignUpFieldSwitch.off,
      'taxiLicenseNumber': SignUpFieldSwitch.off,
      'language': SignUpFieldSwitch.required_,
      'address': SignUpFieldSwitch.required_,
    },
  };

  /// `contract.json#signupV2.twoSided.defaults`.
  static const Map<String, List<String>> twoSidedDefaults = {
    'SE': ['national_id', 'driving_license', 'taxi_driver_license'],
    'FR': ['national_id', 'driving_license', 'vtc_card'],
  };

  /// The switch of [field]: the admin's, else the country's default.
  SignUpFieldSwitch signUpField(String field) {
    final saved = signUpFieldSwitches[field];
    if (saved != null) return saved;
    final defaults = signUpDefaults[country];
    return defaults?[field] ??
        (field == 'dateOfBirth' || field == 'language' || field == 'address'
            ? SignUpFieldSwitch.required_
            : SignUpFieldSwitch.off);
  }

  /// The types photographed recto + verso in this country.
  List<String> get twoSidedTypes =>
      twoSidedTypesSaved ?? twoSidedDefaults[country] ?? const [];

  /// 0 = the admin's defaults (nothing published yet).
  final int version;
  final List<String> driverDocuments;
  final List<String> fleetDocuments;
  final List<String> vehicleDocuments;
  final List<String> expiringTypes;
  final List<int> warnDays;
  final bool blockAtExpiry;
  final List<VehicleCategoryRule> categories;
  final int vehicleWarnDays;
  final bool autoHold;
  final bool photosNeeded;
  final Map<String, OnboardingDocumentType> documentTypes;

  /// The car photos a new car must have.
  List<String> get carPhotos => photosNeeded ? photoTypes : const [];

  OnboardingDocumentType? typeOf(String type) => documentTypes[type];

  /// The document's name in [language]: the server's name of this
  /// country (the admin's text, else `nameByCountry`), else the contract's
  /// name of [country] (contract v0.18.3 R5, "Name per country"), else the
  /// raw type.
  String nameOf(String type, String language) => shownName(
    type,
    language,
    fromServer: documentTypes[type]?.name?.inLanguage(language),
    country: country,
  );

  /// `contract.json#driverOnboarding.infoSession.type`.
  static const virtualSession = 'info_session';

  /// The admin's name for [type], else the contract's. Owner 2026-12-25:
  /// the virtual session has a short name in the app; a name of the
  /// admin's own still stands.
  static String shownName(
    String type,
    String language, {
    String? fromServer,
    String? country,
  }) {
    final usual = DriverOnboardingRules.documentName(
      type,
      language,
      country: country,
    );
    if (type == virtualSession &&
        (fromServer == null || fromServer.trim() == usual)) {
      for (final locale in AppLocalizations.supportedLocales) {
        if (locale.languageCode == language) {
          return lookupAppLocalizations(locale).docVirtualSession;
        }
      }
    }
    return fromServer ?? usual;
  }

  /// The admin's help text, one point per line; empty when none.
  List<String> helpOf(String type, String language) => [
    for (final line
        in (documentTypes[type]?.help?.inLanguage(language) ?? '').split('\n'))
      if (line.trim().replaceFirst(RegExp(r'^[-•*]\s*'), '').isNotEmpty)
        line.trim().replaceFirst(RegExp(r'^[-•*]\s*'), ''),
  ];

  DocumentKind kindOf(String type) =>
      documentTypes[type]?.kind ?? DriverOnboardingRules.kindOf(type);

  bool expires(String type) =>
      documentTypes[type]?.expires ?? expiringTypes.contains(type);

  VehicleCategoryRule? ruleFor(String category) {
    for (final rule in categories) {
      if (rule.category == category) return rule;
    }
    return null;
  }

  /// Contract v0.18.3 `vehicleRules.baseYear` (R2, "Year rule for every
  /// car"): the smallest minYear of the categories that are on and are not
  /// extras (SE 2015, FR 2016); null without such a category.
  int? get baseYear {
    int? year;
    for (final rule in categories) {
      if (!rule.on || isExtra(rule.category)) continue;
      if (year == null || rule.minYear < year) year = rule.minYear;
    }
    return year;
  }

  /// Why [category] does not fit the car, or null when it does. Every car
  /// must meet [baseYear], also for a category with no rule (child_seat,
  /// contract v0.18.3 R2).
  String? categoryProblem(
    String category, {
    required int year,
    required int seats,
    String? fuel,
  }) {
    final rule = ruleFor(category);
    if (rule != null && !rule.on) return 'category_off';
    final base = baseYear;
    if (base != null && year < base) return 'year_too_old';
    return rule?.problemFor(year: year, seats: seats, fuel: fuel);
  }

  /// The categories of [catalog] the car fits, in catalog order.
  List<String> fittingCategories(
    Iterable<String> catalog, {
    required int year,
    required int seats,
    String? fuel,
  }) => [
    for (final category in catalog)
      if (categoryProblem(category, year: year, seats: seats, fuel: fuel) ==
          null)
        category,
  ];
}

/// The settings of the signed-in driver's country for the session: read
/// when Documents, Add car or Home open; the last answer stays when a
/// read fails.
class OnboardingSettingsStore extends ChangeNotifier {
  OnboardingSettingsStore();

  static OnboardingSettingsStore instance = OnboardingSettingsStore();

  OnboardingSettings? _settings;
  Future<OnboardingSettings>? _loading;

  /// Job 40 (L-LATE-ANSWERS-ALL): raised by [clear]; an answer asked
  /// before a sign-out is dropped when it comes after it.
  int _cleared = 0;

  OnboardingSettings? get settings => _settings;

  /// The signed-in account's country (`SE`, `FR`), for names before the
  /// settings are read (contract v0.18.3 R5: names follow the country).
  String? country;

  /// One read at a time; [load] answers or throws.
  Future<OnboardingSettings> refresh(
    Future<OnboardingSettings> Function() load,
  ) {
    final active = _loading;
    if (active != null) return active;
    final cleared = _cleared;
    final pending = load().then((settings) {
      if (cleared != _cleared) throw StateError('Signed out meanwhile');
      _settings = settings;
      notifyListeners();
      return settings;
    });
    _loading = pending;
    pending.whenComplete(() {
      if (identical(_loading, pending)) _loading = null;
    }).ignore();
    return pending;
  }

  /// The document's name with the published texts when read, else the
  /// contract's name of the account's country.
  String nameOf(String type, String language) =>
      _settings?.nameOf(type, language) ??
      OnboardingSettings.shownName(type, language, country: country);

  DocumentKind kindOf(String type) =>
      _settings?.kindOf(type) ?? DriverOnboardingRules.kindOf(type);

  /// Takes settings read elsewhere (or a test's).
  void use(OnboardingSettings settings) {
    _settings = settings;
    notifyListeners();
  }

  void clear() {
    _cleared++;
    _loading = null;
    _settings = null;
    country = null;
    notifyListeners();
  }
}

/// v0.18.166 (`signupV2.signUpFields`): one sign-up field's switch.
class SignUpFieldSwitch {
  const SignUpFieldSwitch({required this.on, required this.required});

  static const off = SignUpFieldSwitch(on: false, required: false);
  static const required_ = SignUpFieldSwitch(on: true, required: true);

  final bool on;
  final bool required;
}
