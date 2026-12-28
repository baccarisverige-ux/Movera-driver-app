import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/logging/trace_log.dart';

/// Stale standing fix (launch job, 2026-12-11): a phone lying still in the
/// background gets new fixes from the OS rarely, so every 10 s tick of
/// `LiveLocationReporter` re-sent the last OS fix with its original time.
/// The server drops a driver from nearby cars and dispatch when the fix is
/// more than 5 minutes old, while the app still said "online". This file
/// holds the parts of the fix that do not need the reporter itself: the
/// tick telemetry, the recovery back-off, the flags and the warning shown
/// to the driver.

/// Where a tick's fix came from.
enum FixSource {
  /// The position stream's own fix, younger than `heldFresh` (20 s).
  fresh('fresh'),

  /// A one-shot read asked of the OS on this tick.
  readOnce('read_once'),

  /// The last real OS fix sent again, unchanged (time included).
  resent('resent'),

  /// Nothing went out on this tick.
  none('none');

  const FixSource(this.wire);

  /// The token in the trace (`perm.location`, `source`).
  final String wire;
}

/// Build flags for the places the app sends. All are off by default.
abstract final class FixFreshnessFlags {
  /// The contract field that marks a re-sent fix on `GeoFix` (contract
  /// v0.18.218): RFC 3339 UTC, the phone clock when the last fix is sent
  /// again unchanged (`measuredAt` stays the real GPS time, `moving` the
  /// real judgement). A new fix goes without it. The server ignores one
  /// before `measuredAt`, over 60 s ahead or over 10 min old, and stops
  /// counting a position after 120 s with nothing received (the reporter
  /// sends every 10 s).
  static const resentFixField = 'resentAt';

  /// `--dart-define=MOVERA_MARK_RESENT_FIX=true`: a re-sent fix carries
  /// [resentFixField] (the send time). Off until contract v0.18.218 lands
  /// (an unknown key could be refused by a strict server).
  static const markResent = bool.fromEnvironment('MOVERA_MARK_RESENT_FIX');

  /// `--dart-define=MOVERA_SEND_PLACE_AGE=true`: contract v0.18.270
  /// (`contract.json#sendAge`) and v0.18.310 (`#arriveWide`). Every place
  /// carries its age, an unknown width goes as 0, and a rough Arrived tap
  /// goes to the server. Off until the server that reads them is live: then
  /// there is no age, an unknown width goes as 100 and a rough tap stays on
  /// the phone, as in build 103.
  static bool get sendAge => debugSendAge ?? _sendAge;
  static const _sendAge = bool.fromEnvironment('MOVERA_SEND_PLACE_AGE');

  @visibleForTesting
  static bool? debugSendAge;

  /// `--dart-define=MOVERA_ANDROID_GPS_STREAM=true`: the online position
  /// stream on Android reads the GPS provider (LocationManager) instead of
  /// the fused provider, which goes quiet on a still phone. Off by default:
  /// indoors the GPS provider gives nothing at all where the fused one
  /// still has Wi-Fi fixes. The recovery read (below) uses the GPS
  /// provider either way.
  static const androidGpsStream = bool.fromEnvironment(
    'MOVERA_ANDROID_GPS_STREAM',
  );
}

/// The age of the fix the server judges, as the driver warning sees it.
abstract final class FixAgeLimits {
  /// The server drops a fix measured longer ago than this.
  static const serverDrop = Duration(minutes: 5);

  /// With [FixFreshnessFlags.markResent] the server keeps a re-sent
  /// standing fix for up to this long (owner: 20 min) unless its country
  /// setting `staleFixMaxMinutes` says otherwise.
  static const serverDropResentDefault = Duration(minutes: 20);

  /// How long before the server's limit the driver is warned.
  static const warnMargin = Duration(minutes: 2);

  /// The fix age at which the driver is warned. [serverMinutes]: the
  /// server's `staleFixMaxMinutes` (used only with [markResent]).
  /// Contract v0.18.218 (`contract.json#staleFix.moving`): a fix whose
  /// `moving` is true never gets the longer limit, so [moving] keeps the
  /// 5 min rule.
  static Duration warnAfter({
    required bool markResent,
    int? serverMinutes,
    bool moving = false,
  }) {
    final limit = !markResent || moving
        ? serverDrop
        : resentLimit(serverMinutes: serverMinutes);
    return limit - warnMargin;
  }

  /// Contract v0.18.218 (`contract.json#staleFix.setting`): how long the
  /// server counts a re-sent standing fix, `CountryRules.staleFixMaxMinutes`
  /// (5 to 60; missing or out of range reads as 20).
  static Duration resentLimit({int? serverMinutes}) =>
      serverMinutes != null && serverMinutes >= 5 && serverMinutes <= 60
      ? Duration(minutes: serverMinutes)
      : serverDropResentDefault;

  /// Contract v0.18.218 (`contract.json#staleFix.server`): the server stores
  /// a fix with `resentAt` while it was measured at most
  /// max(10, staleFixMaxMinutes) minutes ago; the app re-sends that long.
  static Duration resendFor({int? serverMinutes}) {
    final limit = resentLimit(serverMinutes: serverMinutes);
    const stored = Duration(minutes: 10);
    return limit > stored ? limit : stored;
  }
}

/// One trace event of the tick telemetry; the area and name are already in
/// the contract's allow-list (`perm.location`), so no contract change.
typedef FixTraceSink =
    void Function(String area, String name, Map<String, Object?> fields);

/// Item 1: on each tick, whether the fix was fresh, read once or re-sent,
/// and its age. Never a coordinate. The trace buffer holds 300 events, so a
/// tick every 10 s is written only when the source or the age band
/// changes, and at most once a minute otherwise, with the number of ticks
/// since the last event.
class FixTelemetry {
  FixTelemetry({FixTraceSink? sink, DateTime Function()? now})
    : _sink = sink ?? TraceLog.instance.record,
      _now = now ?? DateTime.now;

  final FixTraceSink _sink;
  final DateTime Function() _now;

  /// The longest a steady state goes without an event.
  static const every = Duration(minutes: 1);

  FixSource? _lastSource;
  int? _lastBand;
  DateTime? _lastAt;
  int _ticks = 0;

  /// The age band: under 20 s, under 1 min, under 3 min, under 5 min, older.
  @visibleForTesting
  static int band(Duration? age) {
    if (age == null) return 5;
    if (age < const Duration(seconds: 20)) return 0;
    if (age < const Duration(minutes: 1)) return 1;
    if (age < const Duration(minutes: 3)) return 2;
    if (age < const Duration(minutes: 5)) return 3;
    return 4;
  }

  /// One tick. [age] is the fix's age (null: no fix); [inFront] whether
  /// the app is on screen. True when an event was written.
  bool tick(FixSource source, Duration? age, {required bool inFront}) {
    _ticks++;
    final now = _now();
    final b = band(age);
    final last = _lastAt;
    final due =
        source != _lastSource ||
        b != _lastBand ||
        last == null ||
        now.difference(last) >= every;
    if (!due) return false;
    final ms = age?.inMilliseconds;
    _sink('perm', 'location', {
      'kind': 'fix',
      'source': source.wire,
      if (ms != null) 'ms': ms.clamp(-9999999, 9999999),
      'state': inFront ? 'front' : 'back',
      'count': _ticks,
    });
    DriverLog.info(
      'fix ${source.wire} age=${age?.inSeconds ?? '-'}s '
      '${inFront ? 'front' : 'back'} ticks=$_ticks',
      name: 'live',
    );
    _lastSource = source;
    _lastBand = b;
    _lastAt = now;
    _ticks = 0;
    return true;
  }

  /// Sending stopped: the next start writes its first tick at once.
  void reset() {
    _lastSource = null;
    _lastBand = null;
    _lastAt = null;
    _ticks = 0;
  }
}

/// Item 2: when the position stream has been quiet longer than
/// [staleAfter], the reporter restarts it (in front) and asks the GPS for
/// one new fix. Never a tight loop: after each try the next waits
/// [firstBackoff], doubled each time up to [maxBackoff], until a fresh fix
/// arrives.
class FixRecovery {
  FixRecovery({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  /// A stream quiet for longer than this is recovered.
  static const staleAfter = Duration(seconds: 25);
  static const firstBackoff = Duration(seconds: 30);
  static const maxBackoff = Duration(minutes: 5);

  Duration _backoff = firstBackoff;
  DateTime? _nextAt;
  int _tries = 0;

  /// The tries since the stream last gave a fresh fix.
  int get tries => _tries;

  /// Whether to recover now, the stream quiet for [quietFor]. A yes counts
  /// as a try and sets the next wait.
  bool due(Duration quietFor) {
    // A restarted stream counts as quiet from its restart, so only a
    // fresh fix ([reset]) ends the back-off.
    if (quietFor <= staleAfter) return false;
    final now = _now();
    final next = _nextAt;
    if (next != null && now.isBefore(next)) return false;
    _nextAt = now.add(_backoff);
    final doubled = _backoff * 2;
    _backoff = doubled > maxBackoff ? maxBackoff : doubled;
    _tries++;
    return true;
  }

  /// A fresh fix came: the next quiet spell starts at [firstBackoff].
  void reset() {
    _backoff = firstBackoff;
    _nextAt = null;
    _tries = 0;
  }
}

/// Item 4: "Your position is old — open Movera" before the server drops
/// the driver. [stale] drives the banner under the online strip; in the
/// background a local notification says the same, once per stale spell,
/// and is taken away when the position is fresh again.
class StalePositionWarning {
  StalePositionWarning({MethodChannel? channel, bool Function()? notifies})
    : _channel = channel ?? const MethodChannel(channelName),
      _notifies =
          notifies ??
          (() =>
              !kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.android ||
                  defaultTargetPlatform == TargetPlatform.iOS));

  /// The channel `MainActivity` and `AppDelegate` already answer for the
  /// notification permission.
  static const channelName = 'se.movera.driver/notifications';

  static StalePositionWarning instance = StalePositionWarning();

  final MethodChannel _channel;
  final bool Function() _notifies;

  /// True while the driver's position is about to be dropped.
  final ValueNotifier<bool> stale = ValueNotifier<bool>(false);

  bool _notified = false;

  /// The reporter's verdict on each tick. [inFront]: the app is on screen
  /// (the banner is enough then).
  void update(bool isStale, {required bool inFront}) {
    if (stale.value != isStale) stale.value = isStale;
    if (!isStale) {
      if (_notified) {
        _notified = false;
        _invoke('staleFixClear', null);
      }
      return;
    }
    if (inFront || _notified) return;
    _notified = true;
    _invoke('staleFix', {'title': tr.staleFixTitle, 'body': tr.staleFixBody});
  }

  /// Sending stopped (offline): nothing is stale any more.
  void clear() => update(false, inFront: true);

  void _invoke(String method, Object? arguments) {
    if (!_notifies()) return;
    void failed(Object e) =>
        // An old build without the method: the banner still shows.
        DriverLog.warn('stale fix notice not shown: ${e.runtimeType}');
    try {
      unawaited(
        _channel.invokeMethod<void>(method, arguments).catchError(failed),
      );
    } catch (e) {
      failed(e);
    }
  }
}
