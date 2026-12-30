import 'dart:async';
import 'dart:js_interop';

import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/core/sound/voice_engine.dart';
import 'package:web/web.dart' as web;

/// The web build: the browser's own voice (`speechSynthesis`) in the
/// app language, through the trip voice (SOUND-VOICE: the chosen Movera
/// voice, volume, never during a call). False when the browser has none.
bool deviceSpeak(String text, String language) {
  try {
    return TripVoice.speak(text, kind: VoiceKind.message, language: language);
  } catch (_) {
    return false;
  }
}

/// The trip voice's engine on the web.
VoiceEngine defaultVoiceEngine() => _BrowserVoice();

/// `speechSynthesis`: the browser's voices, pitch (1 normal), rate (1
/// normal: the trip voice's 0.5 doubled) and volume.
class _BrowserVoice implements VoiceEngine {
  @override
  Future<List<PhoneVoice>> voices(String locale) async {
    final all = web.window.speechSynthesis.getVoices().toDart;
    return [for (final v in all) PhoneVoice(name: v.name, locale: v.lang)];
  }

  @override
  Future<void> say(VoiceLine line) {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    final utterance = web.SpeechSynthesisUtterance(line.text)
      ..lang = line.locale
      ..pitch = line.pitch.clamp(0, 2)
      ..rate = (line.rate * 2).clamp(.1, 10)
      ..volume = line.volume.clamp(0, 1)
      ..onend = ((web.Event _) => finish()).toJS
      ..onerror = ((web.Event _) => finish()).toJS;
    final wanted = line.voice;
    if (wanted != null) {
      for (final v in web.window.speechSynthesis.getVoices().toDart) {
        if (v.name == wanted.name && v.lang == wanted.locale) {
          utterance.voice = v;
          break;
        }
      }
    }
    web.window.speechSynthesis.speak(utterance);
    // A browser that never says "end" must not stop the line for good.
    return done.future.timeout(
      Duration(seconds: 4 + line.text.length ~/ 8),
      onTimeout: () {},
    );
  }

  @override
  Future<void> stop() async => web.window.speechSynthesis.cancel();
}
