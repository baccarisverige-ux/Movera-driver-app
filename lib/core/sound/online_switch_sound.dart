import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/phone_sound.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/logging/trace_log.dart';

/// Owner 2026-11-26: a short sound when the driver goes online
/// (`assets/sounds/radar_on_clean.mp3`) and offline
/// (`radar_off_clean.mp3`), with a light haptic. Owner 2026-11-27: the
/// cleaned versions replace the first ones (`radar_on.mp3`,
/// `radar_off.mp3`, kept in the repo, unused, Rule 21). The cleaned files
/// are a noise-cleaned edit of the same Pixabay "notification center"
/// sound (Pixabay content licence); offline is the same, lower pitch. Quiet while the
/// phone is on silent (or very low) and while the driver's Sound & voice
/// "General volume" is at 0; the haptic follows his Vibration setting.
///
/// New Year designs 25 + 27 (owner approved 29 Dec 2026): a slow low
/// "thump" at the tap ([tap], the first part of the approved
/// plan/sounds/radar-current-click2/3-low-thump-slow.wav), then today's
/// sound, cleaned (the approved plan/sounds/radar-current-click/ version:
/// [online], [offline]), the moment "ON" shows up / the red button starts
/// to disappear (the Go button says when). The files of 27 Nov stay
/// (`radar_on_clean.mp3`, `radar_off_clean.mp3`, unused, Rule 21).
abstract final class OnlineSwitchSound {
  static const String online = 'sounds/radar_on_clean2.mp3';
  static const String offline = 'sounds/radar_off_clean2.mp3';

  /// Design 25: the slow low thump at the tap on the Go / red button.
  static const String tap = 'sounds/radar_tap_thump.mp3';

  /// Tests see what plays here instead of the device (`sound:<asset>`,
  /// `haptic`).
  @visibleForTesting
  static void Function(String what)? debugAlert;

  @visibleForTesting
  static SettingsRepository Function()? debugSettings;

  static TonePlayer? _player;

  /// Owner 2026-11-29 (driver PIN, contract v0.18.175/182): a short rising
  /// Movera chime once the right PIN started the ride (after `start`, never
  /// on verify alone). Candidate A, synthesised for Movera (no third-party
  /// audio); same quiet rules as the radar sounds.
  static const String rideStart = 'sounds/ride_start_a.mp3';

  /// Design 25: at the tap that starts going online or offline. No haptic
  /// of its own: the light haptic stays with the online / offline sound,
  /// as today.
  static Future<void> tapped() => _play(tap, haptic: false);
  static Future<void> wentOnline() => _play(online);
  static Future<void> rideStarted() => _play(rideStart);
  static Future<void> wentOffline() => _play(offline);

  static Future<void> _play(String asset, {bool haptic = true}) async {
    // v0.18.193 (contract.json#diagnosticTrace): every play request, with
    // its caller, before any quiet rule (the radar_on detector reads it).
    TraceLog.instance.sound('play', asset, caller: 'OnlineSwitchSound');
    if (haptic && OfferAlertSettings.vibrate.value) {
      _do('haptic', () => unawaited(HapticFeedback.lightImpact()));
    }
    try {
      if (await PhoneSoundCheck.read() == PhoneSound.off) return;
      if (!await _soundOn()) return;
    } catch (_) {
      return;
    }
    _do('sound:$asset', () {
      // Like the radar offer sound: machines without a sound device
      // (integration tests) turn the radar sounds off.
      if (!DriverRuntimeConfig.current.radarSound) return;
      unawaited(
        (_player ??= AppTones.create())
            .playOnce(asset)
            .catchError((Object _) {}),
      );
    });
  }

  /// Sound & voice › General volume above 0 (on when never saved).
  static Future<bool> _soundOn() async {
    try {
      final data = await (debugSettings?.call() ?? SettingsRepository()).read(
        'sound',
      );
      // CRITICAL C: an old saved 0 (no own mark) is not his choice.
      final volume = SoundSettings.ownVolume(data);
      return volume == null || volume > 0;
    } catch (_) {
      return true;
    }
  }

  static void _do(String what, void Function() device) {
    final debug = debugAlert;
    if (debug != null) {
      debug(what);
      return;
    }
    try {
      device();
    } catch (_) {
      // No sound on this device: the switch still happened.
    }
  }

  @visibleForTesting
  static void debugReset() {
    _player = null;
    debugAlert = null;
    debugSettings = null;
  }
}
