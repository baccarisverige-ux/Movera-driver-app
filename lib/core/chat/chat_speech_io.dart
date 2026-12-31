import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/core/sound/voice_engine.dart';

/// What the phone's voice does; tests put a fake in [ChatSpeech.engine].
abstract class SpeechEngine {
  Future<void> speak(String text, String locale);
}

/// Android and iOS: the phone's own text-to-speech (flutter_tts) in the
/// app language. SOUND-VOICE: also the trip voice's engine, with the
/// voice, pitch, speed and volume of the chosen Movera voice.
class FlutterTtsEngine implements SpeechEngine, VoiceEngine {
  FlutterTts? _tts;

  /// iOS (plan 5, Fable 30 Dec on Q6): while the voice speaks, other audio
  /// (music, the map app) goes lower and keeps playing; after it, the
  /// shared session stops and tells the others (autoStopSharedSession), so
  /// they come back to full volume.
  static const iosOptions = [
    IosTextToSpeechAudioCategoryOptions.duckOthers,
    IosTextToSpeechAudioCategoryOptions.mixWithOthers,
  ];

  FlutterTts _ready() {
    final made = _tts;
    if (made != null) return made;
    final tts = _tts = FlutterTts();
    // One sentence at a time: say() completes once it was said.
    unawaited(
      Future<void>.sync(
        () => tts.awaitSpeakCompletion(true),
      ).catchError((Object _) {}),
    );
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      unawaited(
        Future<void>.sync(() async {
          await tts.setSharedInstance(true);
          await tts.autoStopSharedSession(true);
          await tts.setIosAudioCategory(
            IosTextToSpeechAudioCategory.playback,
            iosOptions,
            IosTextToSpeechAudioMode.voicePrompt,
          );
        }).catchError((Object _) {}),
      );
    }
    return tts;
  }

  @override
  Future<void> speak(String text, String locale) async {
    final tts = _ready();
    await tts.setLanguage(locale);
    await tts.speak(text);
  }

  @override
  Future<List<PhoneVoice>> voices(String locale) async {
    final raw = await _ready().getVoices;
    if (raw is! List) return const [];
    return [
      for (final v in raw)
        if (v is Map && v['name'] is String && v['locale'] is String)
          PhoneVoice(
            name: v['name'] as String,
            locale: v['locale'] as String,
            gender: v['gender'] is String ? v['gender'] as String : null,
            quality: v['quality'] is String ? v['quality'] as String : null,
          ),
    ];
  }

  @override
  Future<void> say(VoiceLine line) async {
    final tts = _ready();
    await tts.setLanguage(line.locale);
    final voice = line.voice;
    if (voice != null) {
      await tts.setVoice({'name': voice.name, 'locale': voice.locale});
    }
    await tts.setPitch(line.pitch);
    await tts.setSpeechRate(line.rate);
    await tts.setVolume(line.volume);
    // Android: takes the audio focus, so music goes lower meanwhile.
    await tts.speak(line.text, focus: true);
  }

  @override
  Future<void> stop() async => _tts?.stop();
}

/// A [SpeechEngine] that only says text in a locale (a test's), used as
/// the trip voice: no voice choice, pitch, speed or volume there.
class _PlainSpeech implements VoiceEngine {
  _PlainSpeech(this.engine);

  final SpeechEngine engine;

  @override
  Future<List<PhoneVoice>> voices(String locale) async => const [];

  @override
  Future<void> say(VoiceLine line) => engine.speak(line.text, line.locale);

  @override
  Future<void> stop() async {}
}

/// The trip voice's engine: [ChatSpeech.engine] (the phone's voice).
VoiceEngine defaultVoiceEngine() => _ChatSpeechVoice();

/// Follows [ChatSpeech.engine] at each call, so a fake put there is used.
class _ChatSpeechVoice implements VoiceEngine {
  VoiceEngine get _engine {
    return switch (ChatSpeech.engine) {
      final VoiceEngine voice => voice,
      final plain => _PlainSpeech(plain),
    };
  }

  @override
  Future<List<PhoneVoice>> voices(String locale) => _engine.voices(locale);

  @override
  Future<void> say(VoiceLine line) => _engine.say(line);

  @override
  Future<void> stop() => _engine.stop();
}

abstract final class ChatSpeech {
  static SpeechEngine engine = FlutterTtsEngine();

  static String locale(String language) => voiceLocale(language);
}

/// Reads [text] aloud in [language] (sv / fr / en) with the trip voice
/// (SOUND-VOICE: the chosen Movera voice, at the General volume, never
/// during a call). True when handed to the phone's voice; a phone without
/// one stays quiet.
bool deviceSpeak(String text, String language) {
  try {
    return TripVoice.speak(text, kind: VoiceKind.message, language: language);
  } catch (e) {
    debugPrint('chat speech: $e');
    return false;
  }
}
