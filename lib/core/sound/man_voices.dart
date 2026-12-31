import 'package:movera/core/sound/voice_engine.dart';

/// Owner ~18:52 UTC 30 Dec (Rules decisions line 44) and ~19:05 UTC
/// (line 47): the trip voice is ONE man voice. Which of the phone's voices
/// is a man's:
/// 1. the phone says so (iOS 13+: AVSpeechSynthesisVoice.gender, which
///    flutter_tts gives as `gender`);
/// 2. else its name is one of these known man voices.
///
/// Where each name comes from:
/// - iOS / macOS (Settings › Accessibility › Spoken Content › Voices,
///   also the names Safari shows): sv-SE Oskar; fr-FR Thomas, Nicolas;
///   en-GB Daniel, Arthur, Oliver; the Eloquence voices in every language:
///   Eddy, Reed, Rocko, Grandpa (fr "Grand-père", sv "Morfar").
/// - Android, Google Speech Services (voice names
///   "locale-x-code-local" / "-network"; the voice samples in Android
///   Settings › Text-to-speech): sv-SE dmc; fr-FR frb, frd; en-GB gbb,
///   gbd, rjs. TO CHECK on a phone (TestFlight / internal test): Google
///   does not publish the genders.
/// - Web, Microsoft Edge / Windows voices: sv-SE Mattias; fr-FR Henri,
///   Paul; en-GB George, Ryan, Thomas; Chrome "Google UK English Male".
const Map<String, List<String>> manVoiceNames = {
  'sv': ['oskar', 'morfar', 'mattias', 'x-dmc'],
  'fr': ['thomas', 'nicolas', 'grand-père', 'henri', 'paul', 'x-frb', 'x-frd'],
  'en': [
    'daniel',
    'arthur',
    'oliver',
    'grandpa',
    'george',
    'ryan',
    'thomas',
    'english male',
    'x-gbb',
    'x-gbd',
    'x-rjs',
  ],
  // The Eloquence voices carry the same names in every language.
  '*': ['eddy', 'reed', 'rocko'],
};

/// [voice] is a man's voice for [language] (sv / fr / en).
bool isManVoice(PhoneVoice voice, String language) {
  final gender = voice.gender?.toLowerCase();
  if (gender == 'male') return true;
  if (gender == 'female') return false;
  final name = voice.name.toLowerCase();
  for (final known in [...?manVoiceNames[language], ...manVoiceNames['*']!]) {
    if (name.contains(known)) return true;
  }
  return false;
}

/// The best quality first: premium, enhanced / very high, high, the rest.
int voiceQualityRank(PhoneVoice voice) =>
    switch (voice.quality?.toLowerCase()) {
      'premium' => 0,
      'enhanced' || 'very high' || 'very_high' => 1,
      'high' => 2,
      _ => 3,
    };

/// The best man voice among [voices] for [locale] (e.g. sv-SE): the exact
/// locale first, then the best quality, then a voice on the phone (not
/// the network), then name order. Null: no man voice for that language.
PhoneVoice? bestManVoice(List<PhoneVoice> voices, String locale) {
  String norm(String l) => l.replaceAll('_', '-').toLowerCase();
  final language = norm(locale).split('-').first;
  final men = [
    for (final v in voices)
      if (norm(v.locale).split('-').first == language &&
          isManVoice(v, language))
        v,
  ];
  if (men.isEmpty) return null;
  int exact(PhoneVoice v) => norm(v.locale) == norm(locale) ? 0 : 1;
  int network(PhoneVoice v) => v.name.contains('network') ? 1 : 0;
  men.sort((a, b) {
    for (final c in [
      exact(a) - exact(b),
      voiceQualityRank(a) - voiceQualityRank(b),
      network(a) - network(b),
    ]) {
      if (c != 0) return c;
    }
    return a.name.compareTo(b.name);
  });
  return men.first;
}
