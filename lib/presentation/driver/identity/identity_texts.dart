import 'package:movera/core/content/driver_app_texts.dart';

/// Job 33: the texts of the identity check in en / fr / sv, kept in its own
/// deferred part (web budget), like the sign-up's. The story, the scan and
/// the two end screens are the owner's approved words (2026-12-22); the ones
/// from [camera] on are new and wait for a yes.
const Map<String, Map<String, String>> identityTextTable = {
  'story1': {
    'en': 'Verify your identity',
    'fr': 'Vérifiez votre identité',
    'sv': 'Bekräfta din identitet',
  },
  'story1Text': {
    'en': 'A short face scan before you can drive.',
    'fr': 'Un court scan du visage avant de pouvoir conduire.',
    'sv': 'En kort ansiktsskanning innan du kan köra.',
  },
  'story2': {'en': 'Get ready', 'fr': 'Préparez-vous', 'sv': 'Gör dig redo'},
  'story2Text': {
    'en': 'Good light, no sunglasses or cap.',
    'fr': 'Bonne lumière, sans lunettes de soleil ni casquette.',
    'sv': 'Bra ljus, inga solglasögon och ingen keps.',
  },
  'story3': {
    'en': 'Turn your head',
    'fr': 'Tournez la tête',
    'sv': 'Vrid huvudet',
  },
  'story3Text': {
    'en': 'Follow the arrow until the ring is green.',
    'fr': "Suivez la flèche jusqu'à ce que l'anneau soit vert.",
    'sv': 'Följ pilen tills ringen är grön.',
  },
  'story4': {
    'en': 'We check it',
    'fr': 'Nous vérifions',
    'sv': 'Vi kontrollerar',
  },
  'story4Text': {
    'en':
        'We compare it with your ID and your profile photo, and let you know.',
    'fr':
        "Nous comparons avec votre pièce d'identité et votre photo de profil, puis nous vous informons.",
    'sv': 'Vi jämför med din legitimation och din profilbild och hör av oss.',
  },
  'start': {'en': 'Start', 'fr': 'Commencer', 'sv': 'Starta'},
  'support': {
    'en': 'Contact support',
    'fr': 'Contacter le support',
    'sv': 'Kontakta support',
  },
  'next': {'en': 'Next', 'fr': 'Suivant', 'sv': 'Nästa'},
  'done': {'en': 'Done', 'fr': 'Terminé', 'sv': 'Klar'},
  'scan': {
    'en': 'Turn your head slowly',
    'fr': 'Tournez la tête lentement',
    'sv': 'Vrid huvudet långsamt',
  },
  'scanDone': {'en': 'All done', 'fr': "C'est fait", 'sv': 'Klart'},
  'scanDoneText': {
    'en': 'Tap Next.',
    'fr': 'Touchez Suivant.',
    'sv': 'Tryck på Nästa.',
  },
  // Screen reader only: the screen shows an arrow.
  'right': {
    'en': 'Turn your head right',
    'fr': 'Tournez la tête à droite',
    'sv': 'Vrid huvudet åt höger',
  },
  'left': {
    'en': 'Turn your head left',
    'fr': 'Tournez la tête à gauche',
    'sv': 'Vrid huvudet åt vänster',
  },
  'up': {
    'en': 'Turn your head up',
    'fr': 'Tournez la tête vers le haut',
    'sv': 'Vrid huvudet uppåt',
  },
  'down': {
    'en': 'Turn your head down',
    'fr': 'Tournez la tête vers le bas',
    'sv': 'Vrid huvudet nedåt',
  },
  'ready': {
    'en': 'Your virtual session is done',
    'fr': 'Votre session en ligne est terminée',
    'sv': 'Din digitala session är klar',
  },
  'readyText': {
    'en':
        'Thank you. We compare your scan with your ID and profile photo, and let you know when it is approved.',
    'fr':
        "Merci. Nous comparons votre scan avec votre pièce d'identité et votre photo de profil, et nous vous informons dès qu'il est validé.",
    'sv':
        'Tack. Vi jämför din skanning med din legitimation och profilbild och meddelar dig när den är godkänd.',
  },
  'sentToSupport': {
    'en': 'We will check it for you',
    'fr': 'Nous allons vérifier pour vous',
    'sv': 'Vi kontrollerar det åt dig',
  },
  'sentToSupportText': {
    'en': 'Support looks at your scan and sends you a message.',
    'fr': 'Le support regarde votre scan et vous envoie un message.',
    'sv': 'Supporten tittar på din skanning och skickar ett meddelande.',
  },
  // NEW, not approved yet: when the scan cannot go on.
  'camera': {
    'en': 'Allow the camera',
    'fr': "Autorisez l'appareil photo",
    'sv': 'Tillåt kameran',
  },
  'cameraText': {
    'en':
        'Turn on the camera for Movera in your phone settings, then try again.',
    'fr':
        "Activez l'appareil photo pour Movera dans les réglages du téléphone, puis réessayez.",
    'sv':
        'Slå på kameran för Movera i telefonens inställningar och försök igen.',
  },
  'noCamera': {
    'en': 'The camera cannot be used here',
    'fr': "L'appareil photo n'est pas utilisable ici",
    'sv': 'Kameran kan inte användas här',
  },
  'noCameraText': {
    'en': 'Contact support, and we will help you.',
    'fr': 'Contactez le support, nous vous aiderons.',
    'sv': 'Kontakta support så hjälper vi dig.',
  },
  'network': {
    'en': 'No connection',
    'fr': 'Pas de connexion',
    'sv': 'Ingen anslutning',
  },
  'networkText': {
    'en': 'Check your internet connection, then try again.',
    'fr': 'Vérifiez votre connexion internet, puis réessayez.',
    'sv': 'Kontrollera internetanslutningen och försök igen.',
  },
  'time': {
    'en': 'The time ran out',
    'fr': 'Le temps est écoulé',
    'sv': 'Tiden gick ut',
  },
  'timeText': {
    'en': 'No problem. Start again when you are ready.',
    'fr': 'Pas de souci. Recommencez quand vous êtes prêt.',
    'sv': 'Det gör inget. Börja om när du är redo.',
  },
  'stopped': {
    'en': 'The scan was stopped',
    'fr': 'Le scan a été interrompu',
    'sv': 'Skanningen avbröts',
  },
  'stoppedText': {
    'en': 'Keep Movera open during the scan. Start again when you are ready.',
    'fr':
        'Gardez Movera ouvert pendant le scan. Recommencez quand vous êtes prêt.',
    'sv': 'Ha Movera öppen under skanningen. Börja om när du är redo.',
  },
  'retry': {
    'en': "Let's try once more",
    'fr': 'Essayons encore une fois',
    'sv': 'Vi försöker en gång till',
  },
  'tooMany': {
    'en': 'Try again tomorrow',
    'fr': 'Réessayez demain',
    'sv': 'Försök igen i morgon',
  },
  'tooManyText': {
    'en': 'You have started the scan many times today. Support can help you.',
    'fr':
        "Vous avez lancé le scan de nombreuses fois aujourd'hui. Le support peut vous aider.",
    'sv':
        'Du har startat skanningen många gånger i dag. Supporten kan hjälpa dig.',
  },
  'problem': {
    'en': 'Something went wrong',
    'fr': 'Un problème est survenu',
    'sv': 'Något gick fel',
  },
  'problemText': {
    'en': 'Try again in a moment.',
    'fr': 'Réessayez dans un instant.',
    'sv': 'Försök igen om en stund.',
  },
  'tryAgain': {'en': 'Try again', 'fr': 'Réessayer', 'sv': 'Försök igen'},
  'settings': {
    'en': 'Open Settings',
    'fr': 'Ouvrir les réglages',
    'sv': 'Öppna inställningar',
  },
};

/// The text [key] in the app's language.
String it(String key) {
  final row = identityTextTable[key];
  return row?[DriverAppTexts.language] ?? row?['en'] ?? key;
}

/// The sentence under the title [key].
String itText(String key) => it('${key}Text');
