import 'package:flutter/foundation.dart';

/// One of the phone's own text-to-speech voices (flutter_tts `getVoices`,
/// the browser's `speechSynthesis.getVoices()`).
@immutable
class PhoneVoice {
  const PhoneVoice({required this.name, required this.locale});

  final String name;
  final String locale;

  @override
  bool operator ==(Object other) =>
      other is PhoneVoice && other.name == name && other.locale == locale;

  @override
  int get hashCode => Object.hash(name, locale);

  @override
  String toString() => '$locale/$name';
}

/// What the trip voice hands to the phone for one sentence. [pitch] 1 is
/// normal (0.5-2); [rate] 0.5 is the normal speed (flutter_tts' scale,
/// 0-1); [volume] 0-1 inside the phone's own volume.
@immutable
class VoiceLine {
  const VoiceLine({
    required this.text,
    required this.locale,
    this.voice,
    this.pitch = 1,
    this.rate = .5,
    this.volume = 1,
  });

  final String text;
  final String locale;

  /// Null: the phone's default voice for [locale].
  final PhoneVoice? voice;
  final double pitch;
  final double rate;
  final double volume;
}

/// The phone's (or browser's) voice, behind the trip voice. Tests put a
/// fake in `TripVoice.debugEngine`.
abstract class VoiceEngine {
  /// The phone's voices for [locale]'s language (may be empty).
  Future<List<PhoneVoice>> voices(String locale);

  /// Says [line] and completes when it was said (or could not be).
  Future<void> say(VoiceLine line);

  /// Stops what is being said now.
  Future<void> stop();
}

/// The app language (sv / fr / en) as a speech locale.
String voiceLocale(String language) => switch (language) {
  'sv' => 'sv-SE',
  'fr' => 'fr-FR',
  _ => 'en-GB',
};
