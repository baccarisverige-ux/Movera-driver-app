import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:movera/core/sound/sound_settings.dart';

/// The app's own short sounds (made for Movera, no outside files):
/// `assets/sounds/chat_message.wav` for a new chat message (§78
/// `chat.sound`) and `assets/sounds/call_ring.wav`, looped while an
/// in-app call rings on this phone (§62: calls always ring).
///
/// Every call is safe to make anywhere: a browser that blocks sound
/// before the first tap, or a phone without audio, simply stays quiet.
abstract class TonePlayer {
  /// One short sound.
  Future<void> playOnce(String asset);

  /// [asset] again and again until [stop].
  Future<void> loop(String asset);
  Future<void> stop();
  Future<void> dispose();
}

abstract final class AppTones {
  static const String chatMessage = 'sounds/chat_message.wav';
  static const String callRing = 'sounds/call_ring.wav';

  /// Job 4 step 6d (owner 2026-12-03 "short soft sound 1", 0.3 s): an
  /// important notice that comes while the app is open.
  static const String notice = 'sounds/sound-option-1.wav';

  /// Owner 2026-12-25: the time to drive for a booked ride came (2.4 s).
  static const String bookedRide = 'sounds/booked_ride.mp3';

  /// Tests put a fake here; else a new [AudioTonePlayer].
  @visibleForTesting
  static TonePlayer Function()? debugCreate;

  static TonePlayer create() => debugCreate?.call() ?? AudioTonePlayer();

  static TonePlayer? _chat;

  /// The new-message sound (one shared player).
  static Future<void> playChatMessage() async {
    try {
      await (_chat ??= create()).playOnce(chatMessage);
    } catch (_) {
      // Autoplay blocked (web) or no audio: the message still shows.
    }
  }

  static TonePlayer? _booked;
  static DateTime? _bookedAt;

  /// The booked ride's chime, once; quiet while a call rings.
  static Future<void> playBookedRide() async {
    if (_busy.isNotEmpty) return;
    _bookedAt = (debugClock ?? DateTime.now)();
    try {
      await (_booked ??= create()).playOnce(bookedRide);
    } catch (_) {
      // No audio: the sheet still shows.
    }
  }

  @visibleForTesting
  static void debugReset() {
    _booked = null;
    _bookedAt = null;
    _chat = null;
    _notice = null;
    _lastNotice = null;
    _busy.clear();
    _restore?.cancel();
    _restore = null;
  }

  // Job 4 step 6d: the notice tone.

  static TonePlayer? _notice;
  static DateTime? _lastNotice;
  static final Set<Object> _busy = <Object>{};
  static Timer? _restore;

  @visibleForTesting
  static DateTime Function()? debugClock;

  @visibleForTesting
  static Future<void> Function(AudioContext context)? debugSetContext;

  /// The notice's sound: on iOS `ambient` (muted by the silent switch,
  /// follows the volume, mixes with the driver's music); on Android the
  /// notification stream (the ringer mode and its volume), no focus taken.
  /// AppTones' other sounds keep audioplayers' default (iOS `playback`).
  static final AudioContext noticeContext = AudioContext(
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.notificationEvent,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  /// A call ring or the offer sound is on ([owner]); no notice tone then.
  static void busy(Object owner, bool on) {
    if (on) {
      _busy.add(owner);
      // A ring must not start under the notice's (silent-switch) session.
      if (_restore != null) debugRestoreNow();
    } else {
      _busy.remove(owner);
    }
  }

  static Future<void> _setContext(AudioContext context) =>
      (debugSetContext ?? AudioPlayer.global.setAudioContext)(context);

  /// Plays the notice tone once; quiet during a ring or an offer sound and
  /// within 2 s of the last one. True when it played.
  static Future<bool> playNotice() async {
    if (_busy.isNotEmpty) return false;
    final now = (debugClock ?? DateTime.now)();
    // The push about the same moment stays quiet under the chime.
    final booked = _bookedAt;
    if (booked != null &&
        now.difference(booked) < const Duration(milliseconds: 2500)) {
      return false;
    }
    final last = _lastNotice;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      return false;
    }
    _lastNotice = now;
    try {
      // iOS has one audio session for the whole app: the notice's, then
      // the default again so a call still rings in silent mode.
      await _setContext(noticeContext);
      await (_notice ??= create()).playOnce(notice);
      _restore?.cancel();
      _restore = Timer(const Duration(milliseconds: 600), debugRestoreNow);
      return true;
    } catch (_) {
      // No audio: the bell still shows the notice.
      return false;
    }
  }

  /// The default audio context again (the timer after the tone).
  @visibleForTesting
  static void debugRestoreNow() {
    _restore?.cancel();
    _restore = null;
    unawaited(_setContext(AudioContext()).catchError((Object _) {}));
  }
}

/// [TonePlayer] on `audioplayers`; calls run one after the other.
class AudioTonePlayer implements TonePlayer {
  AudioTonePlayer({@visibleForTesting AudioPlayer Function()? create})
    : _create = create ?? AudioPlayer.new;

  final AudioPlayer Function() _create;
  AudioPlayer? _audio;
  bool _closed = false;
  Future<void> _queue = Future<void>.value();

  Future<void> _then(Future<void> Function(AudioPlayer a) op) {
    final next = _queue.then((_) async {
      if (_closed) return;
      await op(_audio ??= _watch(_create()));
    });
    _queue = next.catchError((Object _) {});
    return _queue;
  }

  String _asset = '';

  /// v0.18.193 (contract.json#diagnosticTrace, area sound): every player
  /// state change is traced, so a native play Dart never asked for shows.
  AudioPlayer _watch(AudioPlayer a) {
    try {
      a.onPlayerStateChanged.listen(
        (s) => TraceLog.instance.sound('player_state', _asset, state: s.name),
        onError: (Object _) {},
      );
    } catch (_) {
      // A fake player in tests has no stream.
    }
    return a;
  }

  @override
  Future<void> playOnce(String asset) => _then((a) async {
    _asset = asset;
    TraceLog.instance.sound('play', asset, caller: 'AppTones');
    await a.stop();
    await a.setReleaseMode(ReleaseMode.stop);
    // SOUND-VOICE 5.3: every Movera sound at the General volume.
    await a.play(AssetSource(asset), volume: SoundSettings.volume.value);
  });

  @override
  Future<void> loop(String asset) => _then((a) async {
    _asset = asset;
    TraceLog.instance.sound('loop', asset, caller: 'AppTones');
    await a.setReleaseMode(ReleaseMode.loop);
    // CRITICAL C: the call ring never below SoundSettings.ringFloor.
    await a.play(
      AssetSource(asset),
      volume: asset == AppTones.callRing
          ? SoundSettings.ringVolume
          : SoundSettings.volume.value,
    );
  });

  @override
  Future<void> stop() => _then((a) => a.stop());

  @override
  Future<void> dispose() {
    final last = _queue.then((_) async {
      final a = _audio;
      _audio = null;
      await a?.dispose();
    });
    _closed = true;
    _queue = last.catchError((Object _) {});
    return _queue;
  }
}

/// Rings while [isRinging] says so (an incoming call not yet answered,
/// declined, missed or failed) and stops for good after [dispose].
class CallRingtone {
  CallRingtone({TonePlayer? player}) : _player = player ?? AppTones.create();

  final TonePlayer _player;
  bool _on = false;
  bool _closed = false;

  bool get ringing => _on;

  /// Starts or stops the ring to match [ringing].
  void update(bool ringing) {
    if (_closed || ringing == _on) return;
    _on = ringing;
    AppTones.busy(this, ringing);
    unawaited(
      (ringing ? _player.loop(AppTones.callRing) : _player.stop()).catchError(
        (Object _) {},
      ),
    );
  }

  void dispose() {
    update(false);
    _closed = true;
    unawaited(_player.dispose().catchError((Object _) {}));
  }
}
