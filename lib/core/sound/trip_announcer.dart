import 'package:flutter/foundation.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';

/// The 8 trip events the voice says (owner Q4, 2026-12-30).
enum TripEvent {
  newRequest,
  riderCancelled,
  riderOnTheWay,
  waitingStarted,
  tripStarted,
  oneMinute,
  arrived,
  routeChanged,
}

/// The 4 device issues the voice says (owner Q5 + the battery banner).
enum DeviceIssue { noInternet, gpsLost, soundOff, battery }

/// SOUND-VOICE plan 5.5/5.6: what the trip voice says about the trip, the
/// phone and the road, each only while its switch is on (Announce trip
/// events, Announce device issues, Voice navigation). The screens call it
/// at the moment the thing happens; it never repeats the same device issue
/// within [issueGap].
abstract final class TripAnnouncer {
  /// Tests see what would be said here (`event:<name>`, `device:<name>`,
  /// `nav:<text>`) instead of the voice.
  @visibleForTesting
  static void Function(String what)? debugSaid;

  @visibleForTesting
  static DateTime Function()? debugClock;

  /// The same device issue is said again only after this.
  static const Duration issueGap = Duration(seconds: 60);

  static final Map<DeviceIssue, DateTime> _lastIssue = {};

  static final List<String> _once = <String>[];

  /// Says [event] (Announce trip events on). True when it was handed on.
  /// With [once] (e.g. the trip id), the same event for it is said only
  /// once, however often the server repeats it.
  static bool event(TripEvent event, {String? once}) {
    if (!SoundSettings.tripEvents.value) return false;
    if (once != null) {
      final key = '${event.name}:$once';
      if (_once.contains(key)) return false;
      _once.add(key);
      if (_once.length > 50) _once.removeAt(0);
    }
    return _say('event:${event.name}', _eventText(event), VoiceKind.event);
  }

  /// Says [issue] (Announce device issues on); [percent] for the battery.
  static bool device(DeviceIssue issue, {int? percent}) {
    if (!SoundSettings.deviceIssues.value) return false;
    final now = (debugClock ?? DateTime.now)();
    final last = _lastIssue[issue];
    // The battery has its own levels (25 %, 15 %): each is said.
    if (issue != DeviceIssue.battery &&
        last != null &&
        now.difference(last) < issueGap) {
      return false;
    }
    _lastIssue[issue] = now;
    return _say(
      'device:${issue.name}',
      _issueText(issue, percent ?? 0),
      VoiceKind.device,
    );
  }

  /// One turn of the guidance (Voice navigation on).
  static bool navigation(String text) {
    if (!SoundSettings.navigationVoice.value) return false;
    return _say('nav:$text', text, VoiceKind.navigation);
  }

  static bool _say(String what, String text, VoiceKind kind) {
    final debug = debugSaid;
    if (debug != null) {
      debug(what);
      return true;
    }
    return TripVoice.speak(text, kind: kind);
  }

  static String _eventText(TripEvent event) => switch (event) {
    TripEvent.newRequest => tr.soundSayNewRequest,
    TripEvent.riderCancelled => tr.soundSayRiderCancelled,
    TripEvent.riderOnTheWay => tr.soundSayRiderOnTheWay,
    TripEvent.waitingStarted => tr.soundSayWaitingStarted,
    TripEvent.tripStarted => tr.soundSayTripStarted,
    TripEvent.oneMinute => tr.soundSayOneMinute,
    TripEvent.arrived => tr.soundSayArrived,
    TripEvent.routeChanged => tr.soundSayRouteChanged,
  };

  static String _issueText(DeviceIssue issue, int percent) => switch (issue) {
    DeviceIssue.noInternet => tr.soundSayNoInternet,
    DeviceIssue.gpsLost => tr.soundSayGpsLost,
    DeviceIssue.soundOff => tr.soundSaySoundOff,
    DeviceIssue.battery => tr.soundSayBattery(percent),
  };

  @visibleForTesting
  static void debugReset() {
    _lastIssue.clear();
    _once.clear();
    debugSaid = null;
    debugClock = null;
  }
}
