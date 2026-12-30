import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_announcer.dart';

/// The phone's battery, behind [LowBatteryWatch]. Tests put a fake there.
abstract class BatteryReader {
  /// 0-100.
  Future<int> level();

  /// Plugged in (charging, full, or connected).
  Future<bool> charging();
}

/// battery_plus (already in the app).
class PhoneBatteryReader implements BatteryReader {
  final Battery _battery = Battery();

  @override
  Future<int> level() => _battery.batteryLevel;

  @override
  Future<bool> charging() async => switch (await _battery.batteryState) {
    BatteryState.charging ||
    BatteryState.full ||
    BatteryState.connectedNotCharging => true,
    _ => false,
  };
}

/// SOUND-VOICE plan 4a (owner Q5+, ~16:05 UTC 30 Dec): the low battery
/// banner and its spoken warning, first at `batteryWarnFirst` (25 %),
/// again at `batteryWarnSecond` (15 %), and a last time, RED, at
/// `batteryWarnCritical` (5 %; owner addition 30 Dec, Rules decisions
/// line 32).
/// - The banner shows even with the voice off; the voice follows Announce
///   device issues.
/// - X closes it until the next level.
/// - Not shown while charging; all starts again once above the first
///   level.
class LowBatteryWatch extends ChangeNotifier {
  LowBatteryWatch({
    BatteryReader? reader,
    this.every = const Duration(seconds: 30),
  }) : _reader = reader ?? PhoneBatteryReader();

  /// The app's watch (main.dart).
  static LowBatteryWatch instance = LowBatteryWatch();

  final BatteryReader _reader;

  /// How often the level and the plug are read (no platform stream: it
  /// is not there in every build and test).
  final Duration every;

  Timer? _timer;
  int _users = 0;

  int? _level;
  bool _charging = false;
  int? _spoken;
  int? _closed;

  /// The banner's percent now, or null when no banner shows.
  int? get banner {
    final stage = _stage;
    if (stage == null || _charging || _closed == stage) return null;
    return _level;
  }

  /// The banner is the red last warning (at or below the critical level).
  bool get critical =>
      banner != null && _stage == SoundSettings.defaults.batteryWarnCritical;

  /// The level band the battery is in: critical, second, first, or none.
  int? get _stage {
    final level = _level;
    if (level == null) return null;
    final d = SoundSettings.defaults;
    if (level <= d.batteryWarnCritical) return d.batteryWarnCritical;
    if (level <= d.batteryWarnSecond) return d.batteryWarnSecond;
    if (level <= d.batteryWarnFirst) return d.batteryWarnFirst;
    return null;
  }

  /// A frame that shows the banner came: reading runs while one is up.
  void attach() {
    if (_users++ > 0) return;
    _timer = Timer.periodic(every, (_) => unawaited(check()));
    unawaited(check());
  }

  /// That frame went.
  void detach() {
    if (_users == 0 || --_users > 0) return;
    _timer?.cancel();
    _timer = null;
  }

  /// Reads the battery and updates the banner and the voice.
  Future<void> check() async {
    final int level;
    final bool charging;
    try {
      level = await _reader.level();
      charging = await _reader.charging();
    } catch (_) {
      return; // No battery here (a desktop browser): no banner.
    }
    if (level < 0 || level > 100) return;
    final before = (banner, critical);
    _level = level;
    _charging = charging;
    final stage = _stage;
    if (stage == null) {
      // Above the first level: everything starts again.
      _spoken = null;
      _closed = null;
    } else if (!charging && _spoken != stage) {
      _spoken = stage;
      TripAnnouncer.device(DeviceIssue.battery, percent: level);
    }
    if ((banner, critical) != before) notifyListeners();
  }

  /// The X: gone until the next level.
  void close() {
    final stage = _stage;
    if (stage == null || _closed == stage) return;
    _closed = stage;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
