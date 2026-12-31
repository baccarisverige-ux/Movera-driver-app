import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/core/sound/offer_sounds.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/logging/trace_log.dart';

// Home reads the offer alert (G4-E6), the phone's sound (decision 2) and
// SOUND-VOICE's flash and spoken alerts through this file.
export 'package:movera/core/sound/flash_alert.dart';
export 'package:movera/core/sound/offer_alert.dart';
export 'package:movera/core/sound/phone_sound.dart';
export 'package:movera/core/sound/trip_announcer.dart';

/// Plays the radar sound again and again while it runs.
abstract class RadarSoundPlayer {
  Future<void> startLoop();
  Future<void> stop();

  /// Unlocks sound during a tap: phones' browsers play sound only after
  /// one has started inside a tap.
  Future<void> prime() async {}

  /// Releases the native player (D-17). Nothing plays after it.
  Future<void> dispose() async {}
}

/// The Movera offer sound on Home (the owner's sound,
/// assets/sounds/radar_offer.mp3), looped while an offer that rings is up.
///
/// G4-E6 (owner "Sound + vibration", contract v0.18.6
/// `driverOffers.push.rule`): it rings for Exclusive and hand-sent
/// (assigned) offers; Radar offers stay quiet (until v0.18.6 it rang for
/// Radar offers, R15-5). Home decides which offers ring
/// (`home_offer_sound.dart`).
///
/// It starts when an offer the driver has not heard yet shows, and stops
/// when no offers are left, or when the driver accepts or rejects
/// ([silence]). New Year design 23 (owner 29 Dec 2026): it never stops by
/// itself; a tap on the screen no longer stops it. While Home is hidden
/// (another page, another app, phone locked) it pauses ([pause]) and the
/// same offer rings again when Home shows it. A new offer after that
/// starts it again; each new offer also calls [onNewOffer] (the vibration),
/// once.
class RadarOfferSound {
  RadarOfferSound({RadarSoundPlayer? player, this.onNewOffer})
    : _ownsPlayer = player == null && debugPlayer == null,
      _player =
          player ??
          debugPlayer ??
          debugCreate?.call() ??
          (DriverRuntimeConfig.current.radarSound
              ? AudioRadarSound()
              : _SilentSound());

  /// Tests put a fake player here.
  @visibleForTesting
  static RadarSoundPlayer? debugPlayer;

  /// Tests make the sound's own player here; it is released on [dispose].
  @visibleForTesting
  static RadarSoundPlayer Function()? debugCreate;

  final RadarSoundPlayer _player;
  final bool _ownsPlayer;

  /// Tests see the Test alerts sound here instead of the device.
  @visibleForTesting
  static void Function()? debugTest;

  static AudioRadarSound? _test;

  /// Sound & voice › Test alerts (plan 5.8): the offer sound once, at the
  /// volume and with "Always play" as an offer has it. Quiet on machines
  /// without sound (integration tests).
  static Future<void> playTest() async {
    final debug = debugTest;
    if (debug != null) return debug();
    if (!DriverRuntimeConfig.current.radarSound) return;
    try {
      await (_test ??= AudioRadarSound()).playOnce();
    } catch (_) {
      // No audio: nothing to hear.
    }
  }

  /// Tests see the picker's play button here instead of the device.
  @visibleForTesting
  static void Function(String id)? debugSample;

  /// Sound & voice › Offer sound: the play button of [id], once, as an
  /// offer plays it (volume, always play); a second tap starts it again.
  static Future<void> playSample(String id) async {
    final debug = debugSample;
    if (debug != null) return debug(id);
    if (!DriverRuntimeConfig.current.radarSound) return;
    try {
      await (_test ??= AudioRadarSound()).playOnce(id: id);
    } catch (_) {
      // No audio: nothing to hear.
    }
  }

  /// Called once for each offer heard for the first time.
  final void Function()? onNewOffer;

  /// Offers already vibrated for.
  final Set<String> _heard = <String>{};

  /// NY-23: offers the driver accepted or rejected (or Match): quiet.
  final Set<String> _done = <String>{};

  /// The offers of the last [sync].
  Set<String> _current = <String>{};
  bool _playing = false;

  bool get playing => _playing;

  /// [ids]: the offers that ring on Home now (empty: none left).
  void sync(Iterable<String> ids) {
    final now = ids.toSet();
    _current = now;
    _heard.retainAll(now);
    _done.retainAll(now);
    if (now.isEmpty) {
      _set(false);
      return;
    }
    final fresh = !now.every(_heard.contains);
    _heard.addAll(now);
    _set(!now.every(_done.contains));
    if (fresh) {
      onNewOffer?.call();
    }
  }

  /// Accept or reject (or Match): quiet until a new offer comes.
  void silence() {
    _done.addAll(_current);
    _set(false);
  }

  /// NY-23: Home hidden for a while (another page, another app, phone
  /// locked): quiet now, and the same offer rings again on [sync].
  void pause() => _set(false);

  bool _primed = false;

  /// A tap on Home: (once) unlock sound for later offers. NY-23: it no
  /// longer stops the sound.
  void tap() {
    if (!_primed) {
      _primed = true;
      // driver-u49: a refused prime (no user activation yet) is tried
      // again on the next tap.
      unawaited(_player.prime().catchError((Object _) => _primed = false));
    }
  }

  void dispose() {
    _set(false);
    _heard.clear();
    _done.clear();
    _current = <String>{};
    if (_ownsPlayer) {
      unawaited(_player.dispose().catchError((Object _) {}));
    }
  }

  void _set(bool on) {
    if (_playing == on) {
      return;
    }
    _playing = on;
    // Job 4 step 6d: no notice tone over the offer sound.
    AppTones.busy(this, on);
    unawaited(
      (on ? _player.startLoop() : _player.stop()).catchError((Object _) {}),
    );
  }
}

class _SilentSound implements RadarSoundPlayer {
  @override
  Future<void> startLoop() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> prime() async {}
  @override
  Future<void> dispose() async {}
}

/// The driver's offer sound (owner GO ~19:30 UTC 30 Dec: one of 11,
/// [SoundSettings.offerSound]; start Movera, assets/sounds/radar_offer.mp3),
/// looped.
///
/// D-17: each call waits for the one before it, so the silent [prime]
/// (volume 0, play, stop, volume 1) never mixes with [startLoop], and
/// [dispose] releases the native player once the calls before it ran.
class AudioRadarSound implements RadarSoundPlayer {
  AudioRadarSound({@visibleForTesting AudioPlayer Function()? create})
    : _create = create ?? AudioPlayer.new;

  final AudioPlayer Function() _create;
  AudioPlayer? _audio;
  bool _closed = false;
  Future<void> _queue = Future<void>.value();

  /// Runs [op] after every call before it; skipped once disposed.
  Future<void> _then(
    Future<void> Function(AudioPlayer audio) op, {
    bool create = true,
  }) {
    final next = _queue.then((_) async {
      if (_closed) return;
      final audio = create ? (_audio ??= _create()) : _audio;
      if (audio != null) await op(audio);
    });
    _queue = next.catchError((Object _) {});
    return next;
  }

  /// The chosen sound's file, read at each play (a new pick is heard at
  /// the next offer).
  static Source _source([String? id]) =>
      AssetSource(OfferSounds.asset(id ?? SoundSettings.offerSound.value));

  /// The file a loop plays now (tests, the trace).
  static String get file => OfferSounds.asset(SoundSettings.offerSound.value);

  /// SOUND-VOICE 5.4 "Always play trip requests" (owner Q6): the offer
  /// sound plays on silent while the app is open: iOS `playback` (the
  /// silent switch is not followed), Android the alarm stream (plays with
  /// the ringer off). Off = today's sound (no context of its own).
  static final AudioContext alwaysContext = AudioContext(
    iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.alarm,
      audioFocus: AndroidAudioFocus.gainTransientMayDuck,
    ),
  );

  /// The alarm context was put on this player (turned back when off).
  bool _always = false;

  /// The context the next play takes: [alwaysContext] while the setting
  /// is on; the default once after it was on; else none (today's).
  AudioContext? _context() {
    final on = SoundSettings.alwaysPlayRequests.value;
    if (on) {
      _always = true;
      return alwaysContext;
    }
    if (_always) {
      _always = false;
      return AudioContext();
    }
    return null;
  }

  @override
  Future<void> startLoop() => _then((audio) async {
    TraceLog.instance.sound('loop', file, caller: 'AudioRadarSound');
    await audio.setReleaseMode(ReleaseMode.loop);
    // SOUND-VOICE 5.3: at the driver's General volume, never below
    // SoundSettings.ringFloor (CRITICAL C).
    await audio.play(
      _source(),
      volume: SoundSettings.ringVolume,
      ctx: _context(),
    );
  });

  /// Sound & voice › Test alerts: the offer sound once, as an offer plays
  /// it (volume, always play); [id] = a sound of the picker instead.
  Future<void> playOnce({String? id}) => _then((audio) async {
    TraceLog.instance.sound(
      'play',
      OfferSounds.asset(id ?? SoundSettings.offerSound.value),
      caller: 'AudioRadarSound.test',
    );
    await audio.stop();
    await audio.setReleaseMode(ReleaseMode.stop);
    await audio.play(
      _source(id),
      volume: SoundSettings.ringVolume,
      ctx: _context(),
    );
  });

  @override
  Future<void> stop() => _then((audio) => audio.stop(), create: false);

  @override
  Future<void> prime() => _then((audio) async {
    TraceLog.instance.sound('prime', file, caller: 'AudioRadarSound');
    await audio.setVolume(0);
    try {
      await audio.play(_source());
      await audio.stop();
    } finally {
      // driver-u49: a refused play must not leave the player muted.
      await audio.setVolume(1);
    }
  });

  @override
  Future<void> dispose() {
    final last = _queue.then((_) async {
      final audio = _audio;
      _audio = null;
      await audio?.dispose();
    });
    _closed = true;
    _queue = last.catchError((Object _) {});
    return last;
  }
}
