import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/offer_sound_sync.dart';
import 'package:movera/core/sound/offer_sounds.dart';

/// Contract v0.18.346 `CountryRules.driverSound`, served in
/// `GET /driver/config` (`DriverAppConfig.driverSound`): the start values
/// of Sound & voice and Accessibility for the driver's country. An older
/// server sends none: [standard] (`configDefaults.driverSound`). Every key
/// is read on its own; a missing or bad key is its start value.
@immutable
class DriverSoundDefaults {
  const DriverSoundDefaults({
    this.tripVoice = true,
    this.tripEvents = true,
    this.deviceIssues = true,
    this.navigationVoice = false,
    this.navigationLower = false,
    this.alwaysPlayRequests = true,
    this.flash = false,
    this.torch = true,
    this.vibrate = true,
    this.volume = 0.7,
    this.batteryWarnFirst = 25,
    this.batteryWarnSecond = 15,
    this.batteryWarnCritical = 5,
    this.offerSoundStart = OfferSounds.movera,
  });

  /// `configDefaults.driverSound` (plan 4a; owner Q7: navigation off).
  static const DriverSoundDefaults standard = DriverSoundDefaults();

  /// Owner ~19:05 UTC 30 Dec (Rules decisions line 47): ONE man voice,
  /// on / off only (`driverSound.tripVoice`, start on). Off: the app
  /// says nothing.
  final bool tripVoice;
  final bool tripEvents;
  final bool deviceIssues;
  final bool navigationVoice;
  final bool navigationLower;
  final bool alwaysPlayRequests;
  final bool flash;
  final bool torch;
  final bool vibrate;
  final double volume;

  /// Plan 4a (owner ~16:05 UTC): the low battery banner, first at 25 %,
  /// again at 15 %. Contract 0.18.346 (contracts #301): each 5-50, read
  /// when served, the second below the first, else these.
  final int batteryWarnFirst;
  final int batteryWarnSecond;

  /// Owner addition 30 Dec (Rules decisions line 32): the RED last
  /// warning, at 5 % and below (`driverSound.batteryWarnCritical`,
  /// contract 1-20; read when served and below the second, else 5).
  final int batteryWarnCritical;

  /// Owner GO ~19:30 UTC 30 Dec: the new-offer sound before the driver
  /// picks one (`driverSound.offerSoundStart`, one of [OfferSounds.ids];
  /// anything else is Movera).
  final String offerSoundStart;

  /// Defensive: anything not a map is [standard]; each key on its own.
  factory DriverSoundDefaults.fromJson(Object? raw) {
    if (raw is! Map) return standard;
    const s = standard;
    bool flag(String key, bool start) {
      final value = raw[key];
      return value is bool ? value : start;
    }

    final volume = raw['volume'];
    var first = raw['batteryWarnFirst'];
    var second = raw['batteryWarnSecond'];
    var critical = raw['batteryWarnCritical'];
    int? level(Object? v, [int lowest = 5, int highest = 50]) =>
        v is num && v.isFinite && v >= lowest && v <= highest
        ? v.round()
        : null;
    first = level(first) ?? s.batteryWarnFirst;
    second = level(second) ?? s.batteryWarnSecond;
    critical = level(critical, 1, 20) ?? s.batteryWarnCritical;
    // The three must go down (first > second > critical), else all three
    // start values.
    if ((second as int) >= (first as int) || (critical as int) >= second) {
      first = s.batteryWarnFirst;
      second = s.batteryWarnSecond;
      critical = s.batteryWarnCritical;
    }
    return DriverSoundDefaults(
      tripVoice: flag('tripVoice', s.tripVoice),
      tripEvents: flag('tripEvents', s.tripEvents),
      deviceIssues: flag('deviceIssues', s.deviceIssues),
      navigationVoice: flag('navigationVoice', s.navigationVoice),
      navigationLower: flag('navigationLower', s.navigationLower),
      alwaysPlayRequests: flag('alwaysPlayRequests', s.alwaysPlayRequests),
      flash: flag('flash', s.flash),
      torch: flag('torch', s.torch),
      vibrate: flag('vibrate', s.vibrate),
      volume: volume is num && volume.isFinite && volume >= 0 && volume <= 1
          ? volume.toDouble()
          : s.volume,
      batteryWarnFirst: first,
      batteryWarnSecond: second,
      batteryWarnCritical: critical,
      offerSoundStart: OfferSounds.isKnown(raw['offerSoundStart'])
          ? raw['offerSoundStart'] as String
          : s.offerSoundStart,
    );
  }
}

/// SOUND-VOICE-ACCESSIBILITY (plan section 5): the one place that knows
/// the driver's sound, voice and flash choices, read by every sound, the
/// trip voice, the flash and the battery banner.
///
/// Each value is the driver's own saved choice when he made one, else the
/// country's start value (contract v0.18.346 `driverChoiceWins`). A choice
/// counts only once the driver changed that switch: the saved sections list
/// them under [ownKey]. Sections saved before (no list) were written whole
/// by the old screens, hidden rows included, so only a value that differs
/// from the old screen's start value counts there (asked to the owner:
/// the report's question 1); "Read rider messages" counts as before.
abstract final class SoundSettings {
  /// The saved list of the keys the driver chose himself.
  static const String ownKey = 'own';

  /// The General volume the driver chose in this version, in [saved] (the
  /// sound section); null = the start value (CRITICAL C: an old saved
  /// volume without the own mark is not his choice).
  static double? ownVolume(Map<String, Object?> saved) {
    final v = saved['generalVolume'];
    return _ownOf('sound', saved).contains('generalVolume') && v is num
        ? v.toDouble().clamp(0.0, 1.0)
        : null;
  }

  static DriverSoundDefaults _defaults = DriverSoundDefaults.standard;
  static Map<String, Object?> _sound = const {};
  static Map<String, Object?> _access = const {};

  /// The start values in use (from the config, else the standard ones).
  static DriverSoundDefaults get defaults => _defaults;

  static final ValueNotifier<double> volume = ValueNotifier<double>(.7);

  /// CRITICAL C (owner 31 Dec: "Always ring, at least 30%"): the offer
  /// sound and the incoming trip call never play below this, whatever the
  /// General volume. Notices and the voice follow the slider.
  static const double ringFloor = 0.30;

  /// The offer sound's and the call ring's volume: the slider, at least
  /// [ringFloor].
  static double get ringVolume =>
      volume.value < ringFloor ? ringFloor : volume.value;
  static final ValueNotifier<bool> alwaysPlayRequests = ValueNotifier<bool>(
    true,
  );
  static final ValueNotifier<bool> tripVoice = ValueNotifier<bool>(true);

  /// The new-offer sound (an [OfferSounds.ids] id): the driver's pick,
  /// saved on the phone (DriverPreferences.offerSoundId once the contract
  /// has it), else `driverSound.offerSoundStart`.
  static final ValueNotifier<String> offerSound = ValueNotifier<String>(
    OfferSounds.movera,
  );
  static final ValueNotifier<bool> navigationVoice = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> navigationLower = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> tripEvents = ValueNotifier<bool>(true);
  static final ValueNotifier<bool> deviceIssues = ValueNotifier<bool>(true);
  static final ValueNotifier<bool> flash = ValueNotifier<bool>(false);

  /// Read rider messages: null = the trip's chat start value
  /// (`chat.readAloudDefault`, ChatMessageAlert).
  static bool? get readRiderMessagesOwn {
    final v = _sound['readRiderMessages'];
    return v is bool ? v : null;
  }

  /// The torch blinks with the flash (start value only, no switch).
  static bool get torch => _defaults.torch;

  /// Contract v0.18.346: the config document's `driverSound` (null or bad
  /// = the standard start values). Called with every config in use.
  static void acceptConfig(Object? raw) {
    _defaults = DriverSoundDefaults.fromJson(raw);
    _apply();
    // Contract 0.18.346: a server that serves offerSoundStart takes the
    // driver's offer sound; a kept choice goes now.
    final knows = raw is Map && raw.containsKey('offerSoundStart');
    if (knows != OfferSoundSync.serverKnows) {
      OfferSoundSync.serverKnows = knows;
      if (knows) unawaited(OfferSoundSync.flush());
    }
  }

  /// [saved] (the sound section) with [id] as the driver's own offer
  /// sound; null = none (the start sound).
  static Map<String, Object?> ownOfferSound(
    Map<String, Object?> saved,
    String? id,
  ) {
    final own = _ownOf('sound', saved);
    final next = Map<String, Object?>.of(saved)..remove('offerSound');
    if (id == null) {
      own.remove('offerSound');
    } else {
      own.add('offerSound');
      next['offerSound'] = id;
    }
    return next..[ownKey] = (own.toList()..sort());
  }

  /// Reads the driver's saved sections (once at start and after sign-in).
  static Future<void> restore({SettingsRepository? repository}) async {
    final repo = repository ?? SettingsRepository();
    try {
      _sound = Map<String, Object?>.of(await repo.read('sound'));
    } catch (_) {
      // Unreadable: keep what is known.
    }
    try {
      _access = Map<String, Object?>.of(await repo.read('accessibility'));
    } catch (_) {
      // Unreadable: keep what is known.
    }
    _apply();
  }

  /// The values of [section] as the screens show them: own or start.
  static Map<String, Object?> shown(String section) => section == 'sound'
      ? {
          'generalVolume': volume.value,
          'alwaysPlayRequests': alwaysPlayRequests.value,
          'offerSound': offerSound.value,
          'tripVoice': tripVoice.value,
          'voiceNavigation': navigationVoice.value,
          'navigationLower': navigationLower.value,
          'tripEvents': tripEvents.value,
          'deviceIssues': deviceIssues.value,
        }
      : {'flash': flash.value, 'vibration': OfferAlertSettings.vibrate.value};

  /// Takes [values] of [section] from a screen that read them itself (its
  /// own repository), so everything plays by what it shows.
  static void takeSaved(String section, Map<String, Object?> values) {
    if (section == 'sound') {
      _sound = Map<String, Object?>.of(values);
    } else {
      _access = Map<String, Object?>.of(values);
    }
    _apply();
  }

  /// The driver changed [key] of [section] to [value]: in use at once;
  /// the section to save (the old keys kept, [ownKey] updated).
  static Map<String, Object?> choose(String section, String key, Object value) {
    final old = section == 'sound' ? _sound : _access;
    final own = _ownOf(section, old)..add(key);
    final next = <String, Object?>{
      ...shown(section),
      ...old,
      key: value,
      ownKey: own.toList()..sort(),
    };
    takeSaved(section, next);
    return next;
  }

  /// Sign-out: the next driver starts from the start values.
  static void reset() {
    _sound = const {};
    _access = const {};
    _apply();
  }

  @visibleForTesting
  static void debugReset() {
    _defaults = DriverSoundDefaults.standard;
    reset();
  }

  /// The keys of [section] that hold the driver's own choice.
  static Set<String> _ownOf(String section, Map<String, Object?> saved) {
    final list = saved[ownKey];
    if (list is List) return {for (final k in list) k.toString()};
    // Saved by the old screens (whole section, hidden rows too).
    final own = <String>{};
    if (section == 'sound') {
      // CRITICAL C: a General volume saved before this version is never
      // the driver's choice (an old 0 must not carry over); the start
      // value until he moves the slider in this version.
      if (saved['readRiderMessages'] is bool) own.add('readRiderMessages');
    } else {
      if (saved['flash'] == true) own.add('flash');
      if (saved['vibration'] == false) own.add('vibration');
    }
    return own;
  }

  static void _apply() {
    final d = _defaults;
    final sound = _ownOf('sound', _sound);
    final access = _ownOf('accessibility', _access);
    T pick<T>(
      Map<String, Object?> saved,
      Set<String> own,
      String key,
      T start,
    ) {
      final v = saved[key];
      return own.contains(key) && v is T ? v : start;
    }

    final v = pick<num>(_sound, sound, 'generalVolume', d.volume);
    volume.value = v.toDouble().clamp(0.0, 1.0);
    alwaysPlayRequests.value = pick(
      _sound,
      sound,
      'alwaysPlayRequests',
      d.alwaysPlayRequests,
    );
    final chosen = _sound['offerSound'];
    offerSound.value =
        sound.contains('offerSound') && OfferSounds.isKnown(chosen)
        ? chosen as String
        : d.offerSoundStart;
    tripVoice.value = pick(_sound, sound, 'tripVoice', d.tripVoice);
    navigationVoice.value = pick(
      _sound,
      sound,
      'voiceNavigation',
      d.navigationVoice,
    );
    navigationLower.value = pick(
      _sound,
      sound,
      'navigationLower',
      d.navigationLower,
    );
    tripEvents.value = pick(_sound, sound, 'tripEvents', d.tripEvents);
    deviceIssues.value = pick(_sound, sound, 'deviceIssues', d.deviceIssues);
    flash.value = pick(_access, access, 'flash', d.flash);
    OfferAlertSettings.vibrate.value = pick(
      _access,
      access,
      'vibration',
      d.vibrate,
    );
  }
}
