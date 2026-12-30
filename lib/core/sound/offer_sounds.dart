/// SOUND-VOICE offer sound picker (owner GO ~19:30 UTC 30 Dec on mockups
/// 6 + 7): the 11 new-offer sounds the driver picks from, in this order;
/// `movera` (today's sound, made louder) is the start value
/// (`driverSound.offerSoundStart`). Files: Rules f448663b,
/// plan/reports/sound-voice-2026-12-30/offer-sounds-final/.
abstract final class OfferSounds {
  static const String movera = 'movera';

  static const List<String> ids = <String>[
    movera,
    'sonar',
    'echo',
    'hop',
    'twin',
    'ladder',
    'blip',
    'signal',
    'glide',
    'knock',
    'wave',
  ];

  static bool isKnown(Object? id) => id is String && ids.contains(id);

  /// The name on screen: the same in fr / sv / en (owner ~19:30 UTC).
  static String name(String id) =>
      isKnown(id) ? id[0].toUpperCase() + id.substring(1) : name(movera);

  /// The in-app loop's file (assets/). Movera keeps its old name
  /// (radar_offer.mp3, now the louder one); an unknown id is Movera.
  static String asset(String id) => id == movera || !isKnown(id)
      ? 'sounds/radar_offer.mp3'
      : 'sounds/movera_offer_$id.mp3';

  /// The Android channel a pushed offer rings on with this sound
  /// (MainActivity.kt); Movera stays `movera_offers`.
  static String androidChannel(String id) =>
      id == movera || !isKnown(id) ? 'movera_offers' : 'movera_offers_$id';

  /// The iOS push sound file (ios/Runner, in the app bundle).
  static String iosSound(String id) => id == movera || !isKnown(id)
      ? 'movera_offer.caf'
      : 'movera_offer_$id.caf';
}
