import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/voice_engine.dart';

import 'package:movera/core/chat/chat_speech_io.dart'
    if (dart.library.js_interop) 'package:movera/core/chat/chat_speech_web.dart'
    as device;

/// What a sentence of the trip voice is about (plan section 5.1).
enum VoiceKind {
  /// A rider message read aloud (Read rider messages).
  message,

  /// A trip event (Announce trip events).
  event,

  /// A turn of Movera's own guidance (Voice navigation).
  navigation,

  /// A device issue (Announce device issues).
  device,

  /// A sample from the Test voice button or the voice list.
  test,
}

/// One of the 10 Movera voices (owner Q2/Q3, 2026-12-30): a phone voice
/// ([slot] in the phone's list for the app language) with its own [pitch]
/// and [rate]. The same 10 on every phone and in every language; on a
/// phone with more voices they sound more different.
@immutable
class TripVoicePreset {
  const TripVoicePreset(
    this.id, {
    this.slot = 0,
    this.pitch = 1,
    this.rate = .5,
  });

  final String id;
  final int slot;
  final double pitch;
  final double rate;

  static const List<TripVoicePreset> all = <TripVoicePreset>[
    TripVoicePreset('clear'),
    TripVoicePreset('calm', slot: 1, pitch: .95, rate: .44),
    TripVoicePreset('warm', slot: 2, pitch: .9, rate: .47),
    TripVoicePreset('fast', pitch: 1.05, rate: .62),
    TripVoicePreset('soft', slot: 3, pitch: 1.08, rate: .45),
    TripVoicePreset('deep', slot: 1, pitch: .7, rate: .48),
    TripVoicePreset('bright', slot: 2, pitch: 1.25, rate: .53),
    TripVoicePreset('slow', slot: 3, rate: .38),
    TripVoicePreset('low', slot: 4, pitch: .8, rate: .46),
    TripVoicePreset('strong', slot: 5, pitch: .92, rate: .56),
  ];

  static TripVoicePreset byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => all.first);

  /// The phone voice of this preset among [voices] for [locale]: the
  /// voices of that exact locale first, then the same language, each in
  /// name order; [slot] wraps round a short list. Null with no voices.
  PhoneVoice? pick(List<PhoneVoice> voices, String locale) {
    final language = locale.split(RegExp('[-_]')).first.toLowerCase();
    String norm(String l) => l.replaceAll('_', '-').toLowerCase();
    final same = [
      for (final v in voices)
        if (norm(v.locale).split('-').first == language) v,
    ];
    if (same.isEmpty) return null;
    same.sort((a, b) {
      final ea = norm(a.locale) == norm(locale) ? 0 : 1;
      final eb = norm(b.locale) == norm(locale) ? 0 : 1;
      return ea != eb ? ea - eb : a.name.compareTo(b.name);
    });
    return same[slot % same.length];
  }
}

/// No voice during a call (plan 5.1/5.5): the trip call sessions say here
/// while they are on.
abstract final class CallPresence {
  static final Set<Object> _calls = <Object>{};

  static bool get inCall => _calls.isNotEmpty;

  static void update(Object call, bool on) {
    if (on) {
      if (_calls.add(call)) TripVoice.quiet();
    } else {
      _calls.remove(call);
    }
  }

  @visibleForTesting
  static void debugReset() => _calls.clear();
}

/// SOUND-VOICE-ACCESSIBILITY (plan section 5.1): the one speaker for all
/// that talks (rider messages, trip events, navigation, device issues,
/// the test button). The chosen Movera voice, at the General volume
/// (navigation at 70 % of it while "30 % lower" is on); one sentence at a
/// time, a new navigation sentence replaces one not yet said; nothing
/// while a call is on. Android / iOS: the phone's text-to-speech
/// (flutter_tts); web: the browser's `speechSynthesis`.
abstract final class TripVoice {
  /// Tests put a fake here.
  @visibleForTesting
  static VoiceEngine? debugEngine;

  static VoiceEngine? _engine;
  static VoiceEngine get engine =>
      debugEngine ?? (_engine ??= device.defaultVoiceEngine());

  static final List<_Line> _queue = <_Line>[];
  static bool _speaking = false;
  static final Map<String, Future<List<PhoneVoice>>> _voices = {};

  /// "30 % lower" (owner): navigation at 70 % of the volume.
  static const double navigationShare = .7;

  /// Puts [text] in line; false when nothing will be said (empty, or a
  /// call is on). [voiceId] plays another voice (the voice list).
  static bool speak(
    String text, {
    required VoiceKind kind,
    String? language,
    String? voiceId,
  }) {
    if (text.trim().isEmpty || CallPresence.inCall) return false;
    if (kind == VoiceKind.navigation) {
      _queue.removeWhere((l) => l.kind == VoiceKind.navigation);
    }
    if (kind == VoiceKind.test) {
      // A sample replaces everything: the driver wants to hear it now.
      _queue.clear();
      unawaited(_stopEngine());
    }
    _queue.add(
      _Line(
        text,
        kind,
        language ?? DriverAppTexts.language,
        voiceId ?? SoundSettings.voiceId.value,
      ),
    );
    unawaited(_pump());
    return true;
  }

  /// A call started: what is said stops, what waits is dropped.
  static void quiet() {
    _queue.clear();
    unawaited(_stopEngine());
  }

  /// The volume [kind] is said at.
  static double volumeFor(VoiceKind kind) {
    final v = SoundSettings.volume.value.clamp(0.0, 1.0);
    return kind == VoiceKind.navigation && SoundSettings.navigationLower.value
        ? v * navigationShare
        : v;
  }

  /// The line [engine] gets for [text] said by [voiceId] in [language].
  static Future<VoiceLine> lineFor(
    String text, {
    required VoiceKind kind,
    required String language,
    required String voiceId,
  }) async {
    final locale = voiceLocale(language);
    final preset = TripVoicePreset.byId(voiceId);
    List<PhoneVoice> voices;
    try {
      voices = await (_voices[locale] ??= engine.voices(locale));
    } catch (_) {
      _voices.remove(locale);
      voices = const [];
    }
    return VoiceLine(
      text: text,
      locale: locale,
      voice: preset.pick(voices, locale),
      pitch: preset.pitch,
      rate: preset.rate,
      volume: volumeFor(kind),
    );
  }

  static Future<void> _pump() async {
    if (_speaking) return;
    _speaking = true;
    try {
      while (_queue.isNotEmpty) {
        final line = _queue.removeAt(0);
        if (CallPresence.inCall) {
          _queue.clear();
          break;
        }
        try {
          await engine.say(
            await lineFor(
              line.text,
              kind: line.kind,
              language: line.language,
              voiceId: line.voiceId,
            ),
          );
        } catch (e) {
          // No voice on this phone: the screens still show it all.
          debugPrint('trip voice: $e');
        }
      }
    } finally {
      _speaking = false;
    }
  }

  static Future<void> _stopEngine() async {
    try {
      await engine.stop();
    } catch (_) {
      // Nothing to stop.
    }
  }

  @visibleForTesting
  static void debugReset() {
    _queue.clear();
    _speaking = false;
    _voices.clear();
    _engine = null;
    debugEngine = null;
  }
}

class _Line {
  _Line(this.text, this.kind, this.language, this.voiceId);

  final String text;
  final VoiceKind kind;
  final String language;
  final String voiceId;
}
