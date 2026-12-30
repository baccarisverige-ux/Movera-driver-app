// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get wallet => 'Portefeuille';

  @override
  String get yourDriverStatusIsCurrentlySuspended =>
      'Votre statut de chauffeur est suspendu : vous ne pouvez pas accepter de nouvelles demandes ni démarrer le Radar.';

  @override
  String get contactSupport => 'Contacter l’assistance';

  @override
  String get rating => 'Note';

  @override
  String get yourDriverHasArrivedAtPickup =>
      'Votre chauffeur est arrivé au point de prise en charge.';

  @override
  String get yourCurrentTripContinuesNextTrip =>
      'Votre course actuelle continue. La prochaine course est proposée à un autre chauffeur.';

  @override
  String get yourAnswerIsSavedToThis =>
      'Votre réponse est enregistrée dans cette course.';

  @override
  String get yourAnswersAreSavedToThis =>
      'Vos réponses sont enregistrées dans cette course.';

  @override
  String get yourDialerOpensWith112Movera =>
      'Le clavier d’appel s’ouvre avec le 112. Movera n’appelle jamais à votre place.';

  @override
  String get yourCurrentTripContinues => 'Votre course actuelle continue.';

  @override
  String get yourFare => 'Votre gain prévu';

  @override
  String get yourTrip => 'Votre course';

  @override
  String get contactRider => 'Contacter le passager';

  @override
  String get yourCurrentTripContinuesReasonRequired =>
      'Votre course actuelle continue · motif requis';

  @override
  String get ratingNotSentDemo => 'Note non envoyée (démo)';

  @override
  String get yourEarnings => 'Vos gains';

  @override
  String get yourMoveraActivity => 'Votre activité Movera';

  @override
  String get profile => 'Profil';

  @override
  String get emergencyContactsLimit =>
      'Vous avez atteint la limite de contacts d\'urgence.';

  @override
  String get contactCouldNotBeSavedRetry =>
      'Impossible d’enregistrer le contact. Réessayez.';

  @override
  String get payoutDateIsNotAvailable => 'Date de versement indisponible';

  @override
  String get payoutAccount => 'Compte de versement';

  @override
  String ratingRiderTripsTrips(Object rating, Object riderTrips) {
    return '$rating · $riderTrips courses';
  }

  @override
  String get prefStandardEveryday => 'Standard • Course du quotidien';

  @override
  String get prefExtraComfort => 'Confort supplémentaire • Douillet';

  @override
  String get prefLuxuryPremium => 'Luxe • Service premium';

  @override
  String get prefFasterPickup => 'Prise en charge plus rapide • Priorité';

  @override
  String get prefSixSeat => '6 places • Spacieux';

  @override
  String get prefLowEmissions => 'Faibles émissions • Éco';

  @override
  String get prefPetFriendly => 'Animaux acceptés • Caisse OK';

  @override
  String get prefChildSeat => 'Siège enfant • Sûr pour les enfants';

  @override
  String prefCategoriesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count catégories enregistrées',
      one: '$count catégorie enregistrée',
    );
    return '$_temp0';
  }

  @override
  String prefActiveOfTotal(int active, int total) {
    return '$active sur $total actives';
  }

  @override
  String get prefRideTypes => 'Types de course';

  @override
  String get prefChooseRideOptions => 'Choisissez vos options de course';

  @override
  String get prefSelectRideTypes =>
      'Sélectionnez les types de course que vous souhaitez recevoir';

  @override
  String get prefMoveraSetsFromCar =>
      'Movera les définit d’après votre véhicule. Désactivez ceux que vous ne voulez pas.';

  @override
  String get prefAutoSaveFailed => 'Pas enregistré, réessayez';

  @override
  String get prefSave => 'Enregistrer les préférences';

  @override
  String get anaPreview => 'Aperçu des statistiques';

  @override
  String get anaSample3Rides => 'Exemple : 3 courses terminées';

  @override
  String get anaSampleLastTrip => 'Dernière course (exemple)';

  @override
  String get anaSamplePerformance => 'Performances (exemple)';

  @override
  String get anaCancel => 'Annuler';

  @override
  String get anaSamePeriodHome => 'Même période que sur l’accueil';

  @override
  String anaSampleAcceptance(String rate) {
    return 'Exemple · $rate des offres acceptées';
  }

  @override
  String anaSampleCancellation(String rate) {
    return 'Exemple · $rate des courses acceptées';
  }

  @override
  String get anaSampleStrongestArea => 'Zone la plus active (exemple)';

  @override
  String get bankAddHolderName => 'Ajoutez le nom du titulaire du compte.';

  @override
  String get bankCheckIban =>
      'Vérifiez le format de l’IBAN et sa clé avec votre relevé bancaire.';

  @override
  String get bankBicFormat =>
      'Le BIC / SWIFT comporte 8 ou 11 lettres et chiffres.';

  @override
  String get bankCheckClearing =>
      'Vérifiez le numéro de clearing : 4 chiffres, ou 5 commençant par 8 pour Swedbank.';

  @override
  String get bankAccountDigits =>
      'Le numéro de compte comporte 6 à 10 chiffres.';

  @override
  String get bankPreviewNotSaved =>
      'Aperçu uniquement — compte non enregistré.';

  @override
  String get bankAccount => 'Compte bancaire';

  @override
  String get bankHolder => 'Titulaire';

  @override
  String get bank => 'Banque';

  @override
  String get bankUseIban =>
      'Utilisez l’IBAN de votre relevé bancaire. Les IBAN étrangers affichent un code pays ; aucune connexion bancaire n’est vérifiée.';

  @override
  String get bankFoundFromClearing =>
      'La banque est déduite du numéro de clearing.';

  @override
  String get bankDemoNotSaved =>
      'Démo : compte non enregistré ni envoyé à une banque';

  @override
  String get bankPreviewAccountDetails => 'Aperçu des coordonnées bancaires';

  @override
  String get bankLocalPreviewOnly =>
      'Aperçu local uniquement. Aucune banque n’est connectée, rien n’est vérifié et aucun versement n’est prévu.';

  @override
  String get bankCheckInPreview =>
      'Vous pouvez vérifier des coordonnées dans le formulaire d’aperçu. Elles sont effacées quand vous le quittez ; aucun compte de versement n’est connecté.';

  @override
  String ratingAndRides(String rating, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courses',
      one: '$count course',
    );
    return '$rating ★ · $_temp0';
  }

  @override
  String get anaSampleTripRoute => 'Gare centrale → Södermalm';

  @override
  String get bankAccountSection => 'COMPTE BANCAIRE';

  @override
  String get acctDetailsIntro =>
      'Movera les vérifie avant que vous puissiez conduire. À remplir une seule fois.';

  @override
  String get acctFirstName => 'Prénom';

  @override
  String get acctLastName => 'Nom';

  @override
  String get acctDateOfBirth => 'Date de naissance';

  @override
  String get acctPickDate => 'Choisir une date';

  @override
  String get acctEmail => 'Adresse e-mail';

  @override
  String get acctCountry => 'Pays';

  @override
  String get acctCity => 'Ville';

  @override
  String get acctChooseCity => 'Choisissez votre ville';

  @override
  String get acctLanguage => 'Langue';

  @override
  String get acctAccountType => 'Type de compte';

  @override
  String get acctComingSoon => 'Bientôt';

  @override
  String get acctCountrySweden => 'Suède';

  @override
  String get acctCountryFrance => 'France';

  @override
  String get acctCountryTunisia => 'Tunisie';

  @override
  String get acctTypeDriverTitle => 'Chauffeur';

  @override
  String get acctTypeDriverBody => 'Je conduis pour une flotte';

  @override
  String get acctTypeFleetTitle => 'Flotte';

  @override
  String get acctTypeFleetBody =>
      'Je dirige une société avec des voitures et des chauffeurs';

  @override
  String get acctCompanyName => 'Nom de la société';

  @override
  String get acctOrgNumberSe => 'Numéro d’organisation';

  @override
  String get acctOrgNumberFr => 'SIREN';

  @override
  String get acctCompanyAddress => 'Adresse de la société';

  @override
  String get acctJoinNow => 'Rejoindre votre flotte maintenant';

  @override
  String get acctJoinNowBody =>
      'Le responsable de votre flotte vous transmet un code Movera. Vous pourrez aussi le faire plus tard depuis Profil › Ma flotte.';

  @override
  String get acctFleetCode => 'Code de la flotte';

  @override
  String get acctOwnerName => 'Nom complet du responsable';

  @override
  String get acctOwnerEmail => 'E-mail du responsable';

  @override
  String get acctRequired => 'Obligatoire';

  @override
  String acctUnderAge(int age) {
    return 'Vous devez avoir au moins $age ans pour conduire avec Movera.';
  }

  @override
  String get acctInvalidDate => 'Saisissez une date valide.';

  @override
  String get acctInvalidEmail => 'Saisissez un e-mail valide.';

  @override
  String get acctCountryNotOpen =>
      'Movera n’est pas encore ouvert dans ce pays.';

  @override
  String get acctInvalidCity => 'Choisissez une ville de votre pays.';

  @override
  String get acctTermsRequired => 'Acceptez les conditions pour continuer.';

  @override
  String get acctCompanyRequired =>
      'Renseignez les informations de votre société.';

  @override
  String get acctDetailsLocked =>
      'Vos informations sont déjà approuvées. Contactez l’assistance pour les modifier.';

  @override
  String get acctCouldNotSend =>
      'Impossible d’envoyer vos informations. Réessayez.';

  @override
  String get acctTooManyTriesHour =>
      'Trop de tentatives. Patientez environ une heure et réessayez.';

  @override
  String get acctChangedReload =>
      'Votre compte a changé entre-temps. Actualisez et réessayez.';

  @override
  String get acctCouldNotLoad => 'Impossible de charger votre compte.';

  @override
  String get acctTryAgain => 'Une erreur s’est produite. Réessayez.';

  @override
  String get acctDetailsHead => 'Vos ';

  @override
  String get acctDetailsAccent => 'informations';

  @override
  String get acctDetailsEditIntro =>
      'Movera vérifie votre compte. Vous pouvez encore modifier ces informations jusqu’à l’approbation.';

  @override
  String get acctPhone => 'Numéro de téléphone';

  @override
  String get acctTapToChange => 'Touchez pour modifier';

  @override
  String get acctChooseCountry => 'Choisissez votre pays';

  @override
  String get acctChooseCountryBody => 'Là où vous conduirez.';

  @override
  String get acctChooseLanguage => 'Choisissez votre langue';

  @override
  String get acctChooseLanguageBody =>
      'La langue de l’application. Vous pourrez la changer plus tard.';

  @override
  String get acctCityStockholmHint => 'Stockholm, Södertälje et tout le comté';

  @override
  String get acctCityParisHint => 'Paris et l’Île-de-France';

  @override
  String acctFromProvider(String provider) {
    return 'via $provider';
  }

  @override
  String get acctOrgNumberSeRule =>
      'Saisissez les 10 chiffres du numéro d’organisation.';

  @override
  String get acctOrgNumberFrRule =>
      'Saisissez un SIREN (9 chiffres) ou un SIRET (14 chiffres).';

  @override
  String get acctCompanyAddressHint => 'Rue, code postal, ville';

  @override
  String get acctOwnerEmailHint => 'nom@entreprise.fr';

  @override
  String get acctJoinNowShort =>
      'Le responsable de votre flotte vous transmet un code Movera.';

  @override
  String get acctLeaveSignUpQ => 'Quitter l’inscription ?';

  @override
  String get acctLeaveSignUpBody =>
      'Vous serez déconnecté et reviendrez à la première étape. Ce que vous avez saisi reste sur ce téléphone jusqu’à votre prochaine connexion.';

  @override
  String get acctSaveDetails => 'Enregistrer';

  @override
  String get ratingTagOnTime => 'À l\'heure';

  @override
  String get ratingTagPolite => 'Poli';

  @override
  String get ratingTagClearPickup => 'Prise en charge facile à trouver';

  @override
  String get ratingCommentOptional => 'Commentaire (facultatif)';

  @override
  String get ratingCouldNotSend => 'La note n\'a pas pu être envoyée.';

  @override
  String get anaYourPerformance => 'Vos performances · 30 derniers jours';

  @override
  String anaAcceptanceDetail(String rate) {
    return '$rate des offres acceptées';
  }

  @override
  String anaCancellationDetail(String rate) {
    return '$rate des courses acceptées';
  }

  @override
  String get anaNotEnoughData => 'Pas encore assez de données';

  @override
  String get walletThisWeek => 'Cette semaine';

  @override
  String get walletLiveBalanceNote => 'Gagné cette semaine, selon Movera.';

  @override
  String get walletLiveNoPayouts => 'Aucun versement pour l’instant.';

  @override
  String get walletLiveUnavailable =>
      'Impossible de charger vos gains. Réessayez plus tard.';

  @override
  String get walletPayoutPaid => 'Versé';

  @override
  String get walletPayoutPending => 'En attente';

  @override
  String get walletSeeMorePayouts => 'Voir plus de versements';

  @override
  String get walletPayoutWeekTitle => 'Versement';

  @override
  String get walletPayoutDriverGets => 'Le chauffeur reçoit';

  @override
  String get walletPayoutMoveraGets => 'Movera reçoit';

  @override
  String walletNextPayout(String when) {
    return 'Prochain versement : $when';
  }

  @override
  String get contactChangePhone => 'Changer de numéro de téléphone';

  @override
  String get contactChangeEmail => 'Changer d’e-mail';

  @override
  String get contactNewPhone => 'Nouveau numéro de téléphone';

  @override
  String get contactNewEmail => 'Nouvel e-mail';

  @override
  String get contactSendCode => 'Envoyer le code';

  @override
  String get contactCodeSentPhone =>
      'Nous avons envoyé un code au nouveau numéro.';

  @override
  String get contactCodeSentEmail => 'Nous envoyons un code au nouvel e-mail.';

  @override
  String get contactCode => 'Code';

  @override
  String get contactSave => 'Enregistrer';

  @override
  String get contactPhoneSaved => 'Numéro de téléphone modifié';

  @override
  String get contactEmailSaved => 'E-mail modifié';

  @override
  String get contactPhoneTaken =>
      'Ce numéro est déjà utilisé par un autre compte';

  @override
  String get contactEmailTaken =>
      'Cet e-mail est déjà utilisé par un autre compte';

  @override
  String get contactChangeFailed => 'Impossible de le modifier. Réessayez.';

  @override
  String get contactReauthRequired =>
      'Reconnectez-vous d\'abord, puis modifiez votre numéro/e-mail';

  @override
  String get contactChangeTooMany =>
      'Trop de modifications — réessayez dans une heure';

  @override
  String get contactVerifyEmail => 'Vérifier l’e-mail';

  @override
  String contactCodeSentTo(String email) {
    return 'Nous avons envoyé un code à $email.';
  }

  @override
  String get contactCodeNotSentYet =>
      'Les codes par e-mail ne peuvent pas encore être envoyés. Réessayez plus tard.';

  @override
  String get contactEmailVerifiedDone => 'E-mail vérifié';

  @override
  String get menuNewDriver => 'Nouveau chauffeur';

  @override
  String get acctClosedSignIn =>
      'Ce compte est fermé et en cours de suppression. Il ne permet plus de se connecter.';

  @override
  String get airportQueueTitle => 'File de l\'aéroport';

  @override
  String airportQueuePlace(Object place) {
    return 'Vous êtes numéro $place dans la file';
  }

  @override
  String airportQueueAheadWaiting(Object ahead, Object minutes) {
    return '$ahead chauffeurs devant vous · attente $minutes min';
  }

  @override
  String get airportQueueHow =>
      'Les courses de l\'aéroport vont d\'abord au premier chauffeur de la file. Restez dans la zone d\'attente pour garder votre place.';

  @override
  String get airportQueueLeft => 'Vous avez quitté la file de l\'aéroport';

  @override
  String tipAirportQueuePlace(Object place) {
    return 'File de l\'aéroport : vous êtes numéro $place';
  }

  @override
  String get minVersionTitle => 'Mettez à jour Movera pour continuer';

  @override
  String get minVersionBody =>
      'Cette version de l\'application est trop ancienne. Installez la dernière version depuis le store pour continuer à utiliser Movera.';

  @override
  String get minVersionTooOld =>
      'Cette version de l\'application est trop ancienne';

  @override
  String get minVersionUpdate => 'Mettre à jour';

  @override
  String get appearanceAuto => 'Auto';

  @override
  String get appearanceLight => 'Clair';

  @override
  String get appearanceDark => 'Sombre';

  @override
  String get phoneVibratesWhenRequestArrives =>
      'Le téléphone vibre à l’arrivée d’une demande.';

  @override
  String get phone => 'Téléphone';

  @override
  String get phoneVerification => 'Vérification du téléphone';

  @override
  String get signInUnavailableInPreview => 'Connexion indisponible en aperçu';

  @override
  String get signIn => 'Se connecter';

  @override
  String get signUp => 'S’inscrire';

  @override
  String get signInWithPhone => 'Se connecter avec un numéro de téléphone';

  @override
  String get phoneSignInUnavailableDemo =>
      'La connexion par téléphone n’est pas disponible dans cette démo. Aucun code n’est envoyé.';

  @override
  String get phoneNumber => 'Numéro de téléphone';

  @override
  String get phoneSignInNeedsService =>
      'La connexion par téléphone nécessite le service de compte.';

  @override
  String get signInOr => 'ou';

  @override
  String get authDriverWord => 'Chauffeur';

  @override
  String get authBrandTagline => 'Vers une nouvelle ère.';

  @override
  String get authEnterPhone => 'Saisissez votre numéro de téléphone';

  @override
  String get authTextFourDigitCode =>
      'Nous vous enverrons un code à 6 chiffres par SMS.';

  @override
  String get authInvalidMobileNumber => 'Saisissez un numéro de mobile valide.';

  @override
  String get authConsentLabel =>
      'J’accepte les conditions et la politique de confidentialité';

  @override
  String get authConsentPrefix => 'En continuant, vous acceptez les ';

  @override
  String get authConsentTerms => 'conditions';

  @override
  String get authAnd => ' et la ';

  @override
  String get authConsentPrivacy => 'politique de confidentialité';

  @override
  String get authConsentTickFirst =>
      'Cochez la case pour accepter avant de continuer.';

  @override
  String get authContinue => 'Continuer';

  @override
  String authStepOf(Object step, Object total) {
    return 'Étape $step sur $total';
  }

  @override
  String get authChangeLanguage => 'Changer de langue';

  @override
  String get authChooseCountry => 'Choisissez votre pays';

  @override
  String get authSearchCountry => 'Rechercher un pays ou un indicatif';

  @override
  String get authNoCountryFound =>
      'Aucun pays ne correspond à votre recherche.';

  @override
  String authPhoneCountryCode(Object country, Object dial) {
    return 'Indicatif : $country, $dial';
  }

  @override
  String get authChangeCountryCode => 'Changer de pays';

  @override
  String get authEnterYourCodeHead => 'Saisissez votre ';

  @override
  String get authEnterYourCodeAccent => 'code';

  @override
  String get authCodeSentToPhone =>
      'Nous avons envoyé un code sur votre téléphone.';

  @override
  String get authSentTo => 'Envoyé au ';

  @override
  String get authNewCodeSent => 'Nouveau code envoyé.';

  @override
  String get authReenterPhone =>
      'Revenez en arrière et saisissez à nouveau votre numéro.';

  @override
  String get authRequestNewCode =>
      'Revenez à l’écran précédent pour demander un nouveau code.';

  @override
  String get authNeverAskCode =>
      'Movera ne vous appellera ni ne vous écrira jamais pour vous demander ce code.';

  @override
  String get authVerify => 'Vérifier';

  @override
  String get authResendCodeIn => 'Renvoyer le code dans ';

  @override
  String get authResendCode => 'Renvoyer le code';

  @override
  String get authErrOffline =>
      'Pas de connexion. Vérifiez votre accès à Internet et réessayez.';

  @override
  String get authErrTooManyWait =>
      'Trop de tentatives. Patientez un instant et réessayez.';

  @override
  String authErrTooManyIn(Object wait) {
    return 'Trop de tentatives. Réessayez dans $wait.';
  }

  @override
  String authRetrySeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count secondes',
      one: '1 seconde',
    );
    return '$_temp0';
  }

  @override
  String get authErrServer =>
      'Movera rencontre un problème en ce moment. Réessayez dans un instant.';

  @override
  String get authErrWrongCode =>
      'Ce code n’est pas correct. Vérifiez-le et réessayez.';

  @override
  String get authCodeExpired =>
      'Ce code a expiré. Touchez « Renvoyer le code » pour en recevoir un nouveau.';

  @override
  String get authErrSendCode => 'Impossible d’envoyer le code. Réessayez.';

  @override
  String get authErrSmsNotSent =>
      'Nous n’avons pas pu envoyer le SMS. Vérifiez le numéro et réessayez.';

  @override
  String get authErrSmsDailyLimit =>
      'Nous ne pouvons plus envoyer de codes par SMS pour le moment. Réessayez plus tard.';

  @override
  String get authErrCheckCode => 'Impossible de vérifier le code. Réessayez.';

  @override
  String get authSignInRestricted =>
      'Ce numéro ne peut pas encore se connecter. Rejoignez la liste d’attente et nous vous préviendrons.';

  @override
  String get authProviderComingSoon =>
      'La connexion avec Apple et Google arrive bientôt. Utilisez votre numéro de téléphone.';

  @override
  String get authErrProvider =>
      'Impossible de se connecter ainsi. Réessayez ou utilisez votre numéro de téléphone.';

  @override
  String get authLinkExpired =>
      'Cette connexion a pris trop de temps. Recommencez avec Apple ou Google, ou utilisez votre numéro.';

  @override
  String authContinueWith(String provider) {
    return 'Continuer avec $provider';
  }

  @override
  String get authOr => 'ou';

  @override
  String authProviderPhoneOnce(String provider) {
    return 'Confirmez votre numéro une seule fois pour terminer la connexion avec $provider. Nous vous envoyons un code à 6 chiffres par SMS.';
  }

  @override
  String get authUsePhoneInstead => 'Me connecter uniquement avec mon numéro';

  @override
  String get authStartingServer => 'Démarrage du serveur…';

  @override
  String authErrTooManyWrongCodes(String button) {
    return 'Trop d’essais erronés – touchez $button';
  }

  @override
  String authRetryMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String get authJoinWaitlist => 'Rejoindre la liste d’attente';

  @override
  String get authWaitlistSaved =>
      'Vous êtes sur la liste d’attente. Nous vous préviendrons quand la connexion ouvrira pour votre numéro.';

  @override
  String get authNeedHelp => 'Besoin d’aide ?';

  @override
  String get authHelpComingSoon => 'Coordonnées bientôt disponibles';

  @override
  String get authHelpEmail => 'Adresse e-mail';

  @override
  String get authHelpPhone => 'Téléphone';

  @override
  String get authHelpCompany => 'Société';

  @override
  String get authHelpClose => 'Fermer';

  @override
  String get authSignedOutExpired =>
      'Vous avez été déconnecté de votre compte. Reconnectez-vous.';

  @override
  String get authSignedOutRevoked =>
      'Vous avez été déconnecté de votre compte. Reconnectez-vous.';

  @override
  String get authSignedOutDetailExpired =>
      'Vous n’avez pas utilisé l’application depuis 30 jours.';

  @override
  String get authSignedOutDetailRevoked => 'Movera a fermé votre session.';

  @override
  String authPhoneFieldLabel(String dial) {
    return 'Numéro de mobile ($dial)';
  }

  @override
  String get authCodeFieldLabel => 'Code à 4 chiffres reçu par SMS';

  @override
  String get authCodeFieldLabelSix => 'Code à 6 chiffres reçu par SMS';

  @override
  String get authSignedOutElsewhere => 'Connecté sur un autre téléphone';

  @override
  String get authSignedOutByMovera => 'Vous avez été déconnecté par Movera';

  @override
  String get authErrLockedToday =>
      'Trop de codes erronés aujourd’hui. Réessayez plus tard.';

  @override
  String bioOptInTitle(String method) {
    return 'Utiliser $method la prochaine fois ?';
  }

  @override
  String get bioOptInBody => 'Connectez-vous sans code SMS.';

  @override
  String get bioYes => 'Oui';

  @override
  String get bioNotNow => 'Pas maintenant';

  @override
  String get bioUnlockTitle => 'Déverrouiller Movera';

  @override
  String bioUnlockBody(String method) {
    return 'Connectez-vous avec $method.';
  }

  @override
  String bioUnlockButton(String method) {
    return 'Utiliser $method';
  }

  @override
  String get bioUseSms => 'Se connecter par SMS';

  @override
  String bioFailTitle(String method) {
    return '$method non reconnu';
  }

  @override
  String get bioFailBody => 'Réessayez ou utilisez le SMS.';

  @override
  String get bioRetry => 'Réessayer';

  @override
  String bioChangedBody(String method) {
    return '$method a changé sur ce téléphone. Connectez-vous une fois par SMS pour le réactiver.';
  }

  @override
  String bioRevokedBody(String method) {
    return 'La connexion avec $method est désactivée pour ce compte. Connectez-vous par SMS.';
  }

  @override
  String bioSettingRow(String method) {
    return 'Se connecter avec $method';
  }

  @override
  String get bioSystemReason => 'Se connecter à Movera';

  @override
  String get bioMethodFingerprint => 'empreinte digitale';

  @override
  String get bioMethodFaceUnlock => 'reconnaissance faciale';

  @override
  String get bioMethodBiometrics => 'biométrie';

  @override
  String get bioWelcomeBack => 'Bon retour';

  @override
  String bioQuickButton(String method) {
    return 'Se connecter avec $method';
  }

  @override
  String get bioOtherMethod => 'Autre méthode';

  @override
  String get bioChoiceBack => 'Retour';

  @override
  String get bioChoiceBodyFace =>
      'Connectez-vous à Movera plus vite et en toute sécurité, sans code SMS. Votre visage n\'est jamais enregistré chez Movera, il reste sur le téléphone.';

  @override
  String get bioChoiceBodyFinger =>
      'Connectez-vous à Movera plus vite et en toute sécurité, sans code SMS. Votre empreinte n\'est jamais enregistrée chez Movera, elle reste sur le téléphone.';

  @override
  String bioChoicePrivacyLink(String method) {
    return 'À propos de $method et de la confidentialité…';
  }

  @override
  String bioChoiceUseTitle(String method) {
    return 'Utiliser $method';
  }

  @override
  String bioChoiceNoTitle(String method) {
    return 'Ne pas utiliser $method';
  }

  @override
  String get bioChoiceNoLine =>
      'Vous pourrez l\'activer plus tard dans Réglages.';

  @override
  String get bioChoiceLater => 'Configurer plus tard dans Réglages';

  @override
  String get bioPrivacyText =>
      'Movera ne voit jamais votre visage ni votre empreinte. Le téléphone les compare lui-même et déverrouille seulement une clé aléatoire qui n\'existe que sur ce téléphone. Movera garde seulement une empreinte de la clé, le type de téléphone et les heures.';

  @override
  String get bioDoneTitle => 'C\'est fait !';

  @override
  String get bioDoneBodyFace =>
      'Vous vous connectez maintenant avec votre visage.';

  @override
  String get bioDoneBodyFinger =>
      'Vous vous connectez maintenant avec votre empreinte.';

  @override
  String get bioSigningIn => 'Connexion…';

  @override
  String get bioSigningInCancel => 'Annuler';

  @override
  String get bioSignInError => 'La connexion a échoué. Réessayez.';

  @override
  String bioSwitchFailed(String method) {
    return 'Impossible d\'activer $method. Réessayez.';
  }

  @override
  String bioScanLocked(String method) {
    return '$method est verrouillé. Réessayez plus tard ou choisissez Autre méthode.';
  }

  @override
  String bioScanUnavailable(String method) {
    return '$method ne fonctionne pas pour le moment. Choisissez Autre méthode.';
  }

  @override
  String get bioEnableReason => 'Activer la connexion rapide à Movera';

  @override
  String bioScanFailed(String method) {
    return 'Impossible d\'ouvrir $method. Réessayez ou choisissez Autre méthode.';
  }

  @override
  String get dontMatchRiderAgain => 'Ne plus me proposer ce client';

  @override
  String get callFailed => 'L\'appel a échoué';

  @override
  String get callCalling => 'Appel en cours…';

  @override
  String get callConnecting => 'Connexion…';

  @override
  String get callConnected => 'En communication';

  @override
  String get callIncomingFromRider => 'Le passager appelle';

  @override
  String get callAnswer => 'Répondre';

  @override
  String get callDecline => 'Refuser';

  @override
  String get callEnd => 'Raccrocher';

  @override
  String get callMute => 'Muet';

  @override
  String get callSpeaker => 'Haut-parleur';

  @override
  String get callEnded => 'Appel terminé';

  @override
  String get callConnectFailedHint =>
      'Connexion impossible. Vérifiez votre réseau ou utilisez le chat.';

  @override
  String get campaignsTitle => 'Campagnes';

  @override
  String campaignProgressTrips(String done, String target) {
    return '$done sur $target courses';
  }

  @override
  String campaignProgressHours(String done, String target) {
    return '$done sur $target en ligne';
  }

  @override
  String get campaignEarned => 'Gagnée – ajoutée au prochain versement';

  @override
  String campaignStartsOn(String date) {
    return 'Commence le $date';
  }

  @override
  String campaignEndsOn(String date) {
    return 'Se termine le $date';
  }

  @override
  String get campaignPaused => 'En pause';

  @override
  String get campaignEnded => 'Terminée';

  @override
  String get campaignsEmpty => 'Aucune campagne pour le moment';

  @override
  String campaignDuration(int h, int m) {
    return '$h h $m min';
  }

  @override
  String campaignDurationWholeHours(int h) {
    return '$h h';
  }

  @override
  String get campaignsCouldNotLoad => 'Impossible de charger les campagnes.';

  @override
  String get earningsBonusIncluded => 'Bonus (inclus)';

  @override
  String campaignBonusTrips(String amount, String target) {
    return 'Bonus de $amount pour $target courses';
  }

  @override
  String campaignBonusHours(String amount, String target) {
    return 'Bonus de $amount pour $target en ligne';
  }

  @override
  String get campaignNew => 'Nouveau';

  @override
  String get campaignsActive => 'En cours';

  @override
  String get campaignsUpcoming => 'À venir';

  @override
  String get campaignsEndedSection => 'Terminées';

  @override
  String get cancelNextTripQuestion => 'Annuler la prochaine course ?';

  @override
  String get cancelThisTripQuestion => 'Annuler cette course ?';

  @override
  String get cancelNextTrip => 'Annuler la prochaine course';

  @override
  String get cancelTrip => 'Annuler la course';

  @override
  String get cancel => 'Annuler';

  @override
  String get noShow => 'Absence du passager';

  @override
  String get noShowCanBeApplied => 'Vous pouvez signaler l’absence du passager';

  @override
  String get noAnswer => 'Pas de réponse';

  @override
  String get noCompletedRidesInThisPeriod =>
      'Aucune course terminée sur cette période.';

  @override
  String get noCashTripsInThisPeriod =>
      'Aucune course en espèces sur cette période.';

  @override
  String get noPayoutBalanceUntilPaymentService =>
      'Aucun solde de versement tant que le service de paiement n’est pas connecté.';

  @override
  String get noAutomaticPayout => 'Pas de versement automatique';

  @override
  String get noPayoutsYetLocalPreviewCannot =>
      'Aucun versement pour l’instant. L’aperçu local n’invente pas de gains.';

  @override
  String get noPayoutAccountConnected => 'Aucun compte de versement connecté';

  @override
  String get cancelReasonRiderNoShow => 'Le passager ne s’est pas présenté';

  @override
  String get cancelReasonRiderNoShowDetail =>
      'Le délai d’attente est écoulé et le passager n’est pas là';

  @override
  String get cancelReasonRiderRequestedCancel =>
      'Le passager a demandé l’annulation';

  @override
  String get cancelReasonRiderRequestedCancelDetail =>
      'Le passager ne veut pas continuer';

  @override
  String get cancelReasonRiderNotAtPickup =>
      'Passager absent au point de prise en charge';

  @override
  String get cancelReasonRiderNotAtPickupDetail =>
      'Vous êtes arrivé mais n’avez pas trouvé le passager';

  @override
  String get cancelReasonUnsafePickup => 'Prise en charge dangereuse';

  @override
  String get cancelReasonUnsafePickupDetail =>
      'Vous ne pouvez pas vous y arrêter en sécurité';

  @override
  String get cancelReasonVehicleIssueBeforeStart => 'Problème de véhicule';

  @override
  String get cancelReasonVehicleIssueBeforeStartDetail =>
      'Votre voiture ne peut pas faire la course';

  @override
  String get cancelReasonDriverEmergencyBeforeStart => 'Urgence personnelle';

  @override
  String get cancelReasonDriverEmergencyBeforeStartDetail =>
      'Un imprévu urgent est survenu';

  @override
  String get cancelReasonOtherBeforeStart => 'Autre motif';

  @override
  String get cancelReasonOtherBeforeStartDetail =>
      'Autre chose empêche cette prise en charge';

  @override
  String get cancelReasonRiderRequestedEarlyEnd =>
      'Le passager veut arrêter la course';

  @override
  String get cancelReasonRiderRequestedEarlyEndDetail =>
      'Le passager veut descendre avant la destination';

  @override
  String get cancelReasonSafetyConcernOnTrip => 'Problème de sécurité';

  @override
  String get cancelReasonSafetyConcernOnTripDetail =>
      'Continuer la course pourrait être dangereux';

  @override
  String get cancelReasonVehicleIssueOnTrip => 'Problème de véhicule';

  @override
  String get cancelReasonVehicleIssueOnTripDetail =>
      'Un problème de véhicule rend la suite dangereuse';

  @override
  String get cancelReasonAccidentOrRoadEmergency =>
      'Accident ou urgence routière';

  @override
  String get cancelReasonAccidentOrRoadEmergencyDetail =>
      'Un incident ou une urgence empêche de continuer';

  @override
  String get cancelReasonRiderBehavior => 'Comportement du passager';

  @override
  String get cancelReasonRiderBehaviorDetail =>
      'Le comportement du passager impose d’arrêter la course';

  @override
  String get cancelReasonTripOrDestinationIssue =>
      'Problème de course ou de destination';

  @override
  String get cancelReasonTripOrDestinationIssueDetail =>
      'Un détail de la course ou de la destination empêche de continuer';

  @override
  String get cancelReasonOtherOnTrip => 'Autre motif';

  @override
  String get cancelReasonOtherOnTripDetail =>
      'Un autre problème impose de terminer la course plus tôt';

  @override
  String get cancelReasonScheduledCannotMakeTime =>
      'Je ne peux plus être là à l’heure';

  @override
  String get cancelReasonScheduledVehicleIssue => 'Problème de véhicule';

  @override
  String get cancelReasonScheduledPersonalEmergency => 'Urgence personnelle';

  @override
  String get cancelReasonScheduledPickupTooFar =>
      'Le lieu de prise en charge est trop éloigné';

  @override
  String get cancelReasonScheduledTripDetails =>
      'Les détails de la course ne me conviennent plus';

  @override
  String get cancelReasonScheduledOther => 'Autre motif';

  @override
  String get cancelReasonNextTripCurrentRunningLate =>
      'La course actuelle prend plus de temps';

  @override
  String get cancelReasonNextTripCurrentRunningLateDetail =>
      'Vous ne pouvez pas arriver à temps à la prochaine prise en charge';

  @override
  String get cancelReasonNextTripPickupTooFar =>
      'Trop loin de la prise en charge';

  @override
  String get cancelReasonNextTripPickupTooFarDetail =>
      'La prochaine prise en charge est plus loin que prévu';

  @override
  String get cancelReasonNextTripRiderRequested =>
      'Le passager m’a demandé d’annuler';

  @override
  String get cancelReasonNextTripRiderRequestedDetail =>
      'Le passager de la prochaine course ne souhaite plus voyager';

  @override
  String get cancelReasonNextTripVehicleIssue => 'Problème avec la voiture';

  @override
  String get cancelReasonNextTripVehicleIssueDetail =>
      'Votre voiture ne peut pas faire la prochaine course';

  @override
  String get cancelReasonNextTripDriverEmergency => 'Urgence personnelle';

  @override
  String get cancelReasonNextTripDriverEmergencyDetail =>
      'Un imprévu urgent est survenu';

  @override
  String get cancelReasonNextTripOther => 'Autre motif';

  @override
  String get cancelReasonNextTripOtherDetail =>
      'Autre chose empêche la prochaine course';

  @override
  String get cancelReasonPickupIncorrect =>
      'Le point de prise en charge est incorrect';

  @override
  String get cancelReasonWrongRideOption =>
      'J’ai choisi le mauvais type de course';

  @override
  String get cancelReasonRequestedByMistake =>
      'J’ai commandé la course par erreur';

  @override
  String get cancelReasonWaitTooLong => 'L’attente est trop longue';

  @override
  String get cancelReasonDestinationChange =>
      'La destination doit être modifiée';

  @override
  String get cancelReasonDriverNotSuitable =>
      'Le chauffeur ou la course ne conviennent pas';

  @override
  String get cancelReasonPlansChanged => 'Changement de programme';

  @override
  String get cancelReasonSomethingElse => 'Autre chose';

  @override
  String get noNotificationsYet => 'Aucune notification pour l’instant';

  @override
  String get cancelRateTitle => 'Taux d’annulation';

  @override
  String get cancelRateKeepLow =>
      'Gardez un taux d’annulation bas pour garder un accès complet aux courses';

  @override
  String get cancelRateEveryCancelCounts =>
      'Chaque annulation compte, quel que soit le motif.';

  @override
  String get cancelRateHowCalculated =>
      'Comment votre taux d’annulation est calculé';

  @override
  String get cancelRateHowBody =>
      'Votre taux d’annulation compare le nombre de courses que vous annulez au total des courses que vous confirmez. Nous utilisons vos 100 dernières demandes confirmées pour ce pourcentage.';

  @override
  String get cancelRateWhyMatters => 'Pourquoi le taux d’annulation compte';

  @override
  String get cancelRateWhyBody =>
      'Un taux d’annulation élevé nuit à la fiabilité du service et peut réduire les demandes de course que vous recevez. Un taux bas garantit un meilleur service pour tous.';

  @override
  String noShowConfirmYouGet(Object amount) {
    return 'Signaler l’absence du passager ? Vous percevrez $amount.';
  }

  @override
  String get noShowConfirmNoFee =>
      'Signaler l’absence du passager ? Aucun frais ne sera facturé.';

  @override
  String get cancelAfterArrivedNote =>
      'Une annulation après l’arrivée du chauffeur et la fin de l’attente gratuite est considérée comme une absence du passager.';

  @override
  String noShowFromTime(Object time) {
    return 'Applicable à partir de $time si le passager ne s’est pas présenté.';
  }

  @override
  String get driverEndedEarlyCollect => 'Vous avez terminé la course plus tôt';

  @override
  String get csDriverReasonLabel => 'Motif';

  @override
  String get csDriverChangeReason => 'Modifier';

  @override
  String get csDriverEndEarly => 'Terminer plus tôt';

  @override
  String get csDriverWhySub => 'Choisissez le motif qui convient le mieux.';

  @override
  String get csDriverContinue => 'Continuer';

  @override
  String get csDriverCancelThisQ => 'Annuler cette course ?';

  @override
  String csDriverReasonLine(String reason) {
    return 'Motif : $reason';
  }

  @override
  String get csDriverSentToOther =>
      'La course est envoyée à un autre chauffeur.';

  @override
  String csDriverWaitedSub(String minutes) {
    return 'Vous attendez depuis $minutes min au point de prise en charge.';
  }

  @override
  String get csDriverNoShowQ => 'Signaler l’absence du passager ?';

  @override
  String get csDriverNoShowFee => 'Frais de non-présentation du passager';

  @override
  String get csDriverNoShowNotCounted =>
      'Ne compte pas dans votre taux d’annulation.';

  @override
  String get csDriverMarkNoShow => 'Signaler l’absence';

  @override
  String get csDriverWaitMore => 'Attendre encore un peu';

  @override
  String csDriverScheduledNote(String window) {
    return 'Annulation gratuite jusqu’à $window avant la prise en charge. À moins de $window, l’annulation est tardive et peut entraîner une pause.';
  }

  @override
  String get carPickMake => 'Choisir la marque';

  @override
  String get carPickModel => 'Choisir le modèle';

  @override
  String get carSearchMake => 'Rechercher une marque';

  @override
  String get carSearchModel => 'Rechercher un modèle';

  @override
  String get carMakesHeader => 'Marques';

  @override
  String get carModelsHeader => 'Modèles';

  @override
  String get carOtherTypeIt => 'Autre – saisir moi-même';

  @override
  String get carOtherMakeHelp =>
      'Vous ne trouvez pas votre voiture ? Saisissez la marque.';

  @override
  String get carOtherModelHelp =>
      'Vous ne trouvez pas votre modèle ? Saisissez le modèle.';

  @override
  String carNoMakeMatch(String query) {
    return 'Aucune marque trouvée pour « $query ».';
  }

  @override
  String carNoModelMatch(String query) {
    return 'Aucun modèle trouvé pour « $query ».';
  }

  @override
  String carUseTyped(String query) {
    return 'Utiliser « $query »';
  }

  @override
  String get carSavedAsTyped => 'Enregistré tel que saisi.';

  @override
  String get carBackToList => 'Choisir dans la liste';

  @override
  String get payoutAddBankTitle => 'Ajoutez votre banque pour être payé';

  @override
  String get payoutAddBankBody =>
      'Vous recevez les courses par carte et Apple Pay même sans banque. Votre argent est gardé et tout est versé quand vous ajoutez votre banque. Versement chaque semaine ; Movera paie les frais de carte.';

  @override
  String payoutHeldBalance(String amount) {
    return 'En attente pour vous : $amount';
  }

  @override
  String get payoutAddBankButton => 'Ajouter ma banque';

  @override
  String get payoutFinishBankButton => 'Terminer l\'ajout de la banque';

  @override
  String get payoutActiveTitle =>
      'Banque ajoutée : les courses par carte sont versées chaque semaine';

  @override
  String payoutNextPayout(String date) {
    return 'Prochain versement : $date';
  }

  @override
  String get payoutLoadFailed =>
      'Impossible de charger vos données bancaires. Réessayez.';

  @override
  String get payoutLinkFailed =>
      'Impossible d\'ouvrir la page bancaire. Réessayez.';

  @override
  String get paidByCardCollectNothing => 'Payé par carte – rien à encaisser';

  @override
  String get paidByCardCollectNothingSub =>
      'Le passager a payé dans l\'app. N\'encaissez rien.';

  @override
  String get paymentApplePay => 'Apple Pay';

  @override
  String get paymentGooglePay => 'Google Pay';

  @override
  String get payErrPayoutCountryNotSupported =>
      'Les virements bancaires ne sont pas proposés dans votre pays.';

  @override
  String get payErrPayoutOnboardingUnavailable =>
      'L\'ajout d\'une banque n\'est pas disponible pour le moment.';

  @override
  String get payErrPaymentsUnavailable =>
      'Le paiement par carte n\'est pas disponible pour le moment.';

  @override
  String get noticePaysInCarTitle => 'Le passager paie à bord';

  @override
  String noticePaysInCarBody(String amount) {
    return 'Encaissez $amount à la fin de la course.';
  }

  @override
  String paymentSwitchedToCash(String amount) {
    return 'Paiement modifié : encaissez $amount en espèces';
  }

  @override
  String payoutPausedBankChange(String until) {
    return 'Versements suspendus jusqu\'au $until car votre compte bancaire a été modifié.';
  }

  @override
  String payoutUntilAt(String date, String time) {
    return '$date à $time';
  }

  @override
  String get payErrPaymentProcessing =>
      'Votre dernier paiement est encore en cours de traitement. Vous pourrez en faire un autre quand il sera terminé.';

  @override
  String get payErrNothingOwed => 'Vous ne devez rien à Movera pour le moment.';

  @override
  String get payErrNoCountry =>
      'Votre compte n\'a pas encore de pays. Contactez l\'assistance Movera pour l\'ajouter.';

  @override
  String get payoutBankAdded => 'Banque ajoutée';

  @override
  String get payErrPayoutGoesToFleet =>
      'Vous conduisez pour une flotte : vos versements vont donc à la flotte. Pour votre rémunération, adressez-vous au responsable de la flotte. Pour de l\'argent gagné avant votre arrivée dans la flotte, contactez l\'assistance Movera.';

  @override
  String get payoutToFleet =>
      'L\'argent de vos courses par carte revient à votre flotte.';

  @override
  String payoutToFleetNamed(String name) {
    return 'L\'argent de vos courses par carte revient à votre flotte, $name.';
  }

  @override
  String get payoutPausedLeftFleet =>
      'Vos versements sont suspendus. Vous ne faites plus partie de la flotte. L\'argent de vos courses par carte dans cette flotte revient à la flotte, et Movera le vérifie d\'abord. Des questions ? Contactez l\'assistance Movera.';

  @override
  String get payoutPausedByMovera =>
      'Vos versements sont suspendus. Contactez l\'assistance Movera.';

  @override
  String get bookedPayInCar => 'Payer à bord';

  @override
  String get bankWaitingForYou => 'En attente pour vous';

  @override
  String get bankTotalWhenApproved =>
      'Vous recevrez ce total quand votre banque sera approuvée.';

  @override
  String get bankAllWeeksIncluded =>
      'Toutes vos semaines en attente sont incluses.';

  @override
  String get bankRowAdd => 'Ajouter';

  @override
  String get bankRowChange => 'Changer';

  @override
  String get bankPayouts => 'Versements';

  @override
  String get bankWeekNeedsBank => 'En attente des coordonnées bancaires';

  @override
  String get bankWeekInReview => 'En attente de vérification';

  @override
  String bankWeekPayoutOn(String date) {
    return 'Versement le $date';
  }

  @override
  String get bankErrSignInAgain =>
      'Reconnectez-vous d\'abord, puis enregistrez votre compte bancaire';

  @override
  String get bankErrRecentContactChange =>
      'Vous avez récemment changé de numéro ou d\'e-mail. Pour votre sécurité, attendez quelques jours avant d\'enregistrer un compte bancaire.';

  @override
  String get bankErrIbanCountry =>
      'Le compte bancaire doit être en Suède ou en France.';

  @override
  String get bankErrNotSaved =>
      'Impossible d\'enregistrer votre compte bancaire. Réessayez.';

  @override
  String bankErrHolderOwn(String first, String last) {
    return 'Le nom du titulaire du compte doit être le vôtre, $first $last. Vérifiez le nom et réessayez.';
  }

  @override
  String bankErrHolderCompany(String first, String last) {
    return 'Le nom du titulaire du compte doit être celui du propriétaire de l’entreprise, $first $last. Vérifiez le nom et réessayez.';
  }

  @override
  String get bankFleetConnected =>
      'Vous êtes connecté à la banque de votre flotte.';

  @override
  String get chatHeaderLine => 'Un problème ? Utilisez Support ou SOS';

  @override
  String chatTranslateTo(String language) {
    return 'Traduire en $language';
  }

  @override
  String get chatSeeOriginal => 'Voir l\'original';

  @override
  String get chatTranslationComingSoon => 'Traduction bientôt disponible';

  @override
  String get chatTranslationOff => 'La traduction est désactivée';

  @override
  String get chatTranslationFailed => 'Traduction impossible. Réessayez.';

  @override
  String get chatOwnLanguageName => 'français';

  @override
  String get chatAutomatic => 'Automatique';

  @override
  String chatCardFrom(String name) {
    return 'De $name';
  }

  @override
  String get chatCardOpen => 'Ouvrir le chat';

  @override
  String get chatQuickReplies => 'Réponses rapides';

  @override
  String get cleaningFeeTitle => 'Voiture sale ?';

  @override
  String get cleaningFeeIntro =>
      'Prenez des photos. Nous vous aidons à faire payer le nettoyage.';

  @override
  String get cleaningFeeAddPhoto => 'Ajouter une photo';

  @override
  String get cleaningFeeRemovePhoto => 'Supprimer la photo';

  @override
  String get cleaningFeeCost => 'Coût du nettoyage';

  @override
  String cleaningFeeRide(String when, String name) {
    return '$when · Course avec $name';
  }

  @override
  String get cleaningFeeSend => 'Envoyer';

  @override
  String get cleaningFeeSendFailed => 'Envoi impossible. Réessayez.';

  @override
  String get cleaningFeeLoadFailed => 'Chargement impossible. Réessayez.';

  @override
  String cleaningFeeTooLate(String time) {
    return 'Trop tard pour demander : c\'était possible jusqu\'à $time.';
  }

  @override
  String get cleaningFeeSentTitle => 'Frais de nettoyage';

  @override
  String get cleaningFeeStepPhotos => 'Photos envoyées';

  @override
  String get cleaningFeeStepSupport => 'Vérifié par notre support';

  @override
  String get cleaningFeeStepPaid => 'Versé à vous';

  @override
  String get cleaningFeeRefused => 'Non approuvé par notre support';

  @override
  String get cleaningFeeWordsLabel => 'Que s\'est-il passé ?';

  @override
  String get cleaningFeeReport => 'Signaler une voiture sale';

  @override
  String get logsLeftToDrive => 'de conduite restantes';

  @override
  String get logsCanDriveNow => 'Vous pouvez conduire maintenant';

  @override
  String get logsDriven => 'Temps conduit';

  @override
  String get logsDrivenWhat =>
      'Vers les prises en charge et pendant les courses';

  @override
  String get logsLimit => 'Limite de conduite';

  @override
  String get logsLimitWhen => 'Sur 24 heures';

  @override
  String get logsRest => 'Repos';

  @override
  String get logsRestWhat =>
      'Hors ligne d\'affilée, puis le compteur repart à zéro';

  @override
  String get fleetJoinTitle => 'Rejoindre votre flotte';

  @override
  String get fleetJoinBody =>
      'Le responsable de votre flotte vous transmet le code Movera. Saisissez-le avec le nom et l’e-mail du responsable tels qu’enregistrés chez Movera.';

  @override
  String get fleetJoin => 'Rejoindre';

  @override
  String fleetJoined(Object name) {
    return 'Vous faites partie de $name.';
  }

  @override
  String get fleetJoinMismatch =>
      'Le code, le nom et l’e-mail du responsable ne correspondent à aucune flotte. Vérifiez-les avec votre responsable.';

  @override
  String get fleetAlreadyIn =>
      'Vous faites déjà partie d’une flotte. Quittez-la d’abord.';

  @override
  String get fleetOtherCountry =>
      'Le chauffeur et la flotte sont dans des pays différents. Une flotte travaille dans un seul pays.';

  @override
  String get fleetAccountHasOwn => 'Un compte flotte a sa propre flotte.';

  @override
  String get fleetOnTrip => 'Terminez d’abord la course.';

  @override
  String get fleetOwnerCannotLeave =>
      'Le responsable ne peut pas quitter la flotte.';

  @override
  String get fleetNotInOne => 'Vous ne faites partie d’aucune flotte.';

  @override
  String get fleetOwnerOnly =>
      'Seul le responsable de la flotte peut faire cela.';

  @override
  String get fleetYourCompany => 'Votre société';

  @override
  String get fleetYourFleet => 'Votre flotte';

  @override
  String get fleetCode => 'Code de la flotte';

  @override
  String get fleetCodeHint =>
      'Partagez-le avec vos chauffeurs, avec votre nom et votre e-mail.';

  @override
  String get fleetCodeWaiting => 'En attente de l’approbation de Movera';

  @override
  String fleetCodeShareText(
    Object name,
    Object code,
    Object owner,
    Object email,
  ) {
    return 'Rejoignez $name sur Movera Driver. Code : $code. Responsable : $owner, $email.';
  }

  @override
  String get fleetShare => 'Partager';

  @override
  String get fleetCopy => 'Copier';

  @override
  String get fleetCodeCopied => 'Code copié';

  @override
  String get fleetDrivers => 'Chauffeurs';

  @override
  String get fleetNoDrivers =>
      'Aucun chauffeur pour le moment. Partagez votre code.';

  @override
  String get fleetRemove => 'Retirer';

  @override
  String fleetRemoveDriverQ(Object name) {
    return 'Retirer $name de votre flotte ?';
  }

  @override
  String get fleetCars => 'Voitures';

  @override
  String get fleetNoCars => 'Aucune voiture pour le moment.';

  @override
  String get fleetNoCarsMember =>
      'Votre flotte n’a pas encore de voiture approuvée.';

  @override
  String get fleetAddCar => 'Ajouter une voiture';

  @override
  String get fleetChooseCar => 'Choisir cette voiture';

  @override
  String get fleetYourCar => 'Votre voiture';

  @override
  String get fleetInUse => 'Utilisée par un autre chauffeur';

  @override
  String fleetPickedBy(Object name) {
    return 'Choisie par $name';
  }

  @override
  String get fleetLeave => 'Quitter la flotte';

  @override
  String fleetLeaveQ(Object name) {
    return 'Quitter $name ? L\'argent de vos courses par carte ici reste à la flotte. Si un versement est encore en cours, vos versements sont suspendus jusqu\'à ce que Movera l\'ait vérifié. Pour rejoindre une autre flotte, il vous faut un nouveau code.';
  }

  @override
  String get fleetCouldNotLoad => 'Impossible de charger votre flotte.';

  @override
  String get fleetStatusPending => 'En attente d’approbation';

  @override
  String get fleetStatusBlocked => 'Bloquée';

  @override
  String get fleetVehicleInUse =>
      'Un autre chauffeur conduit cette voiture en ce moment.';

  @override
  String get fleetVehicleNotApproved =>
      'Cette voiture n’est pas encore approuvée.';

  @override
  String get fleetVehicleNotYours =>
      'Cette voiture n’appartient pas à votre flotte.';

  @override
  String get fleetPlateTaken =>
      'Une voiture avec cette plaque est déjà enregistrée.';

  @override
  String get fleetCarAdded => 'Voiture ajoutée. Movera la vérifie.';

  @override
  String get fleetCouldNotAddCar =>
      'Impossible d’ajouter la voiture. Réessayez.';

  @override
  String get fleetCouldNotPick =>
      'Impossible de choisir la voiture. Réessayez.';

  @override
  String get fleetColour => 'Couleur';

  @override
  String get fleetPlate => 'Plaque';

  @override
  String get fleetSeats => 'Places';

  @override
  String get fleetCarTypes => 'Types de voiture';

  @override
  String fleetMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chauffeurs',
      one: '1 chauffeur',
    );
    return '$_temp0';
  }

  @override
  String fleetCarCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count voitures',
      one: '1 voiture',
    );
    return '$_temp0';
  }

  @override
  String fleetOrgNumber(Object number) {
    return 'N° $number';
  }

  @override
  String get fleetOnline => 'En ligne';

  @override
  String get fleetOffline => 'Hors ligne';

  @override
  String fleetCarSeatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get fleetJoinLink => 'Rejoindre une flotte';

  @override
  String get fleetVehiclesAwait =>
      'Votre flotte ajoute ses voitures ; vous choisissez ici celle que vous conduisez.';

  @override
  String get fleetRequestPending =>
      'Vous avez déjà fait une demande à une flotte. Attendez sa réponse ou annulez-la.';

  @override
  String get fleetInvitePending => 'Ce numéro a déjà une invitation en cours.';

  @override
  String fleetInviteLimitSent(String max) {
    return 'Votre flotte a envoyé $max invitations au cours des dernières 24 heures.';
  }

  @override
  String get fleetInviteLimitReached =>
      'Votre flotte a envoyé le nombre maximal d’invitations autorisé en 24 heures.';

  @override
  String get fleetInviteLimitLater => 'Réessayez plus tard.';

  @override
  String fleetInviteLimitAfter(String time) {
    return 'Réessayez après $time.';
  }

  @override
  String get fleetOwnPhone => 'C’est votre propre numéro.';

  @override
  String get fleetInvalidPhone =>
      'Saisissez le numéro au format international, ex. +33 6 12 34 56 78.';

  @override
  String get fleetNotApprovedYet =>
      'Movera n’a pas encore approuvé votre flotte. Vous pourrez inviter des chauffeurs ensuite.';

  @override
  String get fleetInvitationExpired => 'Cette invitation a expiré.';

  @override
  String get fleetInvitationGone => 'Cette invitation n’est plus ouverte.';

  @override
  String get fleetADriver => 'Un chauffeur';

  @override
  String get fleetRequestBodyOwner =>
      'Souhaite rejoindre votre flotte avec votre code.';

  @override
  String get fleetInviteWaitsSignUp =>
      'Invité. En attente de l’inscription de ce numéro dans Movera Chauffeur.';

  @override
  String get fleetInviteWaitsAnswer =>
      'Invité. En attente de la réponse du chauffeur.';

  @override
  String get fleetInviteBodyDriver =>
      'Vous invite dans sa flotte. Acceptez pour conduire ses voitures ; Movera vérifie ensuite vos documents.';

  @override
  String get fleetRequestWaitsOwner =>
      'Votre demande est envoyée. Le responsable de la flotte l’accepte dans l’application.';

  @override
  String get fleetInviteNew => 'À répondre';

  @override
  String fleetInviteExpires(String date) {
    return 'Valable jusqu’au $date';
  }

  @override
  String get fleetAccept => 'Accepter';

  @override
  String get fleetDecline => 'Refuser';

  @override
  String get fleetCancelling => 'Annulation…';

  @override
  String fleetPendingInvitations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invitations attendent votre réponse',
      one: '1 invitation attend votre réponse',
    );
    return '$_temp0';
  }

  @override
  String get fleetInviteDriver => 'Inviter un chauffeur';

  @override
  String get fleetInviteDriverBody =>
      'Le numéro de téléphone du chauffeur, celui avec lequel il se connecte. Il accepte dans son application.';

  @override
  String get fleetInviteDriverHint => 'L’invitation est valable 7 jours.';

  @override
  String get fleetSendInvite => 'Envoyer l’invitation';

  @override
  String get fleetAskToJoin => 'Demander à rejoindre';

  @override
  String get fleetAskToJoinHint =>
      'Le responsable de la flotte accepte votre demande dans son application.';

  @override
  String get fleetCancelInviteQ => 'Retirer cette invitation ?';

  @override
  String fleetDeclineInviteQ(String name) {
    return 'Refuser $name ?';
  }

  @override
  String get fleetCancelInvite => 'Retirer';

  @override
  String fleetDriverJoined(String name) {
    return '$name fait maintenant partie de votre flotte.';
  }

  @override
  String fleetInviteSent(String who) {
    return 'Invitation envoyée à $who.';
  }

  @override
  String fleetInviteRanOut(String who) {
    return 'L\'invitation à $who a expiré';
  }

  @override
  String get fleetRequests => 'Demandes d’adhésion';

  @override
  String fleetInvitationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count en attente',
      one: '1 en attente',
    );
    return '$_temp0';
  }

  @override
  String get fleetInvites => 'Invitations';

  @override
  String get fleetNoInvites =>
      'Aucune invitation en cours. Invitez un chauffeur par numéro de téléphone ou partagez votre code.';

  @override
  String get fleetYourRequest => 'Votre demande';

  @override
  String fleetRequestSent(String name) {
    return 'Demande envoyée à $name. Le responsable répond dans l’application.';
  }

  @override
  String get fleetNoApprovedCarOwnerHere =>
      'Ajoutez une voiture ci-dessous ou terminez ses documents. Les chauffeurs pourront passer en ligne dès qu’une voiture est validée.';

  @override
  String get fleetNoCarYet => 'Pas encore de voiture';

  @override
  String get fleetNoCarYetBody =>
      'Ajoutez une voiture pour que votre flotte soit approuvée et puisse rouler.';

  @override
  String get fleetInviteWaiting => 'En attente de réponse';

  @override
  String get appTitle => 'Movera Chauffeur';

  @override
  String get hideReservationRequest => 'Masquer cette demande de réservation';

  @override
  String get findingTrips => 'Recherche en cours';

  @override
  String get inbox => 'Messages';

  @override
  String get destinationSet => 'Destination définie';

  @override
  String get destination => 'Destination';

  @override
  String get driverStatus => 'STATUT DU CHAUFFEUR';

  @override
  String get accountAccessPaused =>
      'Accès à votre compte temporairement suspendu';

  @override
  String get gotIt => 'Compris';

  @override
  String get arrive => 'Arrivée';

  @override
  String get backToRequest => 'Retour à la demande';

  @override
  String get dropOff => 'Destination';

  @override
  String destinationModeUntilUntil(Object until) {
    return 'Mode destination actif jusqu’à $until';
  }

  @override
  String get couldNotOpenUpdatePleaseTry =>
      'Impossible d’ouvrir la mise à jour. Réessayez.';

  @override
  String get goOfflineQuestion => 'Passer hors ligne ?';

  @override
  String get goOffline => 'Passer hors ligne';

  @override
  String get findingYourLocation => 'Recherche de votre position';

  @override
  String get documentExpired => 'Document expiré';

  @override
  String headToYourPickupTimePickup(Object pickupTime, Object pickupAddress) {
    return 'Rendez-vous dès maintenant au lieu de prise en charge prévu à $pickupTime : $pickupAddress.';
  }

  @override
  String headToYourPickupTimePickup2(Object pickupTime) {
    return 'Partez maintenant rejoindre le lieu de prise en charge prévu à $pickupTime';
  }

  @override
  String goOnlineNowForYourPickup(Object pickupTime) {
    return 'Passez en ligne maintenant pour assurer la prise en charge prévue à $pickupTime.';
  }

  @override
  String goOnlineForPickupTimePickup(Object pickupTime) {
    return 'Passez en ligne pour la course de $pickupTime';
  }

  @override
  String get acceptance => 'Acceptation';

  @override
  String get cancellation => 'Annulation';

  @override
  String get drivingTime => 'Temps de conduite';

  @override
  String countsOnlyWhileDriving(Object workHours, Object restHours) {
    return 'Compte seulement quand vous roulez vers la prise en charge et pendant la course. Après $workHours h, vous pouvez repasser en ligne après $restHours h hors ligne d’affilée.';
  }

  @override
  String get closeSheet => 'Fermer le panneau';

  @override
  String get closeTrip => 'Clôturer la course';

  @override
  String get closeUnreadableTrip => 'Clôturer cette course inaccessible';

  @override
  String get finishOrCloseSavedTripBefore =>
      'Terminez ou clôturez la course enregistrée avant de passer en ligne.';

  @override
  String get account => 'Mon compte';

  @override
  String get connecting => 'Connexion';

  @override
  String get currentTrip => 'Course en cours';

  @override
  String get couldNotSaveRiderCancellationRetry =>
      'Impossible d’enregistrer l’annulation du passager. Réessayez.';

  @override
  String get couldNotFinishSavingThisTrip =>
      'Impossible de terminer l’enregistrement de cette course. Relancez la clôture ; le reçu ne sera pas dupliqué.';

  @override
  String get alongYourDestination => 'Sur votre itinéraire vers la destination';

  @override
  String get endThisTripEarlyQuestion =>
      'Terminer cette course avant la destination prévue ?';

  @override
  String get endTripEarly => 'Terminer plus tôt';

  @override
  String get keepTrip => 'Conserver la course';

  @override
  String get couldNotSaveCancellationRetry =>
      'Impossible d’enregistrer l’annulation. Réessayez.';

  @override
  String get firstTripEndedStartingNextOne =>
      'Première course terminée · début de la suivante';

  @override
  String get arrival => 'Arrivée';

  @override
  String get arriving => 'Arrivée imminente';

  @override
  String demoValue(Object value) {
    return 'Démo : $value';
  }

  @override
  String get addressUnavailable => 'Adresse indisponible';

  @override
  String get doesnTCount => 'Ne compte pas';

  @override
  String headingToStopNumber(Object number) {
    return 'En route vers l’arrêt $number';
  }

  @override
  String droppingOffRiderName(Object riderName) {
    return 'En route vers la destination de $riderName';
  }

  @override
  String driveToStopNumber(Object number) {
    return 'Aller à l’arrêt $number';
  }

  @override
  String dropOffRiderName(Object riderName) {
    return 'Déposer $riderName à destination';
  }

  @override
  String get enRoute => 'En route';

  @override
  String get includedWaitThenPaid => 'Attente gratuite incluse, puis facturée';

  @override
  String get actionCouldNotBeCompletedPlease =>
      'L’action n’a pas pu aboutir. Réessayez.';

  @override
  String get confirmThisTripActionQuestion =>
      'Confirmer cette action sur la course ?';

  @override
  String get confirm => 'Confirmer';

  @override
  String get finishSoSoonQuestion => 'Vous terminez déjà la course ?';

  @override
  String get backToRide => 'Retour à la course';

  @override
  String get finishTrip => 'Terminer la course';

  @override
  String get isEverythingOkQuestion => 'Tout va bien ?';

  @override
  String get iMOk => 'Tout va bien';

  @override
  String get done => 'Terminé';

  @override
  String get couldNotOpenDialerDial112 =>
      'Impossible d’ouvrir l’application Téléphone. Composez directement le 112.';

  @override
  String get ifSomeoneIsHurtOrIn =>
      'Si quelqu’un est blessé ou en danger, appelez les secours.';

  @override
  String get audioStoppedWhenAppLeft =>
      'L’enregistrement s’est arrêté lorsque vous avez quitté Movera.';

  @override
  String audioSavedTime(Object time) {
    return 'Audio enregistré · $time';
  }

  @override
  String get allowMicrophoneFirst => 'Autorisez d’abord l’accès au microphone.';

  @override
  String get couldNotRecordTryAgain => 'Échec de l’enregistrement. Réessayez.';

  @override
  String bodyYourNextTripStartsNow(Object body) {
    return '$body Votre prochaine course commence maintenant.';
  }

  @override
  String get goToNextTrip => 'Aller à la prochaine course';

  @override
  String get headingToPickup => 'En route vers la prise en charge';

  @override
  String get afterThisDropOff => 'Après cette dépose';

  @override
  String get availableAfterYourCurrentDropOff =>
      'Disponible après votre dépose actuelle';

  @override
  String get deny => 'Refuser';

  @override
  String get demoOffers => 'Offres de démo';

  @override
  String get demoOffersLiveLocationUnavailableStale =>
      'Offres de démo — position en direct indisponible ou ancienne';

  @override
  String get googleMapsIsUnavailable => 'Google Maps est indisponible.';

  @override
  String get currentWaybill => 'Fiche de course en cours';

  @override
  String get currentTripWaybill => 'Fiche de la course en cours';

  @override
  String get activeTripCancelledByRider =>
      'Course en cours annulée par le passager';

  @override
  String get keepControlOfVehicleAndStop =>
      'Gardez le contrôle du véhicule et arrêtez-vous en sécurité avant de continuer.';

  @override
  String get iHaveStoppedSafely => 'Je me suis arrêté en lieu sûr';

  @override
  String collectAmountInCash(Object amount) {
    return 'Encaisser $amount en espèces';
  }

  @override
  String get collect => 'Encaisser';

  @override
  String get inCash => 'en espèces';

  @override
  String dropOffTripMinutesMinTrip(Object tripMinutes) {
    return 'Destination · course de $tripMinutes min';
  }

  @override
  String get everyMinuteIsPaid => 'Chaque minute d’attente est rémunérée';

  @override
  String get includedTime => 'Temps inclus';

  @override
  String get addedFromFirstSecondAtThis =>
      'Ajouté dès la première seconde à cet arrêt.';

  @override
  String get addedToFareWhenThisTrip =>
      'Ajouté au tarif à la fin de la course.';

  @override
  String canBeAppliedAfterNoShow(Object noShowAfterMinutes) {
    return 'Applicable après $noShowAfterMinutes min si le passager ne s’est pas présenté.';
  }

  @override
  String get amountsCanChangeWithTaxesAnd =>
      'Les montants peuvent varier selon les taxes et frais.';

  @override
  String get close => 'Fermer';

  @override
  String get includedMinutes => 'Minutes incluses';

  @override
  String get eachMinuteAfterIncludedTimeIs =>
      'Chaque minute après le temps inclus est ajoutée à la fin de la course.';

  @override
  String get justNow => 'À l’instant';

  @override
  String get completed => 'Terminée';

  @override
  String get fare => 'Montant de la course';

  @override
  String get from => 'De';

  @override
  String get driver => 'Chauffeur';

  @override
  String get inApp => 'Dans l’application';

  @override
  String basePriceService(Object service) {
    return 'Prix de base · $service';
  }

  @override
  String get feature => 'Option';

  @override
  String get clear => 'Effacer';

  @override
  String get back => 'Retour';

  @override
  String get earningsPreview => 'Aperçu des gains';

  @override
  String get demoRider => 'Passager de démo';

  @override
  String get dropOffLocation => 'Adresse de destination';

  @override
  String answerAnswer(Object answer) {
    return 'Réponse : $answer';
  }

  @override
  String audioSavedOnlyOnThisPhone(Object time) {
    return 'Audio enregistré uniquement sur ce téléphone · $time';
  }

  @override
  String get cancelledByRider => 'Annulée par le passager';

  @override
  String get cancelledByDriver => 'Annulée par le chauffeur';

  @override
  String get cancelledBySupport => 'Annulée par l’assistance';

  @override
  String get cancelledByMovera => 'Annulée par Movera';

  @override
  String get couldNotLoadRideHistory =>
      'Impossible de charger l’historique des courses.';

  @override
  String get earningsHistory => 'Gains et historique';

  @override
  String get allRides => 'Toutes les courses';

  @override
  String get earningsBreakdown => 'Détail des gains';

  @override
  String fareFareFormattedCashCashCollected(
    Object fareFormatted,
    Object cashCollectedFormatted,
  ) {
    return 'Gains $fareFormatted · Espèces $cashCollectedFormatted';
  }

  @override
  String get driver2 => 'CHAUFFEUR';

  @override
  String get accountVehicleAndDocuments => 'Compte, véhicule et documents';

  @override
  String get earningsAndWeeklyPayouts => 'Gains et versements hebdomadaires';

  @override
  String get completedAndPreviousRides => 'Courses terminées et passées';

  @override
  String get chooseCategoriesYouWantToReceive =>
      'Choisissez les catégories que vous voulez recevoir';

  @override
  String get bonusesAndCampaignOffers => 'Bonus et offres en cours';

  @override
  String get drivingLogs => 'Journal de conduite';

  @override
  String get hoursOnlineAndRestRules => 'Heures en ligne et règles de repos';

  @override
  String get appAndDriverSettings =>
      'Paramètres de l’application et du chauffeur';

  @override
  String get active => 'Actif';

  @override
  String get changesNotSavedRetry =>
      'Modifications non enregistrées — Réessayer';

  @override
  String get couldNotLoadSavedPreferencesRetry =>
      'Impossible de charger les préférences — Réessayer';

  @override
  String get generalVolume => 'Volume général';

  @override
  String get alwaysPlayTripRequests => 'Toujours jouer les demandes de course';

  @override
  String get accessibility => 'Accessibilité';

  @override
  String get hearing => 'Audition';

  @override
  String get demoPreviewNoInformationIsShared =>
      'Aperçu de démo — aucune information n’est partagée avec les passagers.';

  @override
  String get closePreview => 'Fermer l’aperçu';

  @override
  String get flashForRequests => 'Flash pour les demandes';

  @override
  String get appSettings => 'Paramètres de l’application';

  @override
  String get darkMode => 'Mode sombre';

  @override
  String get emergencyContacts => 'Contacts d’urgence';

  @override
  String get dialerIsUnavailable => 'Le clavier d’appel est indisponible.';

  @override
  String get addTrustedContact => 'Ajouter un contact de confiance';

  @override
  String get couldNotLoadTrustedContactsRetry =>
      'Impossible de charger les contacts de confiance — Réessayer';

  @override
  String get enterName => 'Saisissez un nom';

  @override
  String get enterValidPhoneNumber => 'Saisissez un numéro de téléphone valide';

  @override
  String get closeOffer => 'Fermer l’offre';

  @override
  String get demoModeNoAccount => 'Mode démo — sans compte';

  @override
  String get gpsRestored => 'GPS rétabli';

  @override
  String get arrivingSoon => 'Arrivée imminente';

  @override
  String arrivingInEtaMinTimeTime2(Object eta, Object time, Object time2) {
    return 'Arrivée dans $eta min · $time:$time2';
  }

  @override
  String get assignedByMovera => 'Attribuée par Movera';

  @override
  String get hideRequest => 'Masquer la demande';

  @override
  String get createAccount => 'Créer un compte';

  @override
  String get enterValidPhoneForCode =>
      'Saisissez un numéro de téléphone valide auquel nous enverrons un code de vérification';

  @override
  String get fullName => 'Nom complet';

  @override
  String get emailAddress => 'Adresse e-mail';

  @override
  String get byContinuingIAgreeTo => ' En continuant, j’accepte les ';

  @override
  String get andWord => ' et la ';

  @override
  String get codeDeliveryUnavailableDemo =>
      'L’envoi de code n’est pas disponible dans cette démo';

  @override
  String get accountVerificationNeedsService =>
      ' La vérification du compte nécessite le service de compte.';

  @override
  String get didNotGetCode => 'Vous n’avez pas reçu de code ?';

  @override
  String get continueWithPhone => 'Continuer avec le téléphone';

  @override
  String get continueWithApple => 'Continuer avec Apple';

  @override
  String get continueWithGoogle => 'Continuer avec Google';

  @override
  String get dontHaveAccount => 'Vous n’avez pas de compte ?';

  @override
  String get enterValidPhoneWeWillSend =>
      'Saisissez un numéro de téléphone valide auquel nous enverrons';

  @override
  String get insurance => 'Assurance';

  @override
  String inDaysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'dans $count jours',
      one: 'dans $count jour',
    );
    return '$_temp0';
  }

  @override
  String get approveDemo => 'Approuver (démo)';

  @override
  String get documents => 'Documents';

  @override
  String get goodToKnow => 'Bon à savoir';

  @override
  String get chooseBestReason => 'Choisissez le motif qui correspond le mieux.';

  @override
  String get category => 'Catégorie';

  @override
  String get enterSubject => 'Saisissez un objet';

  @override
  String get enterMessage => 'Saisissez un message';

  @override
  String get addVehicle => 'Ajouter un véhicule';

  @override
  String get demoDriverIdentityUnavailable =>
      'Chauffeur de démo — identité indisponible';

  @override
  String get analytics => 'Statistiques';

  @override
  String get earnings => 'Gains';

  @override
  String get acceptanceRate => 'Taux d’acceptation';

  @override
  String get cancellationRate => 'Taux d’annulation';

  @override
  String get countrySweden => 'Suède';

  @override
  String get international => 'International';

  @override
  String get country => 'Pays';

  @override
  String get clearing => 'Clearing';

  @override
  String get checkDetails => 'Vérifier les informations';

  @override
  String hoursAgo(int hours) {
    return 'il y a $hours h';
  }

  @override
  String daysAgo(int days) {
    return 'il y a $days jours';
  }

  @override
  String get filterAll => 'Toutes';

  @override
  String get filterDemand => 'Demande';

  @override
  String get emEmergencyServices112 => 'Services d’urgence — 112';

  @override
  String get emEmergency => 'Urgence';

  @override
  String get emAlreadyInContacts => 'Ce numéro figure déjà dans vos contacts.';

  @override
  String get emFamily => 'Famille';

  @override
  String get earnTypeTab => 'Type';

  @override
  String get earnMoveraDemo => 'Démo Movera';

  @override
  String get completedTripsLower => 'courses terminées';

  @override
  String get canceledTrips => 'Courses annulées';

  @override
  String get acceptedOffersLower => 'offres acceptées';

  @override
  String get declinedOrMissed => 'refusées ou manquées';

  @override
  String get chooseVehicleColor => 'Choisir la couleur du véhicule';

  @override
  String get closeColorPicker => 'Fermer le sélecteur de couleur';

  @override
  String get dismiss => 'Fermer';

  @override
  String get demoDataBadge => 'DONNÉES DE DÉMO';

  @override
  String get drivingInHeader => 'ZONE DE CONDUITE';

  @override
  String get demandBusy => 'Élevée';

  @override
  String get demandSteady => 'Stable';

  @override
  String get demandQuiet => 'Calme';

  @override
  String get aroundStockholm => 'Autour de Stockholm';

  @override
  String get allowLocation => 'Autoriser';

  @override
  String get categoryComfort => 'Confort';

  @override
  String get categoryPriority => 'Prioritaire';

  @override
  String get categoryElectric => 'Électrique';

  @override
  String get categoryBoosterSeat => 'Rehausseur';

  @override
  String get demoPickupNearYou => 'Prise en charge près de vous';

  @override
  String demoNearPlace(String place) {
    return 'Près de $place';
  }

  @override
  String get demoYourDestination => 'votre destination';

  @override
  String demoOnYourWayPercent(int percent) {
    return 'Sur votre trajet · $percent %';
  }

  @override
  String get demoAwayFromRoute => 'Hors de votre trajet';

  @override
  String get demoBehindYou => 'Derrière vous';

  @override
  String docsNotApprovedCar(String names) {
    return 'Cette voiture ne peut pas rouler tant que ses documents ne sont pas approuvés. Manquants : $names';
  }

  @override
  String docsNotApprovedAccount(String names) {
    return 'Votre compte ne peut pas être utilisé tant que ces documents ne sont pas approuvés : $names';
  }

  @override
  String get gateSignOut => 'Se déconnecter';

  @override
  String get gateTryAgain => 'Réessayer';

  @override
  String get infoHowToBook => 'Comment réserver votre session d’information';

  @override
  String get infoHowToBookShort => 'Réserver';

  @override
  String get infoNoContent =>
      'Movera vous contactera pour fixer un horaire. Vous n’avez rien d’autre à faire pour l’instant.';

  @override
  String get infoHeld =>
      'Movera a noté votre session d’information comme suivie.';

  @override
  String get infoOpenLink => 'Ouvrir la page de réservation';

  @override
  String get infoRequiredBeforeOnline =>
      'La session d’information est obligatoire avant de passer en ligne.';

  @override
  String get fuelPetrol => 'Essence';

  @override
  String get fuelDiesel => 'Diesel';

  @override
  String get fuelHybrid => 'Hybride';

  @override
  String get fuelElectric => 'Électrique';

  @override
  String get backgroundLocationTitle => 'Movera est en ligne';

  @override
  String get backgroundLocationBody =>
      'Votre position est transmise pour vous proposer des courses à proximité.';

  @override
  String get batterySaverWarning =>
      'L\'économiseur de batterie est activé. Movera peut cesser d\'envoyer votre position – désactivez-le pour recevoir des courses.';

  @override
  String get eventRunning => 'En cours';

  @override
  String eventStarts(String time) {
    return 'Commence à $time';
  }

  @override
  String eventStartAt(String time) {
    return 'Commence à $time';
  }

  @override
  String get eventDriveThere => 'Y aller';

  @override
  String get eventPickupNote => 'Lieu de prise en charge';

  @override
  String feeKindNoShow(Object amount) {
    return 'Frais de non-présentation du passager : $amount';
  }

  @override
  String feeKindCancel(Object amount) {
    return 'Frais d’annulation $amount';
  }

  @override
  String etaArrivesIn(Object min, Object distance) {
    return 'Arrive dans $min min · $distance';
  }

  @override
  String etaToDropoff(Object min, Object distance) {
    return 'Arrivée dans $min min · $distance';
  }

  @override
  String distanceKm(Object value) {
    return '$value km';
  }

  @override
  String distanceM(Object value) {
    return '$value m';
  }

  @override
  String etaLastKnown(Object eta) {
    return 'Dernière estimation : $eta';
  }

  @override
  String get feeKindNoShowShort => 'Frais de non-présentation du passager';

  @override
  String get feeKindCancelShort => 'Frais d’annulation';

  @override
  String g6RuleFarPickup(Object km) {
    return 'Prise en charge à plus de $km km';
  }

  @override
  String get g6RuleAirport => 'Prise en charge à l’aéroport';

  @override
  String get g6RuleScheduled => 'Course programmée';

  @override
  String get g6RuleEvent => 'Prise en charge à un événement';

  @override
  String get g6PinAsk => 'Demandez au passager son code à 4 chiffres';

  @override
  String g6PinWrong(Object left) {
    return 'Code incorrect. Il vous reste $left tentatives.';
  }

  @override
  String g6PinLocked(Object min) {
    return 'Trop de tentatives. Réessayez dans $min min.';
  }

  @override
  String get g6PinTitle => 'Code du passager';

  @override
  String get g6PinConfirm => 'Confirmer et démarrer';

  @override
  String get g6PinFourDigits => 'Saisissez 4 chiffres';

  @override
  String get g6PinNeeded =>
      'Le code du passager est nécessaire pour démarrer cette course.';

  @override
  String get g6AlertPaid => 'L’attente payante a commencé';

  @override
  String get g6AlertNoShow =>
      'Vous pouvez maintenant signaler l’absence du passager.';

  @override
  String g6StopFreeWait(Object min) {
    return 'Attente gratuite à l’arrêt : $min min';
  }

  @override
  String get g6PinBlocked =>
      'Trop de tentatives avec un code erroné. Appelez l’assistance Movera';

  @override
  String get g6PinNotNow =>
      'Le code se saisit une fois arrivé au point de prise en charge';

  @override
  String get g7RouteAsk => 'Le passager souhaite modifier l’itinéraire';

  @override
  String g7RouteEarnings(String earnings, String difference) {
    return 'Nouveau gain $earnings ($difference)';
  }

  @override
  String get g7RouteNewEarnings => 'Nouveau gain';

  @override
  String get g7RouteAccept => 'Accepter';

  @override
  String get g7RouteRefuse => 'Refuser';

  @override
  String get g7RouteChanged => 'Le passager a modifié l\'itinéraire.';

  @override
  String g7StopPrice(String perMin) {
    return 'Attente à un arrêt : $perMin/min';
  }

  @override
  String g7StopFree(int min, String perMin) {
    return '$min min gratuites à chaque arrêt, puis $perMin/min';
  }

  @override
  String g7MaxStops(int max) {
    return 'Vous pouvez ajouter au maximum $max arrêts.';
  }

  @override
  String g7RouteSecondsLeft(int seconds) {
    return '$seconds s pour répondre';
  }

  @override
  String get g7RouteNewDestination => 'Nouvelle destination';

  @override
  String g7RouteStops(int count, int max) {
    return 'Arrêts : $count (max $max)';
  }

  @override
  String get g7RouteAcceptedIsland => 'Nouvel itinéraire accepté';

  @override
  String get g7RouteRefusedIsland =>
      'Changement refusé. Continuez vers la première destination';

  @override
  String get g7RouteExpiredIsland =>
      'Pas de réponse à temps. L\'itinéraire reste le même';

  @override
  String get g7RouteWithdrawnIsland => 'Le passager a retiré le changement';

  @override
  String get g8LineTrip => 'Course';

  @override
  String get g8LinePickupPay => 'Rémunération d’approche';

  @override
  String get g8LineBonus => 'Bonus';

  @override
  String get g8LineTip => 'Pourboire';

  @override
  String get g8LineAdjustment => 'Modifié par Movera';

  @override
  String get g8YourShare => 'Votre part';

  @override
  String g8TipGot(String amount) {
    return 'Pourboire du passager : $amount';
  }

  @override
  String g8TipCash(String amount) {
    return 'Le passager vous donne $amount de pourboire en espèces.';
  }

  @override
  String g8RiderEndedCollect(String amount) {
    return 'Le passager a terminé la course. Encaissez $amount.';
  }

  @override
  String get g8PricedForDriven => 'Le prix correspond au trajet effectué.';

  @override
  String get g8BookedPriceStands =>
      'Le prix confirmé lors de la réservation reste applicable.';

  @override
  String get g8EndedEarly => 'Terminée plus tôt';

  @override
  String get g8RiderEnded => 'Le passager a terminé la course plus tôt.';

  @override
  String get g8DriverEnded =>
      'Le chauffeur a terminé la course avant la destination.';

  @override
  String get g8DebtLine => 'Anciens frais impayés (pour cette course-là)';

  @override
  String get g8Continue => 'Continuer';

  @override
  String g8StarLabel(int stars) {
    return '$stars étoile(s) sur 5';
  }

  @override
  String get accessibilitySavedOnPhone =>
      'Ces préférences sont enregistrées sur ce téléphone.';

  @override
  String get hearingComingSoon =>
      'Informer les passagers de votre audition arrive bientôt.';

  @override
  String get fixJob0DebtNote =>
      'Le passager avait des frais impayés d’un trajet précédent. Ils sont inclus dans le prix et vont à Movera.';

  @override
  String get historyMonthBack => 'Mois précédent';

  @override
  String get historyMonthNext => 'Mois suivant';

  @override
  String get n1Stop => '1 arrêt';

  @override
  String get notNow => 'Pas maintenant';

  @override
  String get scheduled => 'Programmées';

  @override
  String get recommendations => 'Recommandations';

  @override
  String get moveraWillUseAuthoritativeAccountStatus =>
      'Movera utilisera le statut officiel de votre compte. Cet écran ne devine ni la raison ni la date de déblocage.';

  @override
  String get showRoute => 'Afficher l’itinéraire';

  @override
  String get turnOffDestination => 'Désactiver la destination';

  @override
  String versionLatestVersion(Object latestVersion) {
    return 'Version $latestVersion';
  }

  @override
  String versionInstalled(String version) {
    return 'Installée : $version';
  }

  @override
  String get openingUpdateEllipsis => 'Ouverture de la mise à jour…';

  @override
  String get updating => 'MISE À JOUR';

  @override
  String get slideToOpen => 'GLISSEZ POUR OUVRIR';

  @override
  String get youStopGettingTripOffersUntil =>
      'Vous ne recevrez plus de demandes de course tant que vous serez hors ligne.';

  @override
  String get stayOnline => 'Rester en ligne';

  @override
  String restUntilTime(Object time) {
    return 'Pause jusqu’à $time';
  }

  @override
  String timeLeftToDrive(Object time) {
    return 'Encore $time de conduite';
  }

  @override
  String get paused => 'En pause';

  @override
  String untilTime(Object time) {
    return 'Jusqu’à $time';
  }

  @override
  String get skipExclusiveOffer => 'Ignorer cette offre exclusive';

  @override
  String get pleaseWait => 'Patientez';

  @override
  String get tapToAccept => 'Touchez ici';

  @override
  String get scheduledRide => 'Course programmée';

  @override
  String get matching => 'Attribution de la course en cours…';

  @override
  String get recenter => 'Recentrer';

  @override
  String get skipDemo => 'Passer la démo';

  @override
  String get retry => 'Réessayer';

  @override
  String get menu => 'Menu';

  @override
  String get searchDestination => 'Rechercher une destination';

  @override
  String get lastTrip => 'DERNIÈRE COURSE';

  @override
  String get rightNow => 'En ce moment';

  @override
  String get performance => 'Performance';

  @override
  String get latestWaybill => 'Dernière fiche de course';

  @override
  String get noneYet => 'Aucun pour l’instant';

  @override
  String get worked => 'Durée travaillée';

  @override
  String get leftBeforeRest => 'Temps restant avant la prochaine pause';

  @override
  String get restUntil => 'Pause jusqu’à';

  @override
  String get workLimit => 'Durée maximale de conduite';

  @override
  String get restAfterIt => 'Repos ensuite';

  @override
  String get suggestedBreak => 'Pause';

  @override
  String get today => 'Aujourd’hui';

  @override
  String get moveraRadar => 'Movera Radar';

  @override
  String get savedTripCouldNotBeOpened =>
      'Impossible d’ouvrir la course enregistrée.';

  @override
  String get unresolvedTrip => 'Course non clôturée';

  @override
  String get thisSavedTripIsOlderThan =>
      'Cette course enregistrée date de plus de six heures. Reprenez-la ou clôturez-la vous-même.';

  @override
  String get savedRouteCoordinatesAreUnavailableClose =>
      'Les coordonnées de l’itinéraire enregistré sont indisponibles. Clôturez cette course avant d’en accepter une autre.';

  @override
  String get resumeTrip => 'Reprendre la course';

  @override
  String get savedTripCouldNotBeClosed =>
      'Impossible de clôturer la course enregistrée.';

  @override
  String get savedTripCannotBeRead =>
      'Impossible de consulter la course enregistrée';

  @override
  String get savedTripCouldNotBeRead =>
      'Une course enregistrée est illisible. Clôturez-la pour passer en ligne.';

  @override
  String get review => 'Consulter';

  @override
  String get unreadableTripCouldNotBeClosed =>
      'Impossible de clôturer la course illisible.';

  @override
  String get openSavedTrip => 'Reprendre la course enregistrée';

  @override
  String get radar => 'Radar';

  @override
  String get tapForDetails => 'Appuyez pour afficher les détails';

  @override
  String get notActive => 'Inactif';

  @override
  String get tapToScan => 'Appuyez pour lancer la recherche';

  @override
  String get tapForAll => 'Voir toutes les courses';

  @override
  String get scanning => 'Recherche';

  @override
  String get retryNow => 'Réessayer maintenant';

  @override
  String get thisStopNeedsVerifiedMapLocation =>
      'La position de cet arrêt doit être confirmée sur la carte avant de déclarer l’arrivée.';

  @override
  String get locationUnavailableEnableLocationToConfirm =>
      'Position indisponible. Activez la localisation pour confirmer l’arrivée.';

  @override
  String get preciseLocationOff =>
      'La localisation précise est désactivée. Activez-la dans les paramètres pour afficher votre position et confirmer votre arrivée.';

  @override
  String get preciseLocationOffShort => 'Position exacte désactivée';

  @override
  String get locationUpdatingEllipsis => 'Mise à jour de la position…';

  @override
  String reasonTitle(Object title) {
    return 'Motif : $title';
  }

  @override
  String get onlyEndTripAfterYouHave =>
      'Ne terminez la course qu’une fois arrêté en lieu sûr, quand le passager peut descendre en sécurité.';

  @override
  String get thisTripCannotBeCancelledRight =>
      'Cette course ne peut pas être annulée pour l’instant.';

  @override
  String get now => 'Maintenant';

  @override
  String get turnExclusiveOffersOff => 'Désactiver les offres exclusives';

  @override
  String get turnExclusiveOffersOn => 'Activer les offres exclusives';

  @override
  String get paidByCard => 'Réglé par carte';

  @override
  String get routeProgress => 'Progression sur le trajet';

  @override
  String get unavailable => 'Indisponible';

  @override
  String pickingUpRiderName(Object riderName) {
    return 'En route pour prendre en charge $riderName';
  }

  @override
  String pickUpRiderName(Object riderName) {
    return 'Prendre en charge $riderName';
  }

  @override
  String paidWaitAtStopNumber(Object number) {
    return 'Temps d’attente facturé à l’arrêt $number';
  }

  @override
  String get paidWaitRunning => 'Attente facturée en cours';

  @override
  String get paidWaitNoShowAvailable =>
      'Attente facturée · absence du passager déclarable';

  @override
  String get toDropOff => 'Vers la destination';

  @override
  String get thenDropOff => 'Puis vers la destination';

  @override
  String youPickedUpRiderMinutesMin(Object minutes) {
    return 'Vous avez pris en charge le passager il y a $minutes min. Ne terminez la course que si elle est réellement finie.';
  }

  @override
  String get orTellUsWhatSHappening =>
      'Vous pouvez aussi nous décrire la situation.';

  @override
  String get whatIsHappeningQuestion => 'Que se passe-t-il ?';

  @override
  String get thanksThisIsSavedToTrip =>
      'Merci. Votre réponse a été enregistrée pour cette course.';

  @override
  String get moveraCouldNotBeAlerted => 'Impossible d’alerter Movera';

  @override
  String get moveraSafetyTeamAlerted =>
      'L’équipe de sécurité Movera a été prévenue.';

  @override
  String get tellUsInFewWords => 'Décrivez la situation en quelques mots';

  @override
  String recordingTime(Object time) {
    return 'Enregistrement $time';
  }

  @override
  String get savedOnlyOnThisPhone => 'enregistré uniquement sur ce téléphone';

  @override
  String get recordAudio => 'Lancer un enregistrement audio';

  @override
  String get onlyOnThisPhone => 'uniquement sur ce téléphone';

  @override
  String get notAvailableOnThisDevice => 'indisponible sur cet appareil';

  @override
  String get moveraRecordedThisTripAsCompleted =>
      'Movera a enregistré cette course comme terminée.';

  @override
  String get moveraCancelledThisTripStopIn =>
      'Movera a annulé cette course. Arrêtez-vous en lieu sûr avant de quitter cet écran.';

  @override
  String get moveraClosedThisTripStopIn =>
      'Movera a clôturé cette course. Arrêtez-vous en lieu sûr avant de quitter cet écran.';

  @override
  String get thisTripWasCancelledFromYour =>
      'Cette course a été annulée depuis votre compte.';

  @override
  String get thisPickupWasClosedBecauseRider =>
      'Cette prise en charge a été clôturée car le passager ne s’est pas présenté.';

  @override
  String get thisTripIsNoLongerActive => 'Cette course n’est plus active.';

  @override
  String get moveraGaveThisTripBackTo =>
      'Movera a remis cette course en attribution. Arrêtez-vous en lieu sûr avant de quitter cet écran.';

  @override
  String get toNextStop => 'Vers le prochain arrêt';

  @override
  String get onYourWay => 'Sur votre chemin';

  @override
  String get onThisRide => 'Pendant cette course';

  @override
  String get navigateWithGoogleMaps => 'Naviguer avec Google Maps';

  @override
  String get messageRider => 'Envoyer un message au passager';

  @override
  String get retryRoute => 'Recalculer l’itinéraire';

  @override
  String get routeUnavailableYourTripRemainsActive =>
      'Itinéraire indisponible. Votre course reste active.';

  @override
  String get shareTripRecordAudioGetHelp =>
      'Partager la course, enregistrer l’audio, obtenir de l’aide';

  @override
  String get shareTripGetHelp => 'Partager la course, obtenir de l’aide';

  @override
  String get whyAreYouCancellingNextTripQuestion =>
      'Pourquoi annulez-vous la prochaine course ?';

  @override
  String get whyAreYouEndingTripQuestion =>
      'Pourquoi terminez-vous la course ?';

  @override
  String get whyAreYouCancellingQuestion => 'Pourquoi annulez-vous ?';

  @override
  String get pickReasonThatFitsBest =>
      'Sélectionnez le motif le plus adapté à votre situation.';

  @override
  String get returnToRequests => 'Retour aux demandes';

  @override
  String get takeCashBeforeYouFinish =>
      'Encaissez les espèces avant de terminer.';

  @override
  String takeCashFromFirstBeforeYou(Object first) {
    return 'Encaissez les espèces de $first avant de terminer.';
  }

  @override
  String get notYet => 'Pas encore';

  @override
  String get to => 'VERS';

  @override
  String get openWaybill => 'Consulter la fiche de course';

  @override
  String get waybill => 'Fiche de course';

  @override
  String get thisStopHasNoFreeMinutes =>
      'Cet arrêt n’a pas de minutes gratuites. Toute l’attente est ajoutée au tarif.';

  @override
  String ruleForThisPickupRule(Object rule) {
    return 'Règle pour cette prise en charge : $rule';
  }

  @override
  String get openingMinutesStayInsideFare =>
      'Les premières minutes d’attente sont comprises dans le prix de la course.';

  @override
  String get waitTime => 'Temps d’attente';

  @override
  String perMinuteFormattedMin(Object perMinuteFormatted) {
    return '$perMinuteFormatted / min';
  }

  @override
  String youGetDriverShareWaitPercent(Object driverShareWaitPercent) {
    return 'Vous percevez $driverShareWaitPercent % des frais d’attente.';
  }

  @override
  String youGetDriverShareWaitPercent2(
    Object driverShareWaitPercent,
    Object driverShareNoShowPercent,
    Object driverNoShowFeeFormatted,
  ) {
    return 'Vous percevez $driverShareWaitPercent % des frais d’attente et $driverShareNoShowPercent % des frais de non-présentation du passager ($driverNoShowFeeFormatted).';
  }

  @override
  String get later => 'Plus tard';

  @override
  String get theseFirstMinutesAreAlreadyPart =>
      'Ces premières minutes sont déjà comprises dans le tarif.';

  @override
  String get waitTimeIsRunning => 'Décompte du temps d’attente en cours';

  @override
  String get payment => 'Paiement';

  @override
  String get lastWaybill => 'Dernière fiche de course';

  @override
  String get open => 'Ouvrir';

  @override
  String rateRider(Object rider) {
    return 'Noter $rider';
  }

  @override
  String get time => 'Heure';

  @override
  String get passenger => 'Passager';

  @override
  String get via => 'Via';

  @override
  String get to2 => 'À';

  @override
  String get licensePlate => 'Plaque d’immatriculation';

  @override
  String get passengerCapacity => 'Nombre de places';

  @override
  String get paidByPassenger => 'Payé par le passager';

  @override
  String get moveraFee => 'Frais Movera';

  @override
  String get roundToNearestWholeKronaIn =>
      '* Arrondir à la couronne entière la plus proche au taximètre.';

  @override
  String get samplePeriod => 'Période d’exemple';

  @override
  String get sampleDistance => 'Distance d’exemple';

  @override
  String get sample => 'Exemple';

  @override
  String get samplePickupStockholm => 'Prise en charge fictive (Stockholm)';

  @override
  String get sampleDropOffStockholm => 'Destination fictive (Stockholm)';

  @override
  String get pastRideRouteDriven => 'Itinéraire parcouru';

  @override
  String get pastRidePlannedRoute => 'Itinéraire prévu';

  @override
  String get pastRideRouteUnavailable => 'Itinéraire indisponible';

  @override
  String get paymentMethod => 'Moyen de paiement';

  @override
  String get settledInYourNextPayout =>
      'Réglé lors de votre prochain versement';

  @override
  String get previous => 'Précédentes';

  @override
  String get last7Days => '7 derniers jours';

  @override
  String get loadingRideHistoryEllipsis => 'Chargement de l’historique…';

  @override
  String get online => 'En ligne';

  @override
  String get rides => 'Courses';

  @override
  String get latestRides => 'Dernières courses';

  @override
  String viewAllVisibleRideCountRides(Object visibleRideCount) {
    return 'Voir les $visibleRideCount courses';
  }

  @override
  String periodRidesRidesInPeriodLabel(Object periodRides, Object periodLabel) {
    return '$periodRides courses · $periodLabel';
  }

  @override
  String get week => 'Semaine';

  @override
  String get month => 'Mois';

  @override
  String get recordedFares => 'Gains enregistrés';

  @override
  String get tipsAndFees => 'Pourboires et frais';

  @override
  String get notAvailable => 'Indisponible';

  @override
  String get otherEarnings => 'Autres gains';

  @override
  String otherEarningsTripsLengthCash(Object tripsLength) {
    return 'Autres gains · $tripsLength en espèces';
  }

  @override
  String get totalYouOweMovera => 'Total dû à Movera';

  @override
  String get totalMoveraOwesYou => 'Total que Movera vous doit';

  @override
  String get totalBalance => 'Solde total';

  @override
  String get settledInYourNextPayout2 =>
      'Réglé lors de votre prochain versement.';

  @override
  String get notifications => 'Notifications';

  @override
  String get work => 'TRAVAIL';

  @override
  String get scheduledRides => 'Courses programmées';

  @override
  String get reservationsAndAcceptedTrips =>
      'Réservations et courses acceptées';

  @override
  String get promotions => 'Promotions';

  @override
  String get messagesAndSupportTickets => 'Messages et demandes d’assistance';

  @override
  String get settings => 'Paramètres';

  @override
  String sampleRating(Object rating) {
    return 'Note d’exemple $rating';
  }

  @override
  String get pending => 'En attente';

  @override
  String get soundVoice => 'Son et voix';

  @override
  String get savingPreferencesEllipsis => 'Enregistrement des préférences…';

  @override
  String get localDemoPreferencesSavedOnThis =>
      'Préférences de démo locales — enregistrées sur cet appareil ; les effets sont des aperçus.';

  @override
  String get volume => 'Volume';

  @override
  String get playsEvenWhenPhoneIsSilent =>
      'Même quand le téléphone est en silencieux';

  @override
  String get voice => 'Voix';

  @override
  String get voiceNavigation => 'Navigation vocale';

  @override
  String get spokenTurnsWhileYouDrive =>
      'Indications vocales pendant la conduite';

  @override
  String get readRiderMessages => 'Lire les messages du passager';

  @override
  String get readsNewChatMessagesAloud =>
      'Lit à voix haute les nouveaux messages';

  @override
  String get testAlerts => 'Tester les alertes';

  @override
  String get testVoice => 'Tester la voix';

  @override
  String get playingAlertSoundMock => 'Lecture du son d’alerte (simulation)';

  @override
  String get playingVoiceSoundMock => 'Lecture de la voix (simulation)';

  @override
  String get tellRidersIfYouAreDeaf =>
      'Indiquez aux passagers si vous êtes sourd ou malentendant.';

  @override
  String get screenFlashesWhenRequestArrives =>
      'L’écran clignote à l’arrivée d’une demande.';

  @override
  String get vibrationForRequests => 'Vibration pour les demandes';

  @override
  String get unavailableInDemo => 'Indisponible en démo';

  @override
  String get language => 'Langue';

  @override
  String get trustedContact => 'Contact de confiance';

  @override
  String get trustedContactsStayOnThisDevice =>
      'Les contacts de confiance restent sur cet appareil. Appeler ouvre votre clavier d’appel.';

  @override
  String get name => 'Nom';

  @override
  String get relation => 'Lien';

  @override
  String get savingContactEllipsis => 'Enregistrement du contact…';

  @override
  String get saveContact => 'Enregistrer le contact';

  @override
  String get recentPayouts => 'Versements récents';

  @override
  String get seeAll => 'Tout voir';

  @override
  String get previewOnly => 'Aperçu uniquement';

  @override
  String get notSet => 'Non défini';

  @override
  String get priority => 'Prioritaire';

  @override
  String labelUnavailableInDemo(Object label) {
    return '$label — indisponible en démo';
  }

  @override
  String get routeUpdated => 'Itinéraire mis à jour';

  @override
  String get paidWaiting => 'Attente payante';

  @override
  String nearValue(Object value) {
    return 'Proche : $value';
  }

  @override
  String trafficAheadValueMin(Object value) {
    return 'Trafic devant · +$value min';
  }

  @override
  String get tollAhead => 'Péage devant';

  @override
  String get lateEtaReassignedTitle => 'Course confiée à un autre chauffeur';

  @override
  String lateEtaReassignedNote(String time, int minutes) {
    return 'Course confiée à un autre chauffeur — vous arriveriez à la prise en charge de $time avec environ $minutes min de retard.';
  }

  @override
  String get languageTitle => 'Langue';

  @override
  String get languageZoneDefault => 'Langue par défaut de votre zone';

  @override
  String get languageSaveFailed => 'Langue non enregistrée. Réessayez.';

  @override
  String get tomorrow => 'Demain';

  @override
  String get todayCaps => 'AUJOURD’HUI';

  @override
  String get statusRest => 'REPOS';

  @override
  String get statusHold => 'BLOQUÉ';

  @override
  String whenInMinutes(Object minutes) {
    return 'Dans $minutes min';
  }

  @override
  String whenInHours(Object hours) {
    return 'Dans $hours h';
  }

  @override
  String whenToday(Object time) {
    return 'Aujourd’hui $time';
  }

  @override
  String whenTomorrow(Object time) {
    return 'Demain $time';
  }

  @override
  String get menuOnline => 'EN LIGNE';

  @override
  String get menuOffline => 'HORS LIGNE';

  @override
  String get menuReady => 'PRÊT';

  @override
  String get menuPending => 'EN ATTENTE';

  @override
  String get ok => 'OK';

  @override
  String tripsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courses',
      one: '$count course',
    );
    return '$_temp0';
  }

  @override
  String stopsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arrêts',
      one: '$count arrêt',
    );
    return '$_temp0';
  }

  @override
  String get licensePlateNumber => 'Numéro d’immatriculation';

  @override
  String get termsOfUse => 'Conditions d’utilisation';

  @override
  String get privacyPolicy => 'Politique de confidentialité';

  @override
  String get verificationUnavailableDemo =>
      'La vérification n’est pas disponible dans cette démo.';

  @override
  String get welcomeBackRiding => 'Bon retour ! C’est parti';

  @override
  String get socialSignInNeedsService =>
      'La connexion avec Apple ou Google nécessite le service de compte.';

  @override
  String get todayLower => 'aujourd’hui';

  @override
  String get tomorrowLower => 'demain';

  @override
  String get youCanGoOnlineNow => 'Vous pouvez passer en ligne.';

  @override
  String get uploadNew => 'Importer un nouveau';

  @override
  String get vehicle => 'Véhicule';

  @override
  String get reminder => 'Rappel';

  @override
  String get laterLower => 'plus tard';

  @override
  String get route => 'Itinéraire';

  @override
  String tomorrowAtClock(String clock) {
    return 'demain $clock';
  }

  @override
  String get subject => 'Objet';

  @override
  String get tellUsWhatHappened => 'Dites-nous ce qui s’est passé';

  @override
  String get preview => 'Aperçu';

  @override
  String get vehicles => 'Véhicules';

  @override
  String get year => 'Année';

  @override
  String get make => 'Marque';

  @override
  String get searchByMake => 'Rechercher par marque';

  @override
  String get model => 'Modèle';

  @override
  String get searchByModel => 'Rechercher par modèle';

  @override
  String get selectEllipsis => 'Choisir…';

  @override
  String get requiredMark => '* Obligatoire';

  @override
  String get takingPhoto => 'Prise de la photo…';

  @override
  String get takePhoto => 'Prendre une photo';

  @override
  String get waybillLocalDemo => 'Démo locale';

  @override
  String get waybillDemoRadar => 'Radar de démo';

  @override
  String get vehicleDataUnavailable => 'Données du véhicule indisponibles';

  @override
  String positionOfCount(int position, int count) {
    return '$position sur $count';
  }

  @override
  String get moveraDriver => 'Movera Chauffeur';

  @override
  String get legalPrivacyBody =>
      'Movera Driver utilise la localisation et les données de course et de véhicule pour attribuer les courses, afficher les itinéraires et conserver une fiche de course sur cet appareil.\n\nLes versions de démo gardent ces informations en mémoire sur le téléphone. Rien n’est vendu à des annonceurs. Vous pouvez vous déconnecter à tout moment depuis Profil.\n\nUne fois un vrai serveur connecté, les mêmes écrans utiliseront ce texte jusqu’à la publication d’une version signée.';

  @override
  String get legalTermsBody =>
      'Vous vous engagez à conduire uniquement avec un permis et une assurance valides et un véhicule conforme aux documents de cette application.\n\nLes offres Radar vont au premier qui les prend. Accepter une autre course pendant un trajet est facultatif. Terminer une course crée une fiche de course que vous pouvez rouvrir depuis l’accueil.\n\nMovera peut suspendre un compte de démo qui utilise abusivement les outils de sécurité ou les appels aux secours.\n\nRapports de plantage et d’erreur : quand l’application plante ou affiche une erreur, elle envoie automatiquement un rapport à Movera pour que nous puissions corriger le problème : l’erreur, l’endroit de l’application où elle s’est produite, la version, la plateforme et l’heure. Les noms, numéros de téléphone, adresses e-mail, adresses et positions sont retirés avant que le rapport ne quitte votre appareil. Les rapports sont conservés 30 jours.';

  @override
  String get privacyPolicyTitle => 'Politique de confidentialité';

  @override
  String get termsOfService => 'Conditions d’utilisation';

  @override
  String get myBank => 'Ma banque';

  @override
  String get logOut => 'Se déconnecter';

  @override
  String get stay => 'Rester';

  @override
  String minutesAgo(int minutes) {
    return 'il y a $minutes min';
  }

  @override
  String get yesterday => 'Hier';

  @override
  String get logsPreview => 'Aperçu du journal de conduite';

  @override
  String get logsSampleNotLive =>
      'Données de temps de conduite d’exemple · pas en direct';

  @override
  String get logsSampleWeek => 'Semaine d’exemple';

  @override
  String get monday => 'Lundi';

  @override
  String get tuesday => 'Mardi';

  @override
  String get wednesday => 'Mercredi';

  @override
  String get thursday => 'Jeudi';

  @override
  String logsOnlineFromTo(String from, String to) {
    return 'En ligne $from – $to';
  }

  @override
  String get logsSampleOnlineState => 'État en ligne d’exemple';

  @override
  String get logsDemoCompliance =>
      'Texte de conformité de démo uniquement. Les limites de conduite et de pause ne sont pas reliées au compte ni aux données réglementaires.';

  @override
  String get notYourRealRateYet => 'ce n’est pas encore votre vrai taux';

  @override
  String get tripsConfirmed => 'Courses confirmées';

  @override
  String get sampleNumbersNotReal =>
      'Chiffres d’exemple pour cet aperçu, pas votre vrai taux.';

  @override
  String get moreInformation => 'Plus d’informations';

  @override
  String get view => 'Voir';

  @override
  String get selectCountry => 'Choisir un pays';

  @override
  String get searchCountry => 'Rechercher un pays';

  @override
  String moveWithin100MOfPickup(int meters) {
    return 'Approchez-vous à moins de $meters m du point de prise en charge pour confirmer l’arrivée.';
  }

  @override
  String moveWithin100MOfStop(int meters) {
    return 'Approchez-vous à moins de $meters m de l’arrêt pour confirmer l’arrivée.';
  }

  @override
  String get recordAudioStarting => 'démarrage…';

  @override
  String get photoTooLargeForDevice =>
      'La photo est trop volumineuse pour être conservée sur cet appareil.';

  @override
  String get photoStorageFull =>
      'Le stockage des photos sur cet appareil est plein. Supprimez d’abord les photos d’un autre véhicule.';

  @override
  String get paymentCard => 'Carte';

  @override
  String get offersBadge => 'OFFRES';

  @override
  String get locationNotAllowed =>
      'Movera ne voit pas votre position : aucune course ne peut vous parvenir.';

  @override
  String get locationBlockedSettings =>
      'La localisation est bloquée pour Movera. Autorisez-la dans les paramètres pour recevoir des courses.';

  @override
  String get myFleet => 'Ma flotte';

  @override
  String get notifCouldNotLoad => 'Impossible de charger vos notifications.';

  @override
  String get notifNone =>
      'Pas encore de notification. Les invitations de flotte et les réponses s’affichent ici.';

  @override
  String get notifTitle => 'Notifications';

  @override
  String get notifSectionNew => 'Nouveau';

  @override
  String get notifSectionEarlier => 'Plus tôt';

  @override
  String get notifYesterday => 'Hier';

  @override
  String get notifEmptyTrips => 'Pas encore de notification de course.';

  @override
  String get notifEmptyMoney => 'Rien sur votre argent aujourd’hui.';

  @override
  String get notifEmptyAccount => 'Aucune notification sur votre compte.';

  @override
  String get notifEmptyMessages => 'Pas encore de message de Movera.';

  @override
  String get notifPageFailed => 'Impossible de charger plus de notifications.';

  @override
  String get supportClosedByMovera =>
      'Fermé par Movera. Vous ne pouvez plus répondre ici.';

  @override
  String get message => 'Message';

  @override
  String get swTripStatusDraft => 'Brouillon';

  @override
  String get swTripStatusQuoted => 'Devis établi';

  @override
  String get swTripStatusRequested => 'Demandée';

  @override
  String get swTripStatusSearching => 'En recherche';

  @override
  String get swTripStatusOffered => 'Proposée';

  @override
  String get swTripStatusAccepted => 'Acceptée';

  @override
  String get swTripStatusDriverToPickup =>
      'Chauffeur en route vers le lieu de prise en charge';

  @override
  String get swTripStatusArrived => 'Chauffeur arrivé';

  @override
  String get swTripStatusRiderOnboard => 'Passager à bord';

  @override
  String get swTripStatusInTrip => 'En course';

  @override
  String get swTripStatusApproachingDropoff => 'Approche de la destination';

  @override
  String get swTripStatusCompleted => 'Terminée';

  @override
  String get swTripStatusCancelledByRider => 'Annulée par le passager';

  @override
  String get swTripStatusCancelledByDriver => 'Annulée par le chauffeur';

  @override
  String get swTripStatusCancelledByAdmin => 'Annulée par un administrateur';

  @override
  String get swTripStatusCancelledBySystem => 'Annulée par le système';

  @override
  String get swTripStatusNoShow => 'Absence du passager';

  @override
  String get swTripStatusExpired => 'Expirée';

  @override
  String get swTripStatusFailed => 'Échec';

  @override
  String get swDriverAccountStatusPending => 'En attente';

  @override
  String get swDriverAccountStatusActive => 'Actif';

  @override
  String get swDriverAccountStatusOnHold => 'En cours de validation';

  @override
  String get swDriverAccountStatusSuspended => 'Suspendu';

  @override
  String get swDriverOnlineStatusOffline => 'Hors ligne';

  @override
  String get swDriverOnlineStatusGoingOnline => 'Passage en ligne';

  @override
  String get swDriverOnlineStatusOnline => 'En ligne';

  @override
  String get swDriverOnlineStatusOnTrip => 'En course';

  @override
  String get swDriverOnlineStatusSuspended => 'Suspendu';

  @override
  String get swPaymentStatusPending => 'En attente';

  @override
  String get swPaymentStatusAuthorized => 'Autorisé';

  @override
  String get swPaymentStatusCaptured => 'Encaissé';

  @override
  String get swPaymentStatusFailed => 'Échec';

  @override
  String get swPaymentStatusRefunded => 'Remboursé';

  @override
  String get swPaymentStatusPartiallyRefunded => 'Partiellement remboursé';

  @override
  String get swFeeStatusPaid => 'Payés';

  @override
  String get swFeeStatusOwed => 'Dus';

  @override
  String get swFeeStatusWaived => 'Remis';

  @override
  String get swPayoutStatusPending => 'En attente';

  @override
  String get swPayoutStatusPaid => 'Versé';

  @override
  String get swDocumentStatusNeeded => 'Requis';

  @override
  String get swDocumentStatusInReview => 'En vérification';

  @override
  String get swDocumentStatusApproved => 'Approuvé';

  @override
  String get swDocumentStatusRejected => 'Refusé';

  @override
  String get swDocumentStatusExpired => 'Expiré';

  @override
  String get swDocumentStatusExpiring => 'Expire bientôt';

  @override
  String get swDocumentStatusMissing => 'Manquant';

  @override
  String get swDocumentStatusWaitingForMovera => 'En attente de Movera';

  @override
  String get swTicketStatusOpen => 'Ouvert';

  @override
  String get swTicketStatusPending => 'En attente';

  @override
  String get swTicketStatusResolved => 'Résolu';

  @override
  String get swTicketStatusClosed => 'Fermé';

  @override
  String get swVehicleReviewStatusInReview => 'En vérification';

  @override
  String get swVehicleReviewStatusApproved => 'Approuvé';

  @override
  String get swVehicleReviewStatusRejected => 'Refusé';

  @override
  String get swOfferStatusOpen => 'Ouverte';

  @override
  String get swOfferStatusClaimed => 'Prise';

  @override
  String get swOfferStatusClaimedElsewhere => 'Prise par un autre chauffeur';

  @override
  String get swOfferStatusDeclined => 'Refusée';

  @override
  String get swOfferStatusExpired => 'Expirée';

  @override
  String get swOfferStatusWithdrawn => 'Retirée';

  @override
  String get swRatingStatusNotRequested => 'Non demandée';

  @override
  String get swRatingStatusPending => 'En attente';

  @override
  String get swRatingStatusSubmitted => 'Envoyée';

  @override
  String get swRatingStatusSkipped => 'Ignorée';

  @override
  String get pushAskTitle =>
      'Recevoir les avis quand l’application est fermée ?';

  @override
  String get pushAskBody =>
      'Movera vous prévient quand un document va expirer, quand Movera a vérifié vos documents ou votre voiture, des invitations de flotte et des messages des passagers. Vous pouvez désactiver cela à tout moment dans les paramètres du navigateur ou du téléphone.';

  @override
  String get pushAskAllow => 'Activer';

  @override
  String get pushAskLater => 'Plus tard';

  @override
  String get locationRequired => 'Activez la localisation pour passer en ligne';

  @override
  String get locationOpenSettings => 'Ouvrir les paramètres';

  @override
  String get setOfflineLine =>
      'Vous avez été mis hors ligne. Appuyez pour repasser en ligne.';

  @override
  String get outsideAreaTitle =>
      'Vous n\'êtes pas autorisé à conduire dans cette zone';

  @override
  String outsideAreaBody(String zones) {
    return 'Vous ne recevrez aucune course ici. Retournez dans $zones pour recevoir des courses.';
  }

  @override
  String get outsideAreaOk => 'OK';

  @override
  String get legalCouldNotLoad =>
      'Impossible de charger le texte. Vérifiez la connexion et réessayez.';

  @override
  String get soundOffNotice =>
      'Le son est coupé – vous risquez de manquer des offres';

  @override
  String get soundOffTapToAllow => 'Touchez pour autoriser le son';

  @override
  String get navigationApp => 'Application de navigation';

  @override
  String get navigationAppHint =>
      'S’ouvre depuis le bouton carte pendant une course';

  @override
  String get navigateWithWaze => 'Naviguer avec Waze';

  @override
  String get wazeIsUnavailable => 'Waze est indisponible.';

  @override
  String get navigationAppSaveFailed =>
      'Application de navigation non enregistrée. Réessayez.';

  @override
  String get suspendedShortBody =>
      'Votre compte est temporairement suspendu. Contactez l’assistance.';

  @override
  String get previewBanner => 'Aperçu';

  @override
  String get previewNotSent => 'Aperçu – non envoyé';

  @override
  String get swPayoutStatusPendingApproval => 'En attente d’approbation';

  @override
  String get statusStripOnline => 'Vous êtes en ligne';

  @override
  String get goOfflineAfterTrip => 'Passer hors ligne après cette course';

  @override
  String get goingOfflineAfterTrip => 'Hors ligne après cette course';

  @override
  String get goingOfflineUndo => 'Annuler';

  @override
  String get offlineReasonAfterTrip =>
      'Vous êtes passé hors ligne après votre course';

  @override
  String get nextTripsSwitchFailed =>
      'Impossible de modifier les courses suivantes. Réessayez.';

  @override
  String guestOfName(String name) {
    return 'Invité de $name';
  }

  @override
  String guestSpokenLabel(String guest, String name) {
    return '$guest, invité de $name';
  }

  @override
  String get homeRowCarPhotos => 'Photos de la voiture';

  @override
  String get homeRowNotVerified => 'Non vérifié';

  @override
  String get homeRowEmailForApproval => 'C’est nécessaire pour l’approbation.';

  @override
  String get homeRowNotApproved => 'Refusé';

  @override
  String get homeRowMoveraChecks => 'Movera le vérifie';

  @override
  String homeRowExpires(String when) {
    return 'Expire $when';
  }

  @override
  String get homeRowNoFleet => 'Vous n’êtes dans aucune flotte';

  @override
  String get homeRowInvited => 'Vous a invité';

  @override
  String get homeRowDebt => 'Dette envers Movera';

  @override
  String homeRowOwes(String owed, String limit) {
    return '$owed (limite $limit)';
  }

  @override
  String get homeRowOwesDetail =>
      'Vous ne recevez plus de courses payées à bord tant que vous n’avez pas payé Movera.';

  @override
  String get homeRowToDo => 'À régler';

  @override
  String get homeRowChoose => 'Choisir';

  @override
  String get liveShareSwitch => 'Partager ma position';

  @override
  String liveDriverShareBody(String rider) {
    return '$rider vous voit sur la carte.';
  }

  @override
  String get liveDriverPrivacyNote =>
      'Votre position est envoyée uniquement à votre passager jusqu\'à la prise en charge et n\'est pas enregistrée.';

  @override
  String liveRiderSharing(String rider, String meters) {
    return '$rider partage sa position (à $meters m de la prise en charge)';
  }

  @override
  String liveRiderLive(String rider) {
    return '$rider · en direct';
  }

  @override
  String creditCollectLine(String cash, String credit) {
    return 'Encaissez $cash. Movera paie $credit du prix pour le passager.';
  }

  @override
  String get creditReceiptFare => 'Prix TTC';

  @override
  String get creditPromotionLine => 'Promotion Movera';

  @override
  String get creditReceiptPaidToDriver => 'Payé au chauffeur';

  @override
  String creditLedgerLine(String trip) {
    return 'Promotion payée par Movera pour le compte du passager, partie du prix de la course $trip';
  }

  @override
  String get creditWalletPart => 'Payé par le portefeuille du passager';

  @override
  String get creditYouEarn => 'Vous gagnez';

  @override
  String creditPaidInWeeklyPayout(String credit) {
    return 'Movera règle $credit dans votre virement hebdomadaire.';
  }

  @override
  String get creditOfflineFixed =>
      'Hors ligne · montant fixé au début de la course';

  @override
  String get creditNeedsServer =>
      'Pas de connexion. Le serveur doit confirmer le montant avant de terminer la course.';

  @override
  String get creditWalletPaidOut => 'Payé dans votre virement hebdomadaire.';

  @override
  String islandRadarOffers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count offres · radar',
      one: '1 offre · radar',
    );
    return '$_temp0';
  }

  @override
  String get islandOnline => 'Radar en ligne';

  @override
  String get islandOffline => 'Radar hors ligne';

  @override
  String get islandRiderCancelled => 'Le passager a annulé';

  @override
  String get islandRiderEndedTrip => 'Le passager a terminé';

  @override
  String get islandTripRemoved => 'Course retirée par Movera';

  @override
  String islandCancelFee(Object amount) {
    return '+$amount';
  }

  @override
  String get islandCancelNoFee => 'sans frais';

  @override
  String islandReservationCancelled(Object time) {
    return '$time annulée';
  }

  @override
  String get islandMatching => 'Attribution…';

  @override
  String get islandMatched => 'Course attribuée';

  @override
  String get islandTakenByOther => 'Prise par un autre chauffeur';

  @override
  String get islandTripUnavailable => 'Course indisponible';

  @override
  String get islandNoConnection => 'Pas de connexion';

  @override
  String get islandContactSupport => 'Contacter l’assistance';

  @override
  String get islandAccountOnHold => 'Compte suspendu · Contacter l’assistance';

  @override
  String get islandAccountNotActive => 'Compte inactif · Finir l’inscription';

  @override
  String get islandNewReservation => 'Nouvelle réservation';

  @override
  String get islandExclusiveRide => 'Course exclusive';

  @override
  String get islandExclusiveReservation => 'Réservation exclusive';

  @override
  String get islandReservationAccepted => 'Réservation acceptée';

  @override
  String islandReservationAcceptedAt(Object time) {
    return 'Acceptée · prise en charge $time';
  }

  @override
  String get islandNoLongerAvailable => 'Plus disponible';

  @override
  String get islandAssignedByMovera => 'Attribuée par Movera';

  @override
  String get islandAssignmentAccepted => 'Course programmée acceptée';

  @override
  String get islandAssignmentNotAccepted => 'Attribution non acceptée';

  @override
  String islandPickupIn(Object time, Object left) {
    return 'Prise en charge $time dans $left';
  }

  @override
  String islandGoOnlineFor(Object time) {
    return 'Passez en ligne pour $time';
  }

  @override
  String islandLeaveNow(Object time) {
    return 'Partez pour $time';
  }

  @override
  String islandHeadToPickup(Object time) {
    return 'En route pour $time';
  }

  @override
  String get islandGivenToBackup => 'Confiée à un chauffeur de secours';

  @override
  String islandLateReassigned(Object minutes) {
    return 'Réattribuée · $minutes min de retard';
  }

  @override
  String get islandCashOn => 'Courses en espèces activées';

  @override
  String get islandCashOff => 'Courses en espèces désactivées';

  @override
  String islandOfflineMissed(Object count) {
    return 'Hors ligne : $count offres manquées';
  }

  @override
  String islandDrivingLeft(Object minutes) {
    return 'Encore $minutes min de conduite';
  }

  @override
  String islandRestUntil(Object time) {
    return 'Pause jusqu’à $time';
  }

  @override
  String get islandRestOver => 'Repos terminé';

  @override
  String islandDocumentExpires(Object document, Object when) {
    return '$document expire $when';
  }

  @override
  String islandDocumentExpired(Object document) {
    return '$document expiré';
  }

  @override
  String get islandDocumentInReview => 'Nouveau document en vérification';

  @override
  String get islandDocumentApproved => 'Document approuvé';

  @override
  String islandHighDemand(Object area) {
    return 'Forte demande · $area';
  }

  @override
  String get islandScheduledPaused => 'Courses programmées en pause';

  @override
  String get islandSavedTripOpen => 'Course enregistrée ouverte';

  @override
  String get islandNewerTripKept => 'Course plus récente conservée';

  @override
  String get islandRecordSetAside => 'Course mise de côté';

  @override
  String get islandRecoveryFailed => 'Échec de la récupération';

  @override
  String get islandTripNotClosed => 'Course non clôturée';

  @override
  String get islandCloseSavedTrip => 'Clôturer la course enregistrée';

  @override
  String get islandSeeEarnings => 'Touchez pour voir vos gains';

  @override
  String get islandDestinationsUsed => 'Destinations du jour épuisées';

  @override
  String get islandDestinationOff => 'Mode destination indisponible ici';

  @override
  String get islandDestinationEnded => 'Mode destination terminé';

  @override
  String get mapUnavailable =>
      'Carte indisponible. Vérifiez votre connexion, puis rouvrez Movera.';

  @override
  String get orbMatch => 'PRENDRE';

  @override
  String get orbWait => 'ATTENTE';

  @override
  String get orbOff => 'ARRÊT';

  @override
  String get orbOn => 'MARCHE';

  @override
  String get orbNew => 'NOUVEAU';

  @override
  String get orbLive => 'ACTIF';

  @override
  String get orbPaused => 'PAUSE';

  @override
  String get orbStarting => 'DÉMARRAGE';

  @override
  String get orbGo => 'Go';

  @override
  String get orbGoOn => 'ON';

  @override
  String get orbGoOff => 'OFF';

  @override
  String get quickHistory => 'Historique';

  @override
  String get navArrived => 'ARRIVÉ';

  @override
  String get navNear => 'PROCHE';

  @override
  String get navNow => 'ICI';

  @override
  String get navArrive => 'Arrivée';

  @override
  String get navHeadOut => 'Partez';

  @override
  String get navKeepLeft => 'Serrez à gauche';

  @override
  String get navKeepRight => 'Serrez à droite';

  @override
  String get navTunnelAhead => 'Tunnel à venir';

  @override
  String get navTollRoadAhead => 'Route à péage à venir';

  @override
  String get navContinueStraight => 'Continuez tout droit';

  @override
  String get navContinue => 'Continuez';

  @override
  String get navRoundabout => 'Rond-point';

  @override
  String navRoundaboutExit(String exit) {
    return 'Rond-point, sortie $exit';
  }

  @override
  String get navRoundaboutUTurn => 'Rond-point, demi-tour';

  @override
  String navRoundaboutUTurnExit(String exit) {
    return 'Rond-point, demi-tour · sortie $exit';
  }

  @override
  String navSignedExit(String exit) {
    return 'Sortie $exit';
  }

  @override
  String navSignedExitTowards(String exit, String place) {
    return 'Sortie $exit · $place';
  }

  @override
  String get navExitLeft => 'Sortez à gauche';

  @override
  String get navExitRight => 'Sortez à droite';

  @override
  String get navTakeExit => 'Prenez la sortie';

  @override
  String get navRampOnto => 'Prenez la bretelle vers';

  @override
  String get navRampLeft => 'Prenez la bretelle à gauche';

  @override
  String get navRampRight => 'Prenez la bretelle à droite';

  @override
  String get navRamp => 'Prenez la bretelle';

  @override
  String get navMergeLeft => 'Insérez-vous à gauche';

  @override
  String get navMergeRight => 'Insérez-vous à droite';

  @override
  String get navMerge => 'Insérez-vous';

  @override
  String get navForkLeft => 'À l’embranchement, allez à gauche';

  @override
  String get navForkRight => 'À l’embranchement, allez à droite';

  @override
  String get navContinueAtFork => 'Continuez à l’embranchement';

  @override
  String get navTurnLeft => 'Tournez à gauche';

  @override
  String get navTurnRight => 'Tournez à droite';

  @override
  String get navEndOfRoad => 'Fin de la route';

  @override
  String get navUTurn => 'Demi-tour';

  @override
  String get navSharpLeft => 'Tournez franchement à gauche';

  @override
  String get navSharpRight => 'Tournez franchement à droite';

  @override
  String get navSlightLeft => 'Tournez légèrement à gauche';

  @override
  String get navSlightRight => 'Tournez légèrement à droite';

  @override
  String get navDistanceNow => 'maintenant';

  @override
  String navMeters(String meters) {
    return '$meters m';
  }

  @override
  String navKilometers(String km) {
    return '$km km';
  }

  @override
  String get navDecimalMark => ',';

  @override
  String navInDistance(String distance) {
    return 'dans $distance';
  }

  @override
  String navActionIn(String action, String distance) {
    return '$action dans $distance';
  }

  @override
  String navActionNow(String action) {
    return '$action maintenant';
  }

  @override
  String navActionFor(String action, String distance) {
    return '$action sur $distance';
  }

  @override
  String navOnto(String action, String road) {
    return '$action sur $road';
  }

  @override
  String get navArriveAtDestination => 'Vous êtes arrivé à destination';

  @override
  String navHeadOutOn(String road) {
    return 'Partez sur $road';
  }

  @override
  String navContinueOn(String road) {
    return 'Continuez sur $road';
  }

  @override
  String get navRoundaboutContinue => 'Au rond-point, continuez';

  @override
  String navRoundaboutTakeExit(String exit) {
    return 'Au rond-point, prenez la sortie $exit';
  }

  @override
  String get navExitOnLeft => 'Prenez la sortie à gauche';

  @override
  String get navExitOnRight => 'Prenez la sortie à droite';

  @override
  String get navEndTurnLeft => 'Au bout de la route, tournez à gauche';

  @override
  String get navEndTurnRight => 'Au bout de la route, tournez à droite';

  @override
  String get navAtEndOfRoad => 'Au bout de la route';

  @override
  String get navMakeUTurn => 'Faites demi-tour';

  @override
  String navUseLeftLanes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Prenez les $count voies de gauche',
      one: 'Prenez la voie de gauche',
    );
    return '$_temp0';
  }

  @override
  String navUseRightLanes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Prenez les $count voies de droite',
      one: 'Prenez la voie de droite',
    );
    return '$_temp0';
  }

  @override
  String navUseMiddleLanes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Prenez les $count voies du milieu',
      one: 'Prenez la voie du milieu',
    );
    return '$_temp0';
  }

  @override
  String navTowards(String place) {
    return 'direction $place';
  }

  @override
  String get navToDestination => 'Vers la destination';

  @override
  String navExitSemantics(String cue, String exit) {
    return '$cue, sortie $exit';
  }

  @override
  String get navPickupAhead => 'Prise en charge juste devant';

  @override
  String get navDropOffAhead => 'Destination à proximité';

  @override
  String navPointAhead(String point) {
    return '$point juste devant';
  }

  @override
  String get navToPickup => 'Naviguer vers la prise en charge';

  @override
  String navToPoint(String point) {
    return 'Naviguer vers $point';
  }

  @override
  String get navDropOffLower => 'destination';

  @override
  String get navWaitingForRider => 'En attente du passager';

  @override
  String get navRouteUpdating => 'Itinéraire en cours de mise à jour…';

  @override
  String get navRouteRecalculating => 'Recalcul de l’itinéraire…';

  @override
  String get navRouteUnavailableRetry => 'Itinéraire indisponible — réessayez';

  @override
  String get navRouteUnavailableLocation =>
      'Itinéraire indisponible — vérifiez la localisation';

  @override
  String get destChooseOneAddress => 'Choisissez une adresse';

  @override
  String get destTripsInYourDirection => 'Courses dans votre direction';

  @override
  String get destMoveraPrioritizes =>
      'Movera donnera la priorité aux demandes qui vous rapprochent de cette adresse.';

  @override
  String get destAddAddress => 'Ajouter une adresse de destination';

  @override
  String get destSuggestedAddresses => 'Adresses suggérées';

  @override
  String get destResults => 'Résultats';

  @override
  String get destNoAddressFound => 'Aucune adresse trouvée';

  @override
  String get destTryAnother =>
      'Essayez une autre rue, un autre lieu ou une autre zone.';

  @override
  String get destFastestRoute =>
      'Itinéraire le plus rapide vers votre destination';

  @override
  String destOnlyTripsYourWay(String place) {
    return 'Vous recevez toutes les courses ; celles dans votre direction sont marquées « Sur votre chemin ».';
  }

  @override
  String destArriveBy(String time) {
    return 'Arrivée vers $time';
  }

  @override
  String get destConfirm => 'Confirmer la destination';

  @override
  String get queueAirportPreview => 'Aperçu de la file d’attente aéroport';

  @override
  String get queueSample10Ahead => 'Exemple : 10 chauffeurs devant vous';

  @override
  String get queueViewSampleDetails => 'voir les détails de l’exemple';

  @override
  String get queueClose => 'Fermer la position dans la file';

  @override
  String get queueMyPosition => 'Ma position dans la file';

  @override
  String get queueMediumWait => 'Attente moyenne';

  @override
  String get queueSampleRank => 'Rang (exemple)';

  @override
  String get queueUnavailablePreview => 'File d’attente indisponible — aperçu';

  @override
  String get queueRanks => 'Rangs';

  @override
  String get mapCameraUnavailable =>
      'Caméra de la carte indisponible — touchez Recentrer pour réessayer';

  @override
  String mapOfArea(String area) {
    return 'Carte de $area';
  }

  @override
  String destResultsFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats',
      one: '$count résultat',
    );
    return '$_temp0';
  }

  @override
  String get queueEstimatedWait => 'Environ 15 à 30 min d’attente';

  @override
  String get queueDriversAhead => 'Chauffeurs devant';

  @override
  String get mapYourCar => 'Votre voiture';

  @override
  String get destRecentAddresses => 'Vos destinations récentes';

  @override
  String get destSearchUnavailable =>
      'La recherche d’adresse n’est pas disponible';

  @override
  String get destSearchTryAgain => 'Vérifiez votre connexion et réessayez.';

  @override
  String get destSearchStart => 'Recherchez une adresse';

  @override
  String get destSearchStartBody =>
      'Saisissez une rue, un lieu ou une ville. Vos 5 dernières destinations s’affichent ici.';

  @override
  String get offerMatched => 'Attribuée';

  @override
  String get offerNotAvailable => 'Non disponible';

  @override
  String radarOffersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count offres',
      one: '1 offre',
    );
    return '$_temp0';
  }

  @override
  String get islandRadarListDriving =>
      'Liste radar verrouillée pendant la conduite';

  @override
  String get islandRadarListOff => 'Liste radar désactivée';

  @override
  String get paidInAppCollectNothing => 'Payé dans l\'app – rien à encaisser';

  @override
  String get paidInAppCollectNothingSub =>
      'Le passager a payé dans l\'app avec Klarna, Revolut Pay ou Link. N\'encaissez rien.';

  @override
  String get payMoveraTitle => 'Payer Movera';

  @override
  String get payMoveraReference => 'Référence';

  @override
  String get payMoveraHowTo =>
      'La page de paiement s’ouvre dans votre navigateur. Saisissez-y le montant et la référence.';

  @override
  String get payMoveraConfirmNote =>
      'Le montant baisse lorsque Movera a confirmé votre paiement.';

  @override
  String get payMoveraCopy => 'Copier';

  @override
  String get payMoveraCopied => 'Copié';

  @override
  String get payMoveraAmountToPay => 'Montant à payer';

  @override
  String get payMoveraLinkFailed =>
      'Impossible d’ouvrir la page de paiement. Veuillez réessayer.';

  @override
  String get payMoveraUnavailable =>
      'Impossible de charger ce que vous devez à Movera. Réessayez plus tard.';

  @override
  String payMoveraPayByCard(String amount) {
    return 'Payer $amount par carte';
  }

  @override
  String get payMoveraCardPaid => 'Payé. Merci.';

  @override
  String get payMoveraCardChecking => 'Paiement reçu. Nous le vérifions.';

  @override
  String get payMoveraCardFailed => 'Le paiement n\'a pas abouti. Réessayez.';

  @override
  String get payMoveraAmountChanged =>
      'Le montant a changé. Vérifiez-le et réessayez.';

  @override
  String get schedPreferredAreasTitle => 'Zones favorites';

  @override
  String get schedPreferredAreasSubtitle =>
      'Choisissez les zones où vous voulez des courses programmées';

  @override
  String get schedPreferredAreasClear => 'Effacer';

  @override
  String get schedPreferredAreasSearchHint =>
      'Rechercher une zone ou une adresse';

  @override
  String get schedPreferredAreasAddressPrivacy =>
      'Nous enregistrons seulement la zone, jamais la rue ni le numéro.';

  @override
  String get schedPreferredAreasSuggestions => 'Suggestions';

  @override
  String get schedPreferredAreasAreasHeader => 'Zones';

  @override
  String get schedPreferredAreasAddressesHeader => 'Adresses';

  @override
  String get schedPreferredAreasNoMatch => 'Aucune zone trouvée';

  @override
  String schedPreferredAreasSave(int count) {
    return 'Enregistrer ($count)';
  }

  @override
  String get schedPreferredAreasSaved =>
      'Enregistré. Les courses programmées de vos zones s\'affichent en premier.';

  @override
  String get schedPreferredAreasEmptyTitle => 'Aucune zone choisie';

  @override
  String get schedPreferredAreasEmptyBody =>
      'Vous recevez les courses programmées de toute la zone';

  @override
  String get schedPreferredAreasChoose => 'Choisir des zones';

  @override
  String schedPreferredAreasAddressAdded(String address, String area) {
    return '$address se trouve dans $area - ajoutée';
  }

  @override
  String get schedPreferredAreasNoAreaForAddress =>
      'Cette adresse est hors des zones de vos secteurs. Choisissez une adresse dans votre zone.';

  @override
  String get schedPreferredAreasAddressNotFound =>
      'Adresse introuvable. Réessayez.';

  @override
  String schedPreferredAreasAlreadyChosen(String area) {
    return '$area est déjà choisie';
  }

  @override
  String get schedInYourArea => 'Dans votre zone';

  @override
  String get legalMapDataSources => 'Sources des données cartographiques';

  @override
  String get legalMapDataSourcesBody =>
      'Zones de la carte : Suède © SCB (Statistiques Suède), CC0. France © IGN – ADMIN EXPRESS, Licence Ouverte 2.0.';

  @override
  String schedPreferredAreasTooMany(int max) {
    return 'Vous pouvez choisir au plus $max zones. Retirez-en une et enregistrez à nouveau.';
  }

  @override
  String schedPreferredAreasRemovedGone(String areas) {
    return '$areas n\'est plus proposée par Movera et a été retirée. Touchez Enregistrer pour garder les autres.';
  }

  @override
  String get schedPreferredAreasSaveFailed =>
      'Impossible d\'enregistrer. Réessayez.';

  @override
  String get schedGroupFavourites => 'Dans vos zones favorites';

  @override
  String get schedGroupOthers => 'Autres';

  @override
  String get schedGroupNoneInFavourites => '0 course dans vos zones favorites';

  @override
  String get reservation => 'Réservation';

  @override
  String leaveNowForPickupTimePickup(Object pickupTime) {
    return 'Partez maintenant pour votre course prévue à $pickupTime';
  }

  @override
  String reservationTime(Object time) {
    return 'Réservation · $time';
  }

  @override
  String schedRidesHidden(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courses masquées',
      one: '$count course masquée',
    );
    return '$_temp0';
  }

  @override
  String schedClashBody(String time) {
    return 'Elle chevauche votre prise en charge de $time : pas assez de temps pour y aller.';
  }

  @override
  String get schedAvailableToday => 'Disponibles aujourd’hui';

  @override
  String get schedUpcoming => 'À venir';

  @override
  String get schedPreviewNotBinding =>
      'Aperçu — sans engagement. Vos choix durent jusqu’au redémarrage de l’application.';

  @override
  String get schedNoneYet =>
      'Aucune course programmée pour l’instant. Les réservations de Movera apparaîtront ici.';

  @override
  String schedAcceptedPickupAt(String time) {
    return 'Acceptée · prise en charge $time';
  }

  @override
  String get schedReservationCancelled => 'Réservation annulée';

  @override
  String get schedToAirport => 'Vers l’aéroport';

  @override
  String get schedFromAirport => 'Depuis l’aéroport';

  @override
  String get schedPlanAhead => 'Anticipez et choisissez votre prochaine course';

  @override
  String get schedRequestsTab => 'Demandes';

  @override
  String get schedAcceptedTab => 'Acceptées';

  @override
  String schedSeedTime(String day, String time) {
    return '$day, $time';
  }

  @override
  String schedPickupTomorrowAt(String time) {
    return 'Prise en charge demain à $time';
  }

  @override
  String schedBackupNote(String time) {
    return 'Votre prise en charge de $time a été confiée à un chauffeur de secours.';
  }

  @override
  String get schedSampleReservation => 'Réservation d’exemple';

  @override
  String get schedReservationDetails => 'Détails de la réservation';

  @override
  String get schedIllustrativeRoute =>
      'Itinéraire indicatif — données d’exemple';

  @override
  String get schedViewRoute => 'Voir l’itinéraire de la réservation';

  @override
  String get schedDemoAccepted => 'Acceptée (démo)';

  @override
  String get schedAvailable => 'Disponible';

  @override
  String get schedBeforeThisRide => 'Avant cette course';

  @override
  String get schedBeReadyEarly => 'Soyez prêt à l’avance';

  @override
  String schedGoOnlineMinBefore(String minutes) {
    return 'Passez en ligne $minutes min avant la prise en charge pour que l’application vous guide à temps.';
  }

  @override
  String get schedTripsOnTheWay => 'Courses sur le trajet';

  @override
  String get schedOnlyTripsToward =>
      'Avant la prise en charge, vous ne recevez que des courses qui vont dans sa direction et vous laissent le temps d’y arriver.';

  @override
  String get schedStillReceiveRides =>
      'Vous pouvez encore recevoir des courses adaptées avant la prise en charge prévue.';

  @override
  String get schedPlansChanged => 'Changement de programme ?';

  @override
  String schedDriversNeverPay(String line) {
    return '$line Les chauffeurs ne paient jamais pour annuler.';
  }

  @override
  String get schedLocalPreviewCancel =>
      'Ceci est un aperçu local. Annuler retire la réservation d’exemple jusqu’au redémarrage de l’application.';

  @override
  String get schedReservedForYou => 'Réservée pour vous';

  @override
  String get schedKeepInAccepted =>
      'Nous gardons cette course dans votre liste Acceptées. Si vous annulez, un motif vous sera demandé avant tout changement.';

  @override
  String get schedCancelReservation => 'Annuler la réservation';

  @override
  String schedAcceptPrice(String price) {
    return 'Accepter  •  $price';
  }

  @override
  String get schedCancelThisReservation => 'Annuler cette réservation ?';

  @override
  String get schedReasonDoesntCount => 'Ce motif ne compte pas contre vous.';

  @override
  String get schedRemovesSample =>
      'Cela retire la réservation d’exemple de cette session. Aucune vraie réservation n’est annulée et l’accès au compte ne change pas.';

  @override
  String get schedKeepReservation => 'Garder la réservation';

  @override
  String schedFreeCancelHoursBefore(String hours) {
    return 'Annulation gratuite jusqu’à $hours h avant la prise en charge.';
  }

  @override
  String schedLateCancelUnder(String hours) {
    return 'Annulation tardive : moins de $hours h avant la prise en charge.';
  }

  @override
  String schedFreeCancelUntil(String time) {
    return 'Annulation gratuite jusqu’à $time.';
  }

  @override
  String get schedRidesAreOff => 'Les courses programmées sont désactivées';

  @override
  String schedRidesOffUntil(String date) {
    return 'Courses programmées désactivées jusqu’au $date';
  }

  @override
  String schedRidesPausedUntil(String date) {
    return 'Courses programmées en pause jusqu’au $date';
  }

  @override
  String get schedOffInYourArea =>
      'Movera a suspendu les nouvelles courses programmées dans votre zone. Les courses que vous avez déjà acceptées ont quand même lieu.';

  @override
  String get schedTurnedOffByMovera =>
      'Movera a désactivé les courses programmées pour votre compte. Contactez l’assistance si vous avez des questions.';

  @override
  String schedLateCancelsInDays(String count, String days) {
    return 'Vous avez eu $count annulations tardives en $days jours. Vos courses acceptées sont conservées.';
  }

  @override
  String get schedNeverPayLateCounts =>
      'Vous ne payez jamais pour annuler, mais cette annulation tardive compte.';

  @override
  String schedNeverPayUnderHours(String hours) {
    return 'Vous ne payez jamais pour annuler. À moins de $hours h de la prise en charge, l’annulation est tardive et compte pour une pause.';
  }

  @override
  String schedLateCancelPauses(String count, String days, String date) {
    return 'C’est une annulation tardive ($count en $days jours). Les courses programmées sont en pause jusqu’au $date.';
  }

  @override
  String get schedLateCancelCounts =>
      'C’est une annulation tardive et elle compte. Vous ne payez jamais.';

  @override
  String get schedAcceptedBadge => 'Acceptée';

  @override
  String remTitle(Object count) {
    return 'Rappels importants ($count)';
  }

  @override
  String get remShow => 'Afficher les rappels';

  @override
  String get remHide => 'Masquer les rappels';

  @override
  String get remBlocksOnlineLegend =>
      'Rouge : vous ne pouvez pas passer en ligne avant que ce soit réglé';

  @override
  String remDocOfCar(Object document, Object car) {
    return '$document · $car';
  }

  @override
  String remDocumentNeeded(Object document, String plural) {
    String _temp0 = intl.Intl.selectLogic(plural, {
      'yes': 'Documents manquants : $document',
      'other': 'Document manquant : $document',
    });
    return '$_temp0';
  }

  @override
  String remDocumentRejected(Object document, String plural) {
    String _temp0 = intl.Intl.selectLogic(plural, {
      'yes': 'Documents refusés : $document',
      'other': 'Document refusé : $document',
    });
    return '$_temp0';
  }

  @override
  String remDocumentExpired(Object document, String plural) {
    String _temp0 = intl.Intl.selectLogic(plural, {
      'yes': 'Documents expirés : $document',
      'other': 'Document expiré : $document',
    });
    return '$_temp0';
  }

  @override
  String remDocumentExpiring(Object document, Object when, String plural) {
    String _temp0 = intl.Intl.selectLogic(plural, {
      'yes': 'Expiration des documents $when : $document',
      'other': 'Expiration du document $when : $document',
    });
    return '$_temp0';
  }

  @override
  String remDocumentInReview(Object document) {
    return '$document : Movera le vérifie';
  }

  @override
  String get remCantGoOnlineUntil =>
      'Vous ne pouvez pas passer en ligne avant que Movera valide le nouveau.';

  @override
  String get remAccountNotActive => 'Movera vérifie votre compte';

  @override
  String get remAccountNotActiveDetail =>
      'Tout est envoyé. Vous pourrez passer en ligne quand Movera aura activé votre compte.';

  @override
  String get remFleetNotApproved =>
      'Movera n’a pas encore approuvé votre flotte';

  @override
  String get remFleetNoApprovedCar =>
      'Votre flotte n’a pas encore de voiture validée';

  @override
  String get remFleetNoApprovedCarOwner =>
      'Ajoutez une voiture ou terminez ses documents dans Ma flotte. Les chauffeurs pourront passer en ligne dès qu’une voiture est validée.';

  @override
  String get remFleetNoApprovedCarMember =>
      'Vous pourrez passer en ligne quand le gérant de votre flotte aura une voiture validée à choisir.';

  @override
  String get remNoVehicle =>
      'Choisissez une voiture de votre flotte avant de passer en ligne';

  @override
  String get remUpload => 'Envoyer';

  @override
  String get remUploadNew => 'Envoyer le nouveau';

  @override
  String get remOpen => 'Ouvrir';

  @override
  String remCantGoOnline(Object reason) {
    return 'Vous ne pouvez pas encore passer en ligne : $reason';
  }

  @override
  String get remNoFleet =>
      'Rejoignez une flotte pour rouler – demandez à votre gérant le code Movera, son nom et son e-mail';

  @override
  String get remActionJoinFleet => 'Rejoindre une flotte';

  @override
  String get remActionStartCompany => 'Créer ma propre entreprise';

  @override
  String get remNoVehicleNotActive => 'Choisissez une voiture de votre flotte';

  @override
  String remFleetInvitation(String fleet) {
    return '$fleet vous a invité';
  }

  @override
  String get remActionAcceptInvitation => 'Accepter';

  @override
  String get remActionDeclineInvitation => 'Refuser';

  @override
  String get remRenewalInReview => 'Le nouveau est en cours de vérification';

  @override
  String get remRenewalRejected => 'Le nouveau a été refusé';

  @override
  String get schedStartTooEarly =>
      'Il est trop tôt pour commencer cette course.';

  @override
  String schedStartFrom(String time) {
    return 'Vous pourrez la commencer à partir de $time.';
  }

  @override
  String get schedStartOnTrip => 'Terminez d\'abord votre course en cours.';

  @override
  String get schedStartOffline => 'Passez en ligne pour commencer la course.';

  @override
  String get schedTakeInDispatch =>
      'Cette course est en cours d\'envoi aux chauffeurs. Elle peut vous arriver comme une offre.';

  @override
  String get schedTakeOff =>
      'Les courses réservées sont désactivées dans votre zone.';

  @override
  String get schedServerClash =>
      'Cette course est trop proche d\'une autre course programmée que vous avez.';

  @override
  String get schedKeepTitle => 'La garder à la nouvelle heure ?';

  @override
  String schedKeepBody(String oldTime, String newTime) {
    return 'Le passager a changé la course de $oldTime pour $newTime.';
  }

  @override
  String get schedKeepYes => 'Oui, la garder';

  @override
  String get schedKeepNo => 'Non, la rendre';

  @override
  String get schedHomeArea => 'Définir la zone de domicile ici';

  @override
  String get schedHomeAreaSaved =>
      'Zone de domicile enregistrée. Les courses programmées proches peuvent vous être proposées.';

  @override
  String get schedHomeAreaNoFix => 'Activez d\'abord la localisation.';

  @override
  String schedRideChanged(String time, String price) {
    return 'Cette course a changé : prise en charge à $time, vous recevez $price. Vérifiez et appuyez de nouveau sur Accepter.';
  }

  @override
  String get schedGiveBackFailed =>
      'Impossible de rendre la course. Elle est toujours à vous. Réessayez.';

  @override
  String schedKeptAt(String time) {
    return 'Vous avez gardé la course à $time.';
  }

  @override
  String get schedGaveBack =>
      'La course est retournée dans Courses programmées.';

  @override
  String schedKeepNewPrice(String price) {
    return 'Nouveau prix pour vous : $price';
  }

  @override
  String schedLeaveIn(String minutes) {
    return 'Partez dans $minutes min';
  }

  @override
  String get schedLeaveNowTitle => 'Partez maintenant vers la prise en charge';

  @override
  String schedLeaveArrive(String early, String time) {
    return 'Arrivez $early min avant $time.';
  }

  @override
  String schedBookedBadge(String time) {
    return 'Course programmée · $time';
  }

  @override
  String leaveNowTimeToDriveName(String name) {
    return 'C\'est l\'heure d\'aller à la prise en charge · $name';
  }

  @override
  String get remEmailNotVerified =>
      'Votre e-mail n’est pas vérifié. Appuyez pour le vérifier.';

  @override
  String get remEmailNotVerifiedApproval =>
      'Votre e-mail n’est pas vérifié. C’est nécessaire pour l’approbation. Appuyez pour le vérifier.';

  @override
  String remOwesMoveraOverLimit(String owed, String limit) {
    return 'Vous devez $owed à Movera (limite $limit). Vous ne recevez plus de courses payées à bord tant que vous n’avez pas payé Movera.';
  }

  @override
  String get remFleetNoCar => 'Ajoutez votre première voiture';

  @override
  String get remFleetNoCarDetail =>
      'Votre flotte a besoin d’au moins une voiture avant que Movera puisse l’approuver.';

  @override
  String get remFleetNotApprovedDetail =>
      'Nous l’examinons une fois votre voiture et vos documents envoyés.';

  @override
  String get remCarPhotos => 'Ajoutez 4 photos de votre voiture';

  @override
  String get remCarPhotosWhich =>
      'Avant avec plaque, arrière avec plaque, côté et intérieur.';

  @override
  String get remCarPhotosBlocked =>
      'Vous ne pouvez pas passer en ligne tant que Movera n\'a pas validé les 4 photos.';

  @override
  String remCarPhotosSome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ajoutez $count photos de votre voiture',
      one: 'Ajoutez 1 photo de votre voiture',
    );
    return '$_temp0';
  }

  @override
  String remCarPhotosMissing(String photos) {
    return 'Encore à envoyer : $photos.';
  }

  @override
  String get remPhotoFront => 'avant avec plaque';

  @override
  String get remPhotoBack => 'arrière avec plaque';

  @override
  String get remPhotoSide => 'côté';

  @override
  String get remPhotoInside => 'intérieur';

  @override
  String schedPickupWas(String time) {
    return 'La prise en charge était prévue à $time.';
  }

  @override
  String get rcDateLabel => 'Date';

  @override
  String get rcEndedAtLabel => 'Terminée à';

  @override
  String get rcMinutesLabel => 'Minutes';

  @override
  String get rcDistanceLabel => 'Distance';

  @override
  String rideSheetTo(String address) {
    return 'Vers $address';
  }

  @override
  String rideSheetStops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arrêts',
      one: '1 arrêt',
      zero: 'Aucun arrêt',
    );
    return '$_temp0';
  }

  @override
  String rideSheetContact(String name) {
    return 'Contacter $name';
  }

  @override
  String get rideSheetCancel => 'Annuler';

  @override
  String get rideSheetEndEarly => 'Arrêter';

  @override
  String get rideSheetArrived => 'Arrivé';

  @override
  String get rideSheetLower => 'Abaisser la course';

  @override
  String get rideHoldStart => 'Maintenez pour démarrer';

  @override
  String get rideHoldFinish => 'Maintenez pour terminer';

  @override
  String get rideHoldDriveOn => 'Maintenez pour repartir';

  @override
  String get rideHoldKeep => 'Continuez à maintenir';

  @override
  String get rideHoldStarted => 'Course démarrée';

  @override
  String get rideHoldFinished => 'Course terminée';

  @override
  String get rideRadarOff => 'Radar désactivé';

  @override
  String get rideRadarOffNote => 'Aucune offre pendant cette course';

  @override
  String get rideRadarOn => 'Radar activé';

  @override
  String get rideRadarOnNote => 'Vous recevez des offres pour la suite';

  @override
  String get rideRadarButton => 'Offres pour la course suivante';

  @override
  String get rideMessage => 'Message';

  @override
  String rideMessageHere(String name) {
    return 'Dites à $name que vous êtes là';
  }

  @override
  String rideMessageTo(String name) {
    return 'Écrire à $name';
  }

  @override
  String get rideMessageOneTouch => 'Un appui suffit';

  @override
  String get rideMessageWrite => 'Écrire';

  @override
  String rideMessageSentTo(String name) {
    return 'Envoyé à $name';
  }

  @override
  String rideMessageNow(String name) {
    return '$name · maintenant';
  }

  @override
  String rideMessageMinutes(String name, int minutes) {
    return '$name · $minutes min';
  }

  @override
  String get rideSheetPaidInApp => 'Payé dans l’appli';

  @override
  String get safetyToolkit => 'Outils de sécurité';

  @override
  String get safetyAlertKeptOnPhoneDemo =>
      'Démo : alerte gardée uniquement sur ce téléphone. Personne chez Movera n’a été prévenu.';

  @override
  String get safetyAlertNotSentLive =>
      'Non envoyée : Movera ne peut pas encore recevoir les alertes de contrôle de course. En cas de danger, appelez le 112.';

  @override
  String get safety => 'Sécurité';

  @override
  String get safetyContactEmergencyQ => 'Contacter les services d’urgence ?';

  @override
  String get safetyUse112Only =>
      'N’appelez le 112 que si vous ou une autre personne avez besoin d’une aide immédiate.';

  @override
  String get safetySos => 'SOS';

  @override
  String get safetySosHint => 'Appelle le 112 et alerte Movera';

  @override
  String get safetySosQ => 'Envoyer un SOS ?';

  @override
  String get safetySosBody =>
      'L’équipe sécurité de Movera est alertée avec votre position, et votre téléphone ouvre le 112.';

  @override
  String get safetySosSend => 'Envoyer le SOS';

  @override
  String get safetySosSent => 'SOS envoyé';

  @override
  String get safetySosSentNoDialer =>
      'SOS envoyé. Impossible d’ouvrir le composeur : composez le 112 sur votre téléphone.';

  @override
  String get safetySosNotSent =>
      'Le SOS n’a pas atteint Movera. Appelez le 112.';

  @override
  String get safetySosNoTrip =>
      'Le SOS vers Movera fonctionne pendant une course. Appelez le 112.';

  @override
  String get safetyDialerOpened =>
      'Composeur d’urgence ouvert — confirmez l’appel sur votre appareil.';

  @override
  String get safetyDialerAskedBrowser =>
      'Votre navigateur a été invité à appeler le 112. Si aucun appel ne démarre, composez le 112 sur votre téléphone.';

  @override
  String get safetyAudioUnavailable =>
      'L’enregistrement audio n’est pas disponible dans cette démo.';

  @override
  String get safetyTripSharingUnavailable =>
      'Le partage de course n’est pas disponible dans cette démo.';

  @override
  String get safetyPreferences => 'Préférences de sécurité';

  @override
  String get safetyRideCheckOnOthersPreview =>
      'Le contrôle de course est activé. Les autres sont en aperçu.';

  @override
  String get safetyUnavailableWithoutVerification =>
      'Indisponible sans vérification du compte';

  @override
  String get safetyAutoTripSharing => 'Partage automatique de la course';

  @override
  String get safetyUnavailableWithoutSharing =>
      'Indisponible sans service de partage';

  @override
  String get safetyOnSetByMovera =>
      'Activé · défini par Movera pour chaque course';

  @override
  String get safetyOn => 'Activé';

  @override
  String get safetyRideCheckExplained =>
      'Activé pour chaque course. Demande « Tout va bien ? » après un long arrêt, une fin de course loin de la destination ou un grand détour.';

  @override
  String get safetyTools => 'Outils de sécurité';

  @override
  String get safetyQuickTools =>
      'Des outils rapides pour vous protéger à chaque course.';

  @override
  String get safetyContact112 => 'Contacter le 112';

  @override
  String get safetyShareTripHint => 'Montrez à quelqu’un où vous êtes';

  @override
  String get safetyShareTrip => 'Partager la course';

  @override
  String get safetyRideCheckOnPreviewOnly =>
      'Contrôle de course activé · les autres en aperçu';

  @override
  String get rrMatchingTrip => 'Attribution de la course';

  @override
  String get rrConfirmingRealTime =>
      'Confirmation de la demande en temps réel…';

  @override
  String get rrCouldNotMatch => 'Impossible d’obtenir la course. Réessayez.';

  @override
  String get rrConnectionInterrupted =>
      'Connexion interrompue. Vous pouvez réessayer cette demande.';

  @override
  String get rrAssignedOpening =>
      'Cette demande vous est attribuée. Ouverture de la course…';

  @override
  String get rrAnotherMatchedFirst =>
      'Un autre chauffeur a obtenu cette course en premier.';

  @override
  String get rrNoLongerOnRadar => 'Cette course n’est plus sur le Radar.';

  @override
  String rrTripsTowardPickup(String time) {
    return 'Courses vers votre prise en charge de $time';
  }

  @override
  String get rrLive => 'En direct';

  @override
  String rrFreshNew(int count) {
    return '$count nouvelles';
  }

  @override
  String get rrNew => 'Nouveau';

  @override
  String get rrDestinationRoute => 'Itinéraire vers la destination';

  @override
  String rrTripsToward(String place) {
    return 'Destination : $place · courses sur votre chemin marquées';
  }

  @override
  String get rrScanningNearby => 'Recherche à proximité';

  @override
  String get rrNewTripsAppear =>
      'Les nouvelles courses s’afficheront ici dès que le radar trouvera des demandes autour de vous.';

  @override
  String get safetyCall112 => 'Appeler le 112';

  @override
  String get safetyAudioComingSoon => 'L’enregistrement audio arrive bientôt.';

  @override
  String get safetyTripSharingComingSoon =>
      'Le partage de course arrive bientôt.';

  @override
  String emergencyCallNumber(String label, String number) {
    return 'Appeler $label $number';
  }

  @override
  String get emergencyGeneralLabel => 'Numéro d’urgence';

  @override
  String get safetySosContactsSmsSent =>
      'Vos contacts d’urgence ont reçu un SMS avec votre position.';

  @override
  String get safetySosContactsSmsNotConnected =>
      'Le SMS à vos contacts d’urgence n’est pas encore connecté.';

  @override
  String get safetySosContactsSmsFailed =>
      'Le SMS à vos contacts d’urgence n’a pas pu être envoyé.';

  @override
  String get emergencyContactsSosSmsOn =>
      'Quand vous appuyez sur SOS pendant une course, ils reçoivent un SMS avec votre position.';

  @override
  String get emergencyContactsSosSmsOff =>
      'Le SMS aux contacts d’urgence lors d’un SOS n’est pas encore actif. Appelez-les depuis cette page.';

  @override
  String get pinTypeCodeFirst => 'Saisissez d\'abord le code du passager';

  @override
  String get pinRequiredChip => 'Code PIN requis';

  @override
  String get safetyPinAreaAlways => 'Cette zone demande toujours un PIN.';

  @override
  String get safetyPinWhenRiderAsks => 'Seulement si le passager le demande';

  @override
  String get safetyToolkitGetHelp => 'Obtenir de l’aide';

  @override
  String get sellerTitle => 'Informations de l\'entreprise';

  @override
  String get sellerWhyNeeded =>
      'Votre entreprise est le vendeur des courses. Ces informations figurent sur la facture du client.';

  @override
  String get sellerFromFleet =>
      'Vos courses sont vendues par votre flotte. Ces informations viennent de la flotte.';

  @override
  String get sellerAddress => 'Adresse de l\'entreprise';

  @override
  String get sellerVatRegistered =>
      'L\'entreprise est-elle assujettie à la TVA ?';

  @override
  String get sellerYes => 'Oui';

  @override
  String get sellerNo => 'Non';

  @override
  String get sellerVatNumber => 'Numéro de TVA intracommunautaire';

  @override
  String get sellerAskMovera =>
      'Contactez Movera pour modifier les informations de l\'entreprise.';

  @override
  String get sellerVatRegisteredFrom => 'Assujetti à la TVA depuis';

  @override
  String get soundRecommended => 'Recommandé';

  @override
  String get soundAlwaysPlaySubtitle =>
      'Sonne même en mode silencieux, quand l\'app est ouverte.';

  @override
  String get soundVoiceRowTitle => 'Voix des trajets';

  @override
  String get soundNavigationLower => 'Navigation 30 % plus bas';

  @override
  String get soundNavigationLowerSubtitle =>
      'La voix du GPS est un peu plus douce.';

  @override
  String get soundTripEvents => 'Annoncer les étapes du trajet';

  @override
  String get soundTripEventsSubtitle =>
      'Nouvelle demande, annulation, départ, arrivée et plus.';

  @override
  String get soundDeviceIssues => 'Annoncer les problèmes du téléphone';

  @override
  String get soundDeviceIssuesSubtitle =>
      'Pas d\'internet, pas de GPS, son coupé, batterie faible.';

  @override
  String get soundChooseVoice => 'Choisir une voix';

  @override
  String get soundVoicesNote =>
      'Faite avec la voix de votre téléphone. Gratuit.';

  @override
  String soundPlayVoice(String voice) {
    return 'Écouter $voice';
  }

  @override
  String get soundFlashSubtitle =>
      'L\'écran clignote en blanc et la lampe du téléphone aussi, à chaque demande.';

  @override
  String get voiceClear => 'Claire';

  @override
  String get voiceCalm => 'Calme';

  @override
  String get voiceWarm => 'Chaleureuse';

  @override
  String get voiceFast => 'Rapide';

  @override
  String get voiceSoft => 'Douce';

  @override
  String get voiceDeep => 'Grave';

  @override
  String get voiceBright => 'Vive';

  @override
  String get voiceSlow => 'Lente';

  @override
  String get voiceLow => 'Basse';

  @override
  String get voiceStrong => 'Forte';

  @override
  String soundBatteryBanner(int percent) {
    return 'Batterie $percent %, branchez le téléphone';
  }

  @override
  String get soundSaySample =>
      'Bonjour, voici votre voix Movera pour les trajets.';

  @override
  String get soundSayNewRequest => 'Nouvelle demande de trajet.';

  @override
  String get soundSayRiderCancelled => 'Le passager a annulé le trajet.';

  @override
  String get soundSayRiderOnTheWay => 'Le passager arrive.';

  @override
  String get soundSayWaitingStarted => 'Le temps d’attente a commencé.';

  @override
  String get soundSayTripStarted => 'Trajet commencé.';

  @override
  String get soundSayOneMinute => 'Destination dans une minute.';

  @override
  String get soundSayArrived => 'Vous êtes arrivé.';

  @override
  String get soundSayRouteChanged => 'Le passager a modifié l’itinéraire.';

  @override
  String get soundSayNoInternet => 'Pas de connexion internet.';

  @override
  String get soundSayGpsLost => 'Signal GPS perdu.';

  @override
  String get soundSaySoundOff =>
      'Le son du téléphone est coupé ou très bas. Vous pourriez manquer des demandes.';

  @override
  String soundSayBattery(int percent) {
    return 'Batterie $percent pour cent. Branchez le téléphone.';
  }

  @override
  String get soundNoManVoiceHint =>
      'Ce téléphone n’a pas de voix d’homme pour cette langue. Pour en ajouter une : Réglages › Accessibilité › Contenu énoncé › Voix (iPhone), ou Réglages › Synthèse vocale (Android).';

  @override
  String soundSayMeters(String meters) {
    return '$meters mètres';
  }

  @override
  String soundSayKilometers(String km) {
    return '$km kilomètres';
  }

  @override
  String get soundSayMessageIntro => 'Message du passager :';

  @override
  String get staleFixBanner => 'Votre position est ancienne — ouvrez Movera';

  @override
  String get staleFixTitle => 'Votre position est ancienne';

  @override
  String get staleFixBody =>
      'Ouvrez Movera pour continuer à recevoir des courses.';

  @override
  String waitingPausedAtStop(int leave, int arrive) {
    return 'Attente en pause : vous êtes à plus de $leave m de l’arrêt. Revenez à moins de $arrive m pour continuer.';
  }

  @override
  String get waitingBackAtStop => 'Je suis de retour à l’arrêt';

  @override
  String get liveTripNotAtStop => 'Vous n’êtes pas encore à l’arrêt.';

  @override
  String tripNewPrice(String amount) {
    return 'Nouveau prix : $amount';
  }

  @override
  String get call112 => 'Appeler le 112';

  @override
  String get call112OnYourPhone => 'Appelez le 112 depuis votre téléphone';

  @override
  String get call112IfYouNeedHelp =>
      '\nAppelez le 112 si vous avez besoin d’aide maintenant.';

  @override
  String get call112Now => 'Appelez le 112 maintenant';

  @override
  String get callRider => 'Appeler le passager';

  @override
  String get supportApp => 'ASSISTANCE ET APP';

  @override
  String get support => 'Assistance';

  @override
  String callName(Object name) {
    return 'Appeler $name';
  }

  @override
  String get supportCatTripRider => 'Course et passager';

  @override
  String get supportCatWallet => 'Portefeuille et paiements';

  @override
  String get supportCatAccount => 'Compte et documents';

  @override
  String get supportCatTechnical => 'Problème technique';

  @override
  String get supportLocalDraftBadge => 'BROUILLON LOCAL';

  @override
  String get supportCouldNotRecover =>
      'Impossible de récupérer l’assistance locale. Réessayez.';

  @override
  String get supportCouldNotSaveConversation =>
      'Impossible d’enregistrer la conversation locale. Réessayez.';

  @override
  String get supportCouldNotLoadDraft =>
      'Impossible de charger le brouillon local.';

  @override
  String get supportCouldNotSaveDraft =>
      'Impossible d’enregistrer le brouillon local.';

  @override
  String get supportLocalTicketDraft => 'Brouillon de demande local';

  @override
  String get supportCouldNotSaveTicket =>
      'Impossible d’enregistrer la demande locale. Réessayez.';

  @override
  String get supportSavingDraft => 'Enregistrement du brouillon local…';

  @override
  String get supportSaveDraftDemo => 'Enregistrer le brouillon (démo)';

  @override
  String get supportTicketSavedDraftNotCleared =>
      'Demande enregistrée localement, mais le brouillon n’a pas pu être effacé.';

  @override
  String get supportDemo => 'Assistance (démo)';

  @override
  String get supportDraftLocalTicket => 'Rédiger une demande locale';

  @override
  String get supportLocalPreview => 'Aperçu de l’assistance locale';

  @override
  String get supportLocalDraftsNoService =>
      'Brouillons locaux sur cet appareil — aucun service d’assistance.';

  @override
  String get supportCouldNotLoadRetry =>
      'Impossible de charger l’assistance locale — Réessayer';

  @override
  String get supportRecoverPreserve =>
      'Récupérer l’assistance locale (conserver les données illisibles)';

  @override
  String get supportYourConversations => 'Vos conversations';

  @override
  String supportLocalDraftSubject(String subject) {
    return 'Brouillon local : $subject';
  }

  @override
  String get supportWriteLocalDraft => 'Rédigez un brouillon local';

  @override
  String get supportSaveLocalReply => 'Enregistrer la réponse locale';

  @override
  String get chatClosedAfterTrip => 'Le chat est fermé après la course';

  @override
  String get chatLocalDemo =>
      'Discussion de démo locale · les messages ne sont pas envoyés au passager.';

  @override
  String get chatSendMessageHint => 'Envoyer un message…';

  @override
  String get chatSaveLocally => 'Enregistrer le message localement';

  @override
  String get chatLocalNotSent => 'Aperçu local · non envoyé';

  @override
  String get chatSend => 'Envoyer le message';

  @override
  String get chatSending => 'Envoi…';

  @override
  String get chatNotSentTapToRetry => 'Non envoyé · Touchez pour réessayer';

  @override
  String get chatSendFailed =>
      'Movera n’a pas pu envoyer votre message. Réessayez.';

  @override
  String get chatHistoryFailed =>
      'Les messages précédents n’ont pas pu être chargés.';

  @override
  String chatNewMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux messages du passager',
      one: '1 nouveau message du passager',
    );
    return '$_temp0';
  }

  @override
  String get noticeNewScheduledRide => 'Nouvelle course programmée';

  @override
  String noticeScheduledBody(String day, String time, String fare) {
    return '$day $time · $fare · Touchez pour voir';
  }

  @override
  String noticeSecondsToAccept(int seconds) {
    return '$seconds s pour accepter';
  }

  @override
  String noticeHighDemandIn(String area) {
    return 'Forte demande à $area';
  }

  @override
  String get noticeGoOnlineNow => 'Passez en ligne maintenant';

  @override
  String noticeDocExpires(String title, String when) {
    return '$title expire $when';
  }

  @override
  String get noticeUploadNewKeepDriving =>
      'Importez-en un nouveau pour continuer à conduire.';

  @override
  String noticeDocApprovedBody(String title) {
    return '$title approuvé. Vous pouvez passer en ligne.';
  }

  @override
  String get noticeCanGoOnlineAgain =>
      'Vous pouvez de nouveau passer en ligne.';

  @override
  String noticeTooManyLateCancels(String date) {
    return 'Trop d’annulations tardives. Retour le $date.';
  }

  @override
  String get noticeBonusProgressTitle => 'Progression du bonus';

  @override
  String noticeBonusProgressBody(
    String done,
    String goal,
    String left,
    String amount,
  ) {
    return '$done courses sur $goal cette semaine. Encore $left pour $amount.';
  }

  @override
  String get noticePayoutSentTitle => 'Paiement envoyé';

  @override
  String noticePayoutSentBody(String amount) {
    return 'Votre versement de $amount est en cours de transfert vers votre compte bancaire.';
  }

  @override
  String get supportTicketMovera => 'Assistance Movera';

  @override
  String get supportSendFailed => 'Envoi impossible. Réessayez.';

  @override
  String get supportWriteToMovera => 'Écrire à Movera';

  @override
  String get supportChatTitle => 'Discuter avec le support Movera';

  @override
  String get supportStartChat => 'Démarrer le chat';

  @override
  String get supportNoTicketsYet => 'Aucun message à Movera pour l\'instant.';

  @override
  String get contentUpdateTitle => 'Mettre à jour l\'application';

  @override
  String get contentUpdateBody =>
      'Cette version de Movera Driver ne peut plus être utilisée. Mettez-la à jour pour continuer à conduire.';

  @override
  String get contentUpdateStore => 'Ouvrir le store';

  @override
  String get contentUpdateStoreFailed => 'Le store n\'a pas pu être ouvert.';

  @override
  String get contentUpdateRecommended =>
      'Une nouvelle version de l\'application est disponible.';

  @override
  String get contentUpdateAfterTrip =>
      'Mettez à jour l\'application après la course.';

  @override
  String get contentTermsTitle => 'Nouvelles conditions';

  @override
  String get contentTermsAccept => 'J\'accepte';

  @override
  String get contentTermsFailed =>
      'Non enregistré. Vérifiez la connexion et réessayez.';

  @override
  String get contentTermsBlockOnline =>
      'Acceptez les nouvelles conditions pour passer en ligne.';

  @override
  String get noticeDemoEventTitle => 'Demande du soir à Stockholm';

  @override
  String get noticeDemoEventBody =>
      '18:00–22:30 · Centre de Stockholm. Soyez en ligne avant le principal créneau de départs.';

  @override
  String get noticeDemoEventIsland => 'Événement ce soir · City';

  @override
  String get guideExampleLabel => 'Exemple dessiné par Movera';

  @override
  String get guideMustBeVisible => 'Vérifiez que ceci est visible';

  @override
  String get guideTipsTitle => 'Conseils pour une bonne photo';

  @override
  String get guideUpload => 'Envoyer';

  @override
  String get guidePickTakePhoto => 'Prendre une photo';

  @override
  String get guidePickLibrary => 'Photothèque';

  @override
  String get guidePickFile => 'Choisir un fichier';

  @override
  String get guideCameraBlockedTitle =>
      'Movera ne peut pas utiliser l’appareil photo';

  @override
  String get guideCameraBlockedBody =>
      'L’accès à l’appareil photo est désactivé pour Movera. Activez-le dans Paramètres, ou choisissez un fichier que vous avez déjà.';

  @override
  String get guideOpenSettings => 'Ouvrir les Paramètres';

  @override
  String get guideUploadingSlow =>
      'Envoi en cours… cela peut prendre jusqu’à une minute.';

  @override
  String get guideKeptPhoto =>
      'L’envoi n’a pas abouti. Votre photo est conservée, vous pouvez réessayer.';

  @override
  String get guideTryAgain => 'Réessayer';

  @override
  String get guideChooseAnother => 'En choisir un autre';

  @override
  String guideExpiryNote(Object days) {
    return 'Ce document a une date de fin. Movera la saisit lors de la validation et vous le rappelle $days jours avant.';
  }

  @override
  String guideCurrentStatus(Object status) {
    return 'Actuellement : $status';
  }

  @override
  String guideExpiresOn(Object date) {
    return 'Expire le $date';
  }

  @override
  String guideSelectedFile(Object name) {
    return 'Sélectionné : $name';
  }

  @override
  String get guideLicenceBothSides => 'Recto et verso du permis';

  @override
  String get guideNameAndPhoto => 'Votre nom et votre photo';

  @override
  String get guideValidUntil => 'La date de fin de validité';

  @override
  String get guideLicenceCategoryB => 'Catégorie B';

  @override
  String get guideLicenceCategoryB3Years =>
      'Catégorie B, obtenue depuis au moins 3 ans';

  @override
  String get guideIdWholeCard =>
      'La carte entière ou la page photo du passeport';

  @override
  String get guidePhotoFaceFront => 'Votre visage de face, yeux ouverts';

  @override
  String get guidePhotoPlainBackground => 'Un fond uni et clair';

  @override
  String get guidePhotoNoSunglasses =>
      'Pas de lunettes de soleil, de casquette ni d’autres personnes';

  @override
  String get guideCardBothSides => 'Recto et verso de la carte';

  @override
  String get guideCardNumber => 'Le numéro de la carte';

  @override
  String get guideSeRegistrationBolagsverket =>
      'Le certificat d’immatriculation du Bolagsverket';

  @override
  String get guideKbisRecent =>
      'Extrait Kbis ou avis SIRENE de moins de 3 mois';

  @override
  String get guideCompanyNameAndNumber => 'Le nom et le numéro de l’entreprise';

  @override
  String get guideAllPages => 'Toutes les pages';

  @override
  String get guideSeTrafficPermit =>
      'L’autorisation de taxi du Transportstyrelsen';

  @override
  String get guideSeFTax => 'L’attestation F-skatt du Skatteverket';

  @override
  String get guideFrRib => 'Le RIB de la société avec IBAN et BIC';

  @override
  String get guideSeBankAccount =>
      'L’attestation de compte avec numéros de clearing et de compte';

  @override
  String get guideAccountHolderName => 'Le nom du titulaire du compte';

  @override
  String get guideFrVtcRegister =>
      'Le certificat d’inscription au registre VTC';

  @override
  String get guideFrRcPro =>
      'L’attestation RC Pro pour le transport de personnes';

  @override
  String get guideFrUrssafRecent =>
      'L’attestation de vigilance URSSAF de moins de 6 mois';

  @override
  String get guideFrCarteGrise => 'La carte grise, recto';

  @override
  String get guideSeRegistrationFront =>
      'Le certificat d’immatriculation, partie 1';

  @override
  String get guidePlateVisible => 'Le numéro d’immatriculation';

  @override
  String get guideOwnerName => 'Le nom du titulaire';

  @override
  String get guideFrPassengerInsurance =>
      'L’attestation d’assurance transport de personnes';

  @override
  String get guideSeInsuranceLetter => 'L’attestation d’assurance pour le taxi';

  @override
  String get guideFrStickerOnCar => 'Le macaron VTC sur le pare-brise';

  @override
  String get guideCarFront => 'Tout l’avant de la voiture';

  @override
  String get guideCarBack => 'Tout l’arrière de la voiture';

  @override
  String get guideCarSide => 'Tout le côté de la voiture, roues comprises';

  @override
  String get guideCarInside => 'Les sièges depuis la porte arrière, propres';

  @override
  String get guidePlateReadable => 'La plaque est lisible';

  @override
  String get guideWholeDocument => 'Le document entier, tous les coins';

  @override
  String get guideNameAndPhotoIfAny =>
      'Votre nom (et votre photo, s’il y en a une)';

  @override
  String get chatSupportSender => 'Movera';

  @override
  String chatNewMessagesAny(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouveaux messages',
      one: '1 nouveau message',
    );
    return '$_temp0';
  }

  @override
  String get supportTopicRideDispute => 'Problème avec une course';

  @override
  String get supportTopicHelp => 'Aide avec l\'application';

  @override
  String get supportTopicLostItem => 'Objet perdu';

  @override
  String get supportTopicPayment => 'Paiement ou rémunération';

  @override
  String get supportTopicAccount => 'Compte et documents';

  @override
  String get supportTopicSafety => 'Sécurité';

  @override
  String get supportTopicOther => 'Autre chose';

  @override
  String get supportTopicClosed =>
      'Ce sujet est fermé. Veuillez en choisir un autre. Votre message est toujours là.';

  @override
  String get supportMovera => 'Support Movera';

  @override
  String supportAgentLine(String name) {
    return '$name · Support Movera';
  }

  @override
  String get supportReplyHint => 'Écrire un message';

  @override
  String get supportReplySend => 'Envoyer';

  @override
  String get supportTicketClosedNote =>
      'Ce ticket est résolu. Ouvrez un nouveau ticket si vous avez encore besoin d\'aide.';

  @override
  String supportTicketClosedWhere(String button) {
    return 'Cette conversation est fermée. Pour plus d\'aide, touchez « $button » sur la page Assistance.';
  }

  @override
  String get supportReplyFailed => 'Le message n\'a pas été envoyé. Réessayez.';

  @override
  String get supportStatusSolved => 'Résolu';

  @override
  String get supportNewTicket => 'Nouveau ticket';

  @override
  String get supportCommentHint => 'Laissez un commentaire (facultatif)';

  @override
  String get supportCommentSend => 'Envoyer le commentaire';

  @override
  String get supportCommentThanks => 'Merci pour votre commentaire.';

  @override
  String get supportRatingTitle => 'Comment était notre assistance ?';

  @override
  String get supportRatingThanks => 'Merci pour votre note.';

  @override
  String get noticeRefundTakenTitle => 'Retenue sur votre versement';

  @override
  String get noticeRefundTakenBody =>
      'Une somme a été retenue sur votre prochain versement car le passager a été remboursé pour une course.';

  @override
  String get tripPickerTitle => 'Choisir une course';

  @override
  String get tripPickerChoose => 'Choisir';

  @override
  String get tripPickerOneDay => 'Un jour';

  @override
  String get tripPickerSeveralDays => 'Plusieurs jours';

  @override
  String get tripPickerWholeWeek => 'Semaine entière';

  @override
  String tripPickerShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courses',
      one: '$count course',
    );
    return 'Afficher $_temp0';
  }

  @override
  String tripPickerRange(String range, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courses',
      one: '$count course',
    );
    return '$range · $_temp0';
  }

  @override
  String get tripPickerFinished => 'Terminées';

  @override
  String get tripPickerCancelled => 'Annulées';

  @override
  String get tripPickerNone => 'Aucune course ici.';

  @override
  String notifYouWrote(String text) {
    return 'Vous : $text';
  }

  @override
  String notifSupportWrote(String text) {
    return 'Support Movera : $text';
  }

  @override
  String get supportWriteWithoutTrip => 'Écrire sans course';

  @override
  String get supportTripNotYours =>
      'Cette course n’est plus la vôtre. Votre message part sans elle. Réessayez.';

  @override
  String get supportWelcome =>
      'Bonjour, bienvenue au support Movera.\nDe quoi s’agit-il ?';

  @override
  String get supportTellUs =>
      'Merci. Dites-nous ce qui s’est passé et nous vous aiderons.';

  @override
  String get supportYes => 'Oui';

  @override
  String get supportNo => 'Non';

  @override
  String get supportAiName => 'Movera AI assistant';

  @override
  String get supportAiAgent => 'Agent d’assistance IA';

  @override
  String get supportAiWriting => 'écrit…';

  @override
  String taximeterFixed(String fare) {
    return 'Taximètre : $fare (prix fixe)';
  }

  @override
  String taximeterCollect(String cash) {
    return 'Encaissez auprès du passager : $cash';
  }

  @override
  String taximeterMoveraPart(String credit) {
    return 'Facture/crédit Movera : $credit';
  }

  @override
  String get taximeterNeverDiscount =>
      'N\'utilisez jamais le bouton de remise du taximètre.';

  @override
  String taximeterRekey(String fare) {
    return 'Le prix a changé. Nouveau prix fixe dans le taximètre : $fare.';
  }

  @override
  String get taximeterLockedAtStart =>
      'Le montant est fixé au début de la course.';

  @override
  String get payoutMoveraPartsTitle => 'Facture/crédit Movera par course';

  @override
  String get receiptNumberLabel => 'Numéro de reçu';

  @override
  String get taximeterNoMoveraPart => 'Pas de part Movera sur cette course.';

  @override
  String taximeterEarlierFee(String fee) {
    return 'Frais impayés antérieurs (hors taximètre) : $fee';
  }

  @override
  String get taximeterRekeyDone => 'Nouveau prix saisi';

  @override
  String tripMinutesMinTrip(Object tripMinutes) {
    return 'Durée de la course : $tripMinutes min';
  }

  @override
  String pickupWhenLabel(Object whenLabel) {
    return 'Prise en charge prévue $whenLabel';
  }

  @override
  String get exclusive => 'Offre exclusive';

  @override
  String pickupMinutesMin(Object minutes) {
    return ' · Prise en charge dans $minutes min';
  }

  @override
  String get ridePreferences => 'Préférences de courses';

  @override
  String get exclusiveForYou => 'Une offre rien que pour vous';

  @override
  String get pickup => 'Lieu de prise en charge';

  @override
  String stopNumber(Object number) {
    return 'Arrêt $number';
  }

  @override
  String tripMinutesMinDistance(Object tripMinutes, Object distance) {
    return '$tripMinutes min · $distance';
  }

  @override
  String get rideHistory => 'Historique des courses';

  @override
  String pickupAtPickupTimeInLeft(
    Object pickupTime,
    Object left,
    Object pickupAddress,
  ) {
    return 'Prise en charge à $pickupTime (dans $left) · $pickupAddress';
  }

  @override
  String pickupTimePickupInLeft(Object pickupTime, Object left) {
    return 'Prise en charge à $pickupTime (dans $left)';
  }

  @override
  String get accept => 'Accepter';

  @override
  String get hold => 'Maintenir appuyé';

  @override
  String get radarTap => 'Toucher';

  @override
  String get tapToGoOffline => 'Toucher pour passer hors ligne';

  @override
  String get cashRides => 'Courses réglées en espèces';

  @override
  String get exclusiveReservation => 'Réservation exclusive';

  @override
  String get exclusiveOffer => 'Offre exclusive';

  @override
  String get rider => 'Passager';

  @override
  String get cash => 'Espèces';

  @override
  String get tripStorageUnavailable =>
      'Le stockage des courses de cet appareil n’a pas pu être ouvert : aucune course enregistrée ne peut être restaurée pour l’instant. Vous pouvez quand même passer en ligne.';

  @override
  String get tripSavedOnThisDeviceIs =>
      'La course enregistrée sur cet appareil est endommagée ou provient d’une autre version de l’application. Clôturez-la pour continuer. Une copie est conservée sur cet appareil pour l’assistance.';

  @override
  String get riderDataUnavailable => 'Données du passager indisponibles';

  @override
  String get tripFound => 'Course trouvée';

  @override
  String get nextTripSecured => 'Prochaine course confirmée';

  @override
  String riderNameIsOnWay(Object riderName) {
    return '$riderName arrive';
  }

  @override
  String get tripUpdatesCouldNotBeRefreshed =>
      'Impossible d’actualiser la course.';

  @override
  String get tripUpdateCouldNotBeSaved =>
      'Impossible d’enregistrer la mise à jour de la course. Nouvel essai automatique.';

  @override
  String get tripProgressCouldNotBeSaved =>
      'Impossible d’enregistrer la progression de la course. Gardez cet écran ouvert et réessayez.';

  @override
  String get stopLocationUnavailable => 'Position de l’arrêt indisponible';

  @override
  String tripEndedEarlyTitle(Object title) {
    return 'Course terminée plus tôt · $title';
  }

  @override
  String tripCancelledTitle(Object title) {
    return 'Course annulée · $title';
  }

  @override
  String get tripRouteAndOptions => 'Itinéraire et options de la course';

  @override
  String get cashCollectInCar => 'Paiement en espèces à encaisser à bord';

  @override
  String get rideCheckDemo => 'Vérification de sécurité (démonstration)';

  @override
  String get tripUpdatesDisconnectedReconnectingIsRequired =>
      'Mises à jour de la course déconnectées. Reconnexion nécessaire.';

  @override
  String waitingForRiderName(Object riderName) {
    return 'En attente de $riderName';
  }

  @override
  String waitingAtStopNumber(Object number) {
    return 'Attente à l’arrêt $number';
  }

  @override
  String get nextStop => 'Prochain arrêt';

  @override
  String get waiting => 'Attente';

  @override
  String get tripStarted => 'Course démarrée';

  @override
  String get tripCompleted => 'Course terminée';

  @override
  String holdForRiderName(Object riderName) {
    return 'Attendre $riderName';
  }

  @override
  String stop1OfStopAddressesLength(Object stopAddressesLength) {
    return 'Arrêt 1 sur $stopAddressesLength';
  }

  @override
  String rideCheckTitle(Object title) {
    return 'Vérification de sécurité · $title';
  }

  @override
  String get rideCheck => 'Vérification de sécurité';

  @override
  String rideCheckShort(Object short) {
    return 'Vérification · $short';
  }

  @override
  String get rideCheck112 => 'Vérification · 112';

  @override
  String get rideCheckSent => 'Envoyé';

  @override
  String get tripDriverAndRiderDetailsWere =>
      '\nLes détails de la course, du chauffeur et du passager ont été envoyés.';

  @override
  String get stop => 'Arrêter';

  @override
  String get tripCancelledByMovera => 'Course annulée par Movera';

  @override
  String get tripCancelled => 'Course annulée';

  @override
  String get riderCancelled => 'Le passager a annulé';

  @override
  String get riderCancelledThisTrip => 'Le passager a annulé cette course.';

  @override
  String get riderNoShowRecorded => 'Absence du passager enregistrée';

  @override
  String get tripExpired => 'Course expirée';

  @override
  String get tripCouldNotContinue => 'La course n’a pas pu continuer';

  @override
  String get tripWasClosedBecauseOfSystem =>
      'La course a été clôturée à cause d’un problème système. Contactez l’assistance si le passager est toujours avec vous.';

  @override
  String get tripRemovedByMovera => 'Course retirée par Movera';

  @override
  String get tripEnded => 'Course terminée';

  @override
  String get holdToStopNextTrips =>
      'Maintenez pour arrêter les courses suivantes';

  @override
  String get holdToStartNextTrips =>
      'Maintenez pour lancer les courses suivantes';

  @override
  String get stopRadar => 'Arrêter';

  @override
  String get startRadar => 'Lancer';

  @override
  String waitingForFirst(Object first) {
    return 'En attente de $first';
  }

  @override
  String exclusiveSecondsS(Object seconds) {
    return 'Offre exclusive · $seconds s';
  }

  @override
  String pickupMinutesMinAway(Object pickupMinutes) {
    return 'À $pickupMinutes min';
  }

  @override
  String get riderDetailsFromBookingWillAppear =>
      'Les détails du passager issus de la réservation s’afficheront ici quand le profil sera connecté au serveur.';

  @override
  String get nextTripWaybill => 'Fiche de la prochaine course';

  @override
  String get nextTripsOnYourWay => 'Prochaines courses sur votre itinéraire';

  @override
  String get stopSafelyFirstReasonRequired =>
      'Arrêtez-vous en lieu sûr avant de continuer · motif obligatoire';

  @override
  String get stopInSafePlaceFirst => 'Arrêtez-vous d’abord en lieu sûr.';

  @override
  String get riderEndedTrip => 'Course terminée à la demande du passager';

  @override
  String riderNameCancelledWhileTripWas(Object riderName) {
    return '$riderName a annulé pendant la course. Arrêtez-vous en lieu sûr avant de quitter cet écran.';
  }

  @override
  String riderNameCancelledThisRequestCurrent(Object riderName) {
    return '$riderName a annulé cette demande. La prise en charge en cours n’est plus active.';
  }

  @override
  String get pickupCancelledByRider =>
      'Prise en charge annulée par le passager';

  @override
  String get tripUpdate => 'MISE À JOUR DE LA COURSE';

  @override
  String get waitingInProgress => 'Attente en cours';

  @override
  String get cashFromRider => 'Montant à encaisser en espèces';

  @override
  String get collectRideLine => 'Course';

  @override
  String get collectEarlierFeeLine => 'Frais antérieurs (à Movera)';

  @override
  String get riderPaidMoreThanYourFare =>
      'Le passager a payé davantage que le montant prévu pour vous (promotion). La différence sera régularisée lors de votre prochain versement.';

  @override
  String get riderPaidLessThanYourFare =>
      'Le passager a payé moins que le montant prévu pour vous (promotion). Movera ajoutera la différence à votre prochain versement.';

  @override
  String get pickupArrived => 'Prise en charge · sur place';

  @override
  String get pickupPickedUp => 'Prise en charge · passager à bord';

  @override
  String stopNumberDone(Object number) {
    return 'Arrêt $number · effectué';
  }

  @override
  String pickupPickupMinutesMin(Object pickupMinutes) {
    return 'Prise en charge · $pickupMinutes min';
  }

  @override
  String get nextTripOptions => 'Options de la prochaine course';

  @override
  String nextTripCancelledTitle(Object title) {
    return 'Prochaine course annulée · $title';
  }

  @override
  String get stopWait => 'Attente à l’arrêt';

  @override
  String get pickupWait => 'Attente sur le lieu de prise en charge';

  @override
  String get riderDidnTShow => 'Le passager ne s’est pas présenté';

  @override
  String waitingFeePerMinuteFormattedMin(Object perMinuteFormatted) {
    return 'frais d’attente · $perMinuteFormatted / min';
  }

  @override
  String get riderIsStillNotHereNo =>
      'Le passager ne s’est toujours pas présenté. Vous pouvez désormais appliquer les frais d’absence.';

  @override
  String get tripDetails => 'Détails de la course';

  @override
  String get rideCompleted => 'Course terminée';

  @override
  String get tripId => 'Identifiant de la course';

  @override
  String get trip => 'Course n°';

  @override
  String get riderPays => 'Le passager paie';

  @override
  String get pickupFrom => 'Lieu de prise en charge';

  @override
  String get rideCost => 'Prix de la course';

  @override
  String get tip => 'Pourboire';

  @override
  String get rideType => 'Type de course';

  @override
  String get cashCollected => 'Espèces encaissées';

  @override
  String get cashMatchedYourFare => 'Les espèces correspondent à votre tarif';

  @override
  String get cashMatchedYourEarnings =>
      'Les espèces correspondent à vos gains : rien à régler';

  @override
  String get rideCompletedOn => 'Course terminée le';

  @override
  String get riderDidNotArrive => 'Passager absent';

  @override
  String get tripFailed => 'Course en échec';

  @override
  String get cashTripsYourFareMinusCash =>
      'Courses en espèces : votre tarif moins les espèces encaissées.';

  @override
  String cashFareFeeLine(String fare, String fee, String cash) {
    return 'Tarif $fare · Frais $fee · Espèces $cash';
  }

  @override
  String get rideAlertsDemandAndAccount =>
      'Alertes de course, demande et compte';

  @override
  String get pinVerification => 'Vérification par code';

  @override
  String get waitingAtStop => 'Attente à l’arrêt';

  @override
  String get waitingTime => 'Temps d’attente';

  @override
  String nextTripSecuredNextTripFare(Object nextTripFare) {
    return 'Prochaine course confirmée · $nextTripFare';
  }

  @override
  String pickupOverKmKm(Object km) {
    return 'Prise en charge à plus de $km km';
  }

  @override
  String get offerYourShare => 'Votre part';

  @override
  String get offerFare => 'Tarif';

  @override
  String get offerPickup => 'Lieu de prise en charge';

  @override
  String get offerDropoff => 'Destination';

  @override
  String get offerPickupNearby => 'Prise en charge proche';

  @override
  String offerKmAway(Object km) {
    return 'À $km km';
  }

  @override
  String offerTripLength(Object minutes, Object km) {
    return 'Course de $minutes min · $km km';
  }

  @override
  String get offerMatch => 'Prendre';

  @override
  String get offerMatching => 'Attribution…';

  @override
  String get offerAccept => 'Accepter';

  @override
  String get offerOnYourWay => 'Sur votre chemin';

  @override
  String get offerHide => 'Masquer l’offre';

  @override
  String get offerReservationRequest => 'Demande de réservation';

  @override
  String get offerYourNextRide => 'Votre prochaine course';

  @override
  String get offerViewRoute => 'Voir l’itinéraire';

  @override
  String get offerNewReservation => 'Nouvelle réservation';

  @override
  String get offerViewDetails => 'Voir les détails';

  @override
  String get tripArrived => 'Je suis arrivé';

  @override
  String get tripStart => 'Démarrer la course';

  @override
  String get tripStartFirstStop => 'Vers le premier arrêt';

  @override
  String get tripArriveAtStop => 'Arrivé à l’arrêt';

  @override
  String get tripComplete => 'Terminer la course';

  @override
  String tripGoToStop(Object stop) {
    return 'Aller au $stop arrêt';
  }

  @override
  String get tripGoToDropoff => 'Rejoindre la destination';

  @override
  String get cashPriceChanged =>
      'Le prix a changé – encaissez le nouveau montant';

  @override
  String get cashPriceRecalculated => 'Prix recalculé';

  @override
  String get cashPriceRecalculatedEarlyEnd =>
      'Fin avant la destination – prix recalculé';

  @override
  String get tripCollectCash => 'Encaisser les espèces';

  @override
  String get tripCompleteRide => 'Terminer la course';

  @override
  String get tripFinishRide => 'Terminer la course';

  @override
  String get exclusiveReasonBestMatch => 'Meilleur choix';

  @override
  String get exclusiveReasonFavourite => 'Favori du passager';

  @override
  String get exclusiveReasonFinishingNearby => 'Vous terminez à proximité';

  @override
  String get exclusiveReasonAirportQueue => 'File de l’aéroport';

  @override
  String get exclusiveReasonPickupSoon => 'Prise en charge imminente';

  @override
  String get exclusiveReasonNearby => 'Rien que pour vous · à proximité';

  @override
  String get waitingRulePickupFarAway => 'Prise en charge éloignée';

  @override
  String get waitingRuleScheduledRide => 'Course programmée';

  @override
  String get waitingRuleAirportPickup => 'Prise en charge à l’aéroport';

  @override
  String get waitingRuleEventPickup => 'Prise en charge lors d’un événement';

  @override
  String riderBags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le passager a $count bagages',
      one: 'Le passager a $count bagage',
    );
    return '$_temp0';
  }

  @override
  String get stopOrdinal1 => 'premier';

  @override
  String get stopOrdinal2 => 'deuxième';

  @override
  String get stopOrdinal3 => 'troisième';

  @override
  String get stopOrdinal4 => 'quatrième';

  @override
  String get stopOrdinal5 => 'cinquième';

  @override
  String stopOrdinalN(Object number) {
    return '${number}e';
  }

  @override
  String get holdToGoOffline => 'Maintenez pour vous déconnecter';

  @override
  String get tripOptions => 'Options de la course';

  @override
  String get acceptTermsAndPrivacy =>
      'Acceptez les conditions et la politique de confidentialité';

  @override
  String get rideTypeLabel => 'Type de course';

  @override
  String get trip2 => 'Course';

  @override
  String get promoWeekdayPeak => 'Pointe en semaine';

  @override
  String get promoWeekdayPeakDetail =>
      'Effectuez 8 courses entre 07:00 et 09:00.';

  @override
  String get promoWeekdayPeakWindow => 'Lun–ven · cette semaine';

  @override
  String get promoAirportRuns => 'Trajets aéroport';

  @override
  String get promoAirportRunsDetail =>
      'Deux courses vers l’aéroport le même jour.';

  @override
  String get promoUntilSunday => 'Jusqu’à dimanche';

  @override
  String get promoEveningHours => 'Heures du soir';

  @override
  String get promoEveningHoursDetail => 'Restez en ligne 3 heures après 18:00.';

  @override
  String get promoTonight => 'Ce soir';

  @override
  String promoDemoCodeCopied(String code) {
    return 'Code de démo $code copié';
  }

  @override
  String get promoCouldNotCopy => 'Impossible de copier le code. Réessayez.';

  @override
  String get promoPreviewTitle => 'Aperçu des promotions';

  @override
  String get promoSavedTab => 'Enregistrées';

  @override
  String get promoNothingSaved => 'Rien d’enregistré pour l’instant';

  @override
  String get promoSave => 'Enregistrer';

  @override
  String get promoSaved => 'Enregistrée';

  @override
  String get rideCheckSosSentWithPosition =>
      '\nSOS envoyé avec votre position.';

  @override
  String get pinVerifyAll => 'Vérifier toutes les courses';

  @override
  String get pinAskEveryPickup =>
      'Demandez le code PIN du passager à chaque prise en charge.';

  @override
  String get pinVerifySession => 'Vérifier cette session';

  @override
  String get pinAskUntilOffline =>
      'Demandez-le jusqu’à ce que vous passiez hors ligne.';

  @override
  String get pinDontVerify => 'Ne pas vérifier';

  @override
  String get pinSkipOnDevice => 'Pas de code PIN sur cet appareil.';

  @override
  String get pinPreviewNotSaved =>
      'Aperçu de la vérification PIN — ce choix n’est ni enregistré ni appliqué dans la démo.';

  @override
  String get pinNotConnected =>
      'La vérification PIN n’est pas connectée dans cette démo.';

  @override
  String get acceptRateTitle => 'Taux d’acceptation';

  @override
  String get exclusiveOffers => 'Offres exclusives';

  @override
  String get acceptRateOnlyExclusive => 'Seules les offres exclusives comptent';

  @override
  String get acceptRateExclusiveBody =>
      'Les offres exclusives et les autres offres envoyées à vous seul comptent. Les courses Radar ne comptent jamais.';

  @override
  String get acceptRateHowCalculated =>
      'Comment votre taux d’acceptation est calculé';

  @override
  String get acceptRateHowBody =>
      'Votre taux d’acceptation compare les offres exclusives que vous acceptez à toutes celles que vous recevez. Les courses Radar ne comptent jamais. Nous utilisons vos 100 dernières offres exclusives.';

  @override
  String get acceptRateWhyMatters => 'Pourquoi le taux d’acceptation compte';

  @override
  String get acceptRateWhyBody =>
      'Un taux d’acceptation bas réduit vos chances de recevoir des demandes et peut nuire à votre position sur la plateforme. Un taux élevé vous apporte plus de courses et une expérience fiable pour les passagers.';

  @override
  String get rcTriggerDroppedFar => 'Terminée loin de la destination';

  @override
  String get rcTriggerLongStop => 'Arrêt prolongé';

  @override
  String get rcTriggerOffRoute => 'Hors itinéraire';

  @override
  String get rcTriggerPossibleCrash => 'Accident possible';

  @override
  String get rcTopicAccident => 'Accident ou collision';

  @override
  String get rcTopicHurt => 'Quelqu’un est blessé ou se sent mal';

  @override
  String get rcTopicUnsafe => 'Je ne me sens pas en sécurité';

  @override
  String get rcTopicCarProblem => 'Problème de voiture';

  @override
  String get rcTopicRiderAskedStop => 'Le passager a demandé un arrêt';

  @override
  String get rcTopicTraffic => 'Circulation ou travaux';

  @override
  String get rcTopicRiderStopHere => 'Le passager a demandé à s’arrêter ici';

  @override
  String get rcTopicRiderChangedDestination =>
      'Le passager a changé de destination';

  @override
  String get rcTopicRoadClosed => 'Route fermée ou accès impossible';

  @override
  String get rcTopicRiderOtherRoute =>
      'Le passager a demandé un autre itinéraire';

  @override
  String get rcShortAccident => 'Accident';

  @override
  String get rcShortHurt => 'Personne blessée';

  @override
  String get rcShortUnsafe => 'Insécurité';

  @override
  String get rcShortRiderStop => 'Arrêt passager';

  @override
  String get rcShortTraffic => 'Circulation';

  @override
  String get rcShortNewDestination => 'Nouvelle destination';

  @override
  String get rcShortRoadClosed => 'Route fermée';

  @override
  String get rcShortOtherRoute => 'Autre itinéraire';

  @override
  String get rcQuestionAnyoneHurt => 'Quelqu’un est-il blessé ?';

  @override
  String get rcQuestionCarSafe => 'La voiture est-elle en lieu sûr ?';

  @override
  String get rcQuestionOtherPersonOk => 'L’autre personne va-t-elle bien ?';

  @override
  String get rcQuestionWhoNeedsHelp => 'Qui a besoin d’aide ?';

  @override
  String get rcQuestionInDanger => 'Êtes-vous en danger en ce moment ?';

  @override
  String get rcQuestionCanContinue => 'Pouvez-vous continuer la course ?';

  @override
  String get rcAnswerYes => 'Oui';

  @override
  String get rcAnswerNo => 'Non';

  @override
  String get rcAnswerNotSure => 'Je ne sais pas';

  @override
  String get rcAnswerMe => 'Moi';

  @override
  String get rcAnswerTheRider => 'Le passager';

  @override
  String get rcAnswerSomeoneElse => 'Quelqu’un d’autre';

  @override
  String get rcLongerLead => 'Cette course dure ';

  @override
  String rcPercent(int percent) {
    return '$percent %';
  }

  @override
  String get rcLongerTrail => ' de plus que prévu';

  @override
  String get rcStoppedLead => 'Votre voiture est arrêtée depuis ';

  @override
  String rcMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get rcEndedLead => 'Votre course s’est terminée à ';

  @override
  String rcEndedFromTrail(String place) {
    return ' de $place';
  }

  @override
  String get rcOffRouteLead => 'Vous êtes à ';

  @override
  String get rcOffRouteTrail => ' de l’itinéraire';

  @override
  String rcOffRouteToTrail(String place) {
    return ' de l’itinéraire vers $place';
  }

  @override
  String get rcCrashLead => 'Un ';

  @override
  String get rcCrashBold => 'freinage très brusque';

  @override
  String get rcCrashTrail => ' a été détecté';

  @override
  String rcCrashTrailAt(String place) {
    return ' a été détecté · $place';
  }

  @override
  String get tipHighBoostNearby => 'Bonus élevé à proximité';

  @override
  String get tipExpectTrip =>
      'Une nouvelle course pourrait vous être proposée d’ici 2 à 5 min';

  @override
  String tipPromotionRides(String rides, String kr) {
    return 'Promotion · $rides courses = $kr kr';
  }

  @override
  String get tipBusyArea => 'Zone animée · courses attendues bientôt';

  @override
  String tipAirportQueue(String count) {
    return 'File aéroport : $count chauffeurs';
  }

  @override
  String tipGoodStreak(String count) {
    return 'Belle série · $count courses d’affilée';
  }

  @override
  String get tipDemandRising => 'La demande augmente près de vous';

  @override
  String tipPeakStart(String time) {
    return 'Les heures de pointe commencent à $time';
  }

  @override
  String get tipTopZone => 'Vous êtes dans une zone très demandée';

  @override
  String get rcWhatHappened => 'Ce qui s’est passé';

  @override
  String get rcCalled112 => '112 appelé';

  @override
  String get rcDialer112 => 'Composeur du 112 :';

  @override
  String get rcDialerOpened => 'ouvert';

  @override
  String get rcDialerDidNotOpen => 'ne s’est pas ouvert';

  @override
  String get cashYouOweMovera => 'Vous devez à Movera';

  @override
  String get cashMoveraOwesYou => 'Movera vous doit';

  @override
  String get cashSettled => 'Soldé';

  @override
  String stopNext(String stop) {
    return 'Ensuite : $stop';
  }

  @override
  String get pickupOnLeftSide => 'Prise en charge côté gauche';

  @override
  String get pickupOnRightSide => 'Prise en charge côté droit';

  @override
  String get holdBeingChecked =>
      'Votre compte est en cours de vérification. Envoyez vos documents ; nous vous dirons quand vous pourrez conduire.';

  @override
  String get holdWaitingFleetVehicle =>
      'En attente des informations véhicule de votre flotte';

  @override
  String get liveOnlineFailed => 'Impossible de passer en ligne. Réessayez.';

  @override
  String get liveOfflineFailed =>
      'Movera n\'a pas pu enregistrer votre passage hors ligne. Réessayez.';

  @override
  String get liveOnlineNotActive =>
      'Votre compte n\'est pas encore actif : vous ne pouvez pas passer en ligne.';

  @override
  String get liveOnlineNoFleet =>
      'Rejoignez une flotte avant de passer en ligne.';

  @override
  String get liveOnlineFleetNotApproved =>
      'Votre flotte n\'est pas encore approuvée : vous ne pouvez pas passer en ligne.';

  @override
  String get liveOnlineNoVehicle =>
      'Choisissez un véhicule approuvé avant de passer en ligne.';

  @override
  String get liveOnlineVehicleNotApproved =>
      'Votre véhicule n\'est pas encore approuvé : vous ne pouvez pas passer en ligne.';

  @override
  String get liveOnlineVehicleInUse =>
      'Un autre chauffeur utilise ce véhicule. Choisissez à nouveau votre véhicule.';

  @override
  String get liveOnlineNoCategory =>
      'Aucun type de course n\'est défini pour votre véhicule.';

  @override
  String liveOnlineDrivingLimitUntil(String time) {
    return 'Vous avez atteint la limite de temps de conduite. Reposez-vous jusqu\'à $time.';
  }

  @override
  String get liveOnlineDrivingLimit =>
      'Vous avez atteint la limite de temps de conduite. Reposez-vous hors ligne avant de reprendre la route.';

  @override
  String get liveOfflineOnTrip =>
      'Terminez votre course avant de passer hors ligne.';

  @override
  String get liveTripNotAtPickup =>
      'Movera ne vous voit pas encore au point de prise en charge. Approchez-vous et réessayez.';

  @override
  String get liveTripNoShowTooEarly =>
      'Il est trop tôt pour signaler une absence. Patientez encore un peu.';

  @override
  String get liveTripChanged =>
      'Cette course a changé entre-temps. Vérifiez-la et réessayez.';

  @override
  String get liveTripFailed =>
      'Movera n\'a pas pu enregistrer cette étape. Réessayez.';

  @override
  String get rcTripTotal => 'Total de la course';

  @override
  String get rcMoveraCommission => 'Frais Movera';

  @override
  String get waybillMoveraCommission => 'Frais Movera';

  @override
  String get rcYouGet => 'Vous recevez';

  @override
  String liveOnlineDocumentsExpired(Object documents) {
    return 'Un document a expiré : $documents. Envoyez le nouveau pour passer en ligne.';
  }

  @override
  String get tipFlatDarkSurface => 'Posez-le à plat sur une table sombre';

  @override
  String get tipNoGlare => 'Sans flash ni reflet';

  @override
  String get tipFourCorners => 'Les quatre coins dans la photo';

  @override
  String get tipPhotoHoldStill => 'Restez immobile pour que le texte soit net';

  @override
  String get tipPhotoDaylight => 'Bonne lumière du jour, pas de contre-jour';

  @override
  String get tipPhotoNoFilter => 'Pas de filtre ni de retouche';

  @override
  String get tipCarWholeInFrame =>
      'Reculez pour que toute la voiture tienne dans l’image';

  @override
  String get startCompanyTitle => 'Créer ma propre entreprise';

  @override
  String get startCompanyIntro =>
      'Votre compte devient un compte entreprise (flotte). Vos documents déjà envoyés sont conservés : vous ajoutez seulement ceux de l’entreprise et des voitures. Movera le valide ensuite comme une nouvelle flotte.';

  @override
  String startCompanyLeavesFleet(Object fleet) {
    return 'Vous quittez $fleet et passez hors ligne. Vous ne pourrez pas passer en ligne avant que Movera valide votre entreprise.';
  }

  @override
  String get startCompanyConfirmQ =>
      'Transformer votre compte en compte entreprise ? Movera le vérifie avant que vous puissiez rouler à nouveau.';

  @override
  String get startCompanySend => 'Envoyer à Movera';

  @override
  String get startCompanySent => 'Envoyé. Votre entreprise attend Movera.';

  @override
  String get startCompanyFailed =>
      'Impossible de créer votre espace entreprise. Réessayez.';

  @override
  String get startCompanyAlreadyFleet =>
      'Votre compte est déjà un compte entreprise.';

  @override
  String get holdAccountChecking =>
      'Votre compte est en cours de vérification. Nous vous dirons quand vous pourrez conduire.';

  @override
  String get offerAccepting => 'Acceptation…';

  @override
  String get offerNoLongerAvailable => 'Cette offre n’est plus disponible';

  @override
  String get riderRatingLabel => 'Note du client';

  @override
  String riderRidesOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courses',
      one: '$count course',
    );
    return '$_temp0';
  }

  @override
  String get offlineCardTitle => 'Vous êtes hors ligne';

  @override
  String offlineReasonNoPosition(int minutes) {
    return 'Votre téléphone n’a envoyé aucune position pendant $minutes min';
  }

  @override
  String get offlineReasonAppRestart =>
      'L’application a redémarré pendant que vous étiez en ligne';

  @override
  String offlineReasonMissedOffers(int count) {
    return 'Vous avez laissé expirer $count offres Exclusives d’affilée';
  }

  @override
  String get offlineReasonMovera => 'Movera vous a mis hors ligne';

  @override
  String get offlineCheckPhone => 'Vérifier mon téléphone';

  @override
  String get offlineChecking => 'Vérification…';

  @override
  String get offlineCheckLocation => 'Localisation activée et autorisée';

  @override
  String get offlineCheckInternet => 'Internet et serveur Movera';

  @override
  String get offlineCheckBattery => 'Économiseur de batterie désactivé';

  @override
  String get offlineCheckNotifications => 'Notifications autorisées';

  @override
  String get offlineCheckUnknown => 'Impossible à vérifier ici';

  @override
  String get offlineCheckBrowser =>
      'Autorisez-le dans les paramètres du site du navigateur';

  @override
  String get offlineFixTurnOn => 'Activer';

  @override
  String get offlineGoOnline => 'Passer en ligne';

  @override
  String get offlineReasonVehicleBlocked =>
      'Votre voiture ne peut pas être utilisée pour le moment';

  @override
  String get offlineReasonFleetRemoved =>
      'Vous ne faites plus partie d’une flotte';

  @override
  String get offlineReasonAccountStatus =>
      'Votre compte est temporairement suspendu. Contactez Movera.';

  @override
  String get tripSettings => 'Paramètres du trajet';

  @override
  String get pickupMovedIsland => 'Le lieu de prise en charge a été déplacé';

  @override
  String waitingChargedSoFar(Object amount) {
    return 'Attente facturée jusqu’ici : $amount';
  }

  @override
  String get liveDrivingLogsSoon =>
      'Vos heures en ligne et vos temps de repos s’afficheront ici quand Movera les comptera sur le serveur. Aucun chiffre d’exemple n’est affiché.';

  @override
  String get livePromotionsSoon =>
      'Les campagnes ne sont pas encore connectées à l’application. Les bonus de vos courses apparaissent dans vos gains.';

  @override
  String get liveBankSoon =>
      'L’ajout d’un compte de versement dans l’application arrive bientôt.';

  @override
  String get livePinSoon =>
      'Movera décide par zone si un code PIN est demandé à la prise en charge. Dans ce cas, l’application vous demande le code du passager à votre arrivée.';

  @override
  String get liveAnalyticsSoon =>
      'Vos statistiques de courses s’afficheront ici quand Movera les comptera sur le serveur.';

  @override
  String get offlineReasonDocumentsExpired =>
      'Un document a expiré. Envoyez le nouveau pour rouler à nouveau.';

  @override
  String get liveTripPositionStale =>
      'Votre position est trop ancienne – activez la localisation';

  @override
  String nextBookedRideAt(String time) {
    return 'Suivante : course programmée à $time';
  }

  @override
  String get nextBookedRideHint =>
      'Après cette course, allez à la prise en charge';

  @override
  String nextTripAfterThis(String rider) {
    return 'Suivante : $rider · après cette course';
  }

  @override
  String get nextTripPopupTitle => 'Votre prochaine course';

  @override
  String nextTripStartWaiting(String rider) {
    return '$rider vous attend';
  }

  @override
  String nextTripStartDrive(String pickup) {
    return '$pickup. Allez-y maintenant.';
  }

  @override
  String bookedStartSmall(String time) {
    return 'Votre course programmée · $time';
  }

  @override
  String get bookedStartTitle =>
      'C\'est l\'heure d\'aller à la prise en charge';

  @override
  String get bookedStartCancel => 'Annuler la course';

  @override
  String get bookedStartLateReason => 'Je ne peux plus être là à l’heure';

  @override
  String get waitingBeforePickup => 'Avant l’heure de prise en charge';

  @override
  String arrivedFarWarning(String m) {
    return 'Vous êtes à $m de la destination – la course se termine plus tôt';
  }

  @override
  String waitingPausedAway(int leave, int arrive) {
    return 'Attente en pause : vous êtes à plus de $leave m du point de prise en charge. Revenez à moins de $arrive m pour continuer.';
  }

  @override
  String get noShowAwayFromPickup =>
      'Revenez au point de prise en charge avant de signaler l’absence du passager.';

  @override
  String get waitingBackAtPickup =>
      'Je suis de retour au point de prise en charge';

  @override
  String get rcLineLongStop => 'La voiture est arrêtée depuis longtemps.';

  @override
  String get rcLineOffRoute => 'La voiture a quitté l\'itinéraire.';

  @override
  String get rcLineDroppedFar =>
      'La course s\'est terminée loin de la destination.';

  @override
  String get rcLineLonger => 'La course prend plus de temps que prévu.';

  @override
  String get tripDetailsCouldNotLoad => 'Impossible de charger la course.';

  @override
  String get tripDetailsYourEarnings => 'Vos revenus';

  @override
  String get tripDetailsYourEarningsCancelFee =>
      'Vos revenus · frais d\'annulation';

  @override
  String get tripDetailsNoRide => 'Pas de course';

  @override
  String tripDetailsNear(String place) {
    return 'Près de $place';
  }

  @override
  String get tripDetailsPrivacyNote =>
      'L\'adresse exacte est masquée par confidentialité';

  @override
  String get tripDetailsSummary => 'Récapitulatif';

  @override
  String tripDetailsPassengerPaid(String method) {
    return 'Le passager a payé · $method';
  }

  @override
  String get tripDetailsPassengerPaidOnly => 'Le passager a payé';

  @override
  String tripDetailsBasePrice(String category) {
    return 'Prix de base · $category';
  }

  @override
  String get tripDetailsExtras => 'Suppléments';

  @override
  String get tripDetailsMoveraFee => 'Frais Movera';

  @override
  String get tripDetailsCancelFee => 'Frais d\'annulation';

  @override
  String get tripDetailsGetHelp => 'Obtenir de l\'aide pour la course';

  @override
  String get tripDetailsGetWaybill => 'Afficher la fiche de course';

  @override
  String tripDetailsTripId(String id) {
    return 'ID de course $id';
  }

  @override
  String tripDetailsEndedAt(String when) {
    return 'Terminée $when';
  }

  @override
  String tripDetailsCancelledAt(String when) {
    return 'Annulée $when';
  }

  @override
  String tripDetailsMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String tripDetailsAnswer(String answer) {
    return 'Réponse : $answer';
  }

  @override
  String get docInsuranceLetter => 'Attestation d’assurance';

  @override
  String get docTaxiDriverLicense => 'Carte professionnelle de taxi';

  @override
  String get docTaxiLicenseShort => 'Carte taxi';

  @override
  String get docRegistrationCertificate => 'Certificat d’immatriculation';

  @override
  String get docRegistrationShort => 'Immatriculation';

  @override
  String get docDriversLicense => 'Permis de conduire';

  @override
  String get docVehicleVerification => 'Vérification du véhicule';

  @override
  String get docDriversId => 'Pièce d’identité du chauffeur';

  @override
  String get docExpiredCantGoOnline =>
      'Expiré · Vous ne pouvez pas passer en ligne';

  @override
  String docExpiresWhenDate(String when, String date) {
    return 'Expire $when · $date';
  }

  @override
  String docNewTitle(String title) {
    return 'Nouveau document : $title';
  }

  @override
  String get docTakeClearPhoto =>
      'Prenez une photo nette du document entier. Movera le vérifie avant qu’il soit pris en compte.';

  @override
  String get docSendNew => 'Envoyer le nouveau document';

  @override
  String get docDemoNoFileLeaves =>
      'Démo : aucun fichier ne quitte le téléphone.';

  @override
  String get docSentForReview => 'Envoyé pour vérification';

  @override
  String docTitleExpired(String title) {
    return '$title expiré';
  }

  @override
  String get docNewInReviewGoOnlineWhenApproved =>
      'Votre nouveau document est en cours de vérification. Vous pourrez passer en ligne dès que Movera l’aura approuvé.';

  @override
  String get docUploadNewGoOnlineWhenApproved =>
      'Importez-en un nouveau. Vous pourrez passer en ligne dès que Movera l’aura approuvé.';

  @override
  String get docTermsAndConditions => 'Conditions générales';

  @override
  String get docVirtualSession => 'Session en ligne';

  @override
  String get docWaitingForApproval => 'En attente d’approbation';

  @override
  String get docVirtualInfoSession => 'Session d’information en ligne';

  @override
  String get docDriversLicenseLower => 'Permis de conduire';

  @override
  String get docProfilePhoto => 'Photo de profil';

  @override
  String get docCompanyRegistration => 'Immatriculation de l’entreprise';

  @override
  String get docCompanyRegistrationNote =>
      'Extrait de Bolagsverket ou de Skatteverket. Inutile avec un partenaire de flotte.';

  @override
  String get docTaxiTrafficPermit => 'Autorisation de transport de taxi';

  @override
  String get docTaxSettings => 'Paramètres fiscaux';

  @override
  String get docBankStatement => 'Relevé bancaire';

  @override
  String get docFrontPage => 'Première page';

  @override
  String get docStockholmTrips => 'Stockholm · Courses';

  @override
  String get docEarnAnywhereSweden => 'Gagnez de l’argent partout en Suède';

  @override
  String get docSampleListNotice =>
      'Liste d’exemple · L’envoi de ces documents n’est pas encore disponible dans l’application. Rien n’a été importé ni vérifié.';

  @override
  String docApprovedOfTotal(int approved, int total) {
    return '$approved sur $total approuvés';
  }

  @override
  String docLeftCount(int count) {
    return '$count restant(s)';
  }

  @override
  String get docPreviewNotAvailable =>
      'Pas encore disponible — page d’exemple. L’envoi de ce document ne fait pas encore partie de l’application. Aucun document n’a été importé ni vérifié.';

  @override
  String get vehCouldNotLoadDrafts =>
      'Impossible de charger les brouillons de véhicule — Réessayer';

  @override
  String get vehLocalDraftsNotVerified =>
      'Brouillons de véhicule locaux — non activés ni vérifiés';

  @override
  String get vehTripsOnly => 'Courses uniquement';

  @override
  String get vehManageVehicles => 'Gérer les véhicules';

  @override
  String get vehExploreOpportunities => 'Découvrir les offres de véhicules';

  @override
  String get vehConnectFleetPartner =>
      'Rejoignez un partenaire de flotte ou consultez les offres de location ou d’achat si vous avez besoin d’un autre véhicule.';

  @override
  String get vehCouldNotSaveDraft =>
      'Impossible d’enregistrer le brouillon du véhicule. Réessayez.';

  @override
  String get vehRequirements => 'Exigences pour le véhicule';

  @override
  String get vehRequirementsBody =>
      'Pour conduire avec Movera, il vous faut un véhicule de 1990 ou plus récent, non accidenté grave.';

  @override
  String get vehEnterInformation =>
      'Saisissez les informations de votre véhicule';

  @override
  String get vehPhotoCouldNotSave =>
      'La photo n’a pas pu être enregistrée localement. Réessayez.';

  @override
  String get vehRemoveDraftQ => 'Supprimer le brouillon du véhicule ?';

  @override
  String vehRemovesNameAndPhotos(String name) {
    return 'Cela supprime $name et les photos de documents enregistrées de cet appareil.';
  }

  @override
  String get vehKeepVehicle => 'Garder le véhicule';

  @override
  String get vehRemoveVehicle => 'Supprimer le véhicule';

  @override
  String get vehCouldNotRemoveDraft =>
      'Impossible de supprimer le brouillon local. Réessayez.';

  @override
  String get vehPhotosStayOnDevice =>
      'Les photos de documents restent sur cet appareil. Aucun service d’envoi ni de vérification n’est connecté.';

  @override
  String get vehCouldNotLoadDocuments =>
      'Impossible de charger les documents du véhicule.';

  @override
  String get vehDraftNoLongerAvailable =>
      'Ce brouillon de véhicule n’est plus disponible.';

  @override
  String get vehRegistrationCertFront =>
      'Certificat d’immatriculation (première page)';

  @override
  String get vehSavedLocallyNotVerified =>
      'Enregistré localement — non vérifié';

  @override
  String get vehRecommendedNextStep => 'Étape suivante conseillée';

  @override
  String get vehTakePhotoRegistration =>
      'Prenez en photo votre certificat d’immatriculation (première page)';

  @override
  String get vehDocBlueBlackWhite =>
      'Le document doit être bleu, noir et blanc.';

  @override
  String get vehAllFourCorners => 'Les quatre coins sont visibles.';

  @override
  String get vehInsuranceLetter => 'Attestation d’assurance';

  @override
  String get vehTakePhotoInsurance =>
      'Prenez en photo votre attestation d’assurance';

  @override
  String get vehInsuranceShowsTaxi =>
      'Le document indique l’immatriculation du véhicule et qu’il est enregistré comme taxi.';

  @override
  String get vehInsuranceDatesVisible =>
      'Les dates de début et de fin de l’assurance sont visibles.';

  @override
  String get vehSavedPhotoCannotDisplay =>
      'La photo enregistrée ne peut pas être affichée. Reprenez la photo de ce document.';

  @override
  String get vehPhotoTooLarge =>
      'La photo est trop lourde pour être gardée sur cet appareil. Reprenez-la de plus près et avec moins de détails.';

  @override
  String get vehCameraNotAvailable =>
      'L’appareil photo n’est pas disponible dans cet aperçu.';

  @override
  String get vehBeforeSavingCheck =>
      'Avant d’enregistrer la photo, vérifiez les points suivants :';

  @override
  String get plateUnavailable => 'Immatriculation indisponible';

  @override
  String get colorRed => 'Rouge';

  @override
  String get colorBlue => 'Bleu';

  @override
  String get colorGreen => 'Vert';

  @override
  String get colorBlack => 'Noir';

  @override
  String get colorWhite => 'Blanc';

  @override
  String get colorGray => 'Gris';

  @override
  String get colorSilver => 'Argent';

  @override
  String get colorYellow => 'Jaune';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorBrown => 'Marron';

  @override
  String get colorPurple => 'Violet';

  @override
  String get colorPink => 'Rose';

  @override
  String get docYou => 'Vous';

  @override
  String get docCompany => 'Société';

  @override
  String docCar(Object plate) {
    return 'Voiture $plate';
  }

  @override
  String get docMoveraBooks => 'Movera l’organise avec vous';

  @override
  String get docTakePhoto => 'Prendre une photo';

  @override
  String get docChoosePhoto => 'Choisir une photo';

  @override
  String get docChoosePdf => 'Choisir un PDF';

  @override
  String get docUploading => 'Envoi en cours…';

  @override
  String get docUploaded => 'Envoyé. Movera le vérifie.';

  @override
  String get docUploadFailed => 'Impossible d’envoyer le fichier. Réessayez.';

  @override
  String get docFileTooLarge => 'Le fichier dépasse 10 Mo.';

  @override
  String get docUnsupportedFile => 'Envoyez un JPEG, PNG, HEIC ou PDF.';

  @override
  String get docEmptyFile => 'Le fichier est vide.';

  @override
  String get docTypeNotAccepted => 'Ce document ne peut pas être envoyé ici.';

  @override
  String get docCouldNotLoad => 'Impossible de charger vos documents.';

  @override
  String get docNoneYet => 'Rien à envoyer pour le moment.';

  @override
  String get docUploadNew => 'Envoyer un nouveau';

  @override
  String get vehStatusBlocked => 'Bloquée';

  @override
  String get vehDocumentsOnDocs =>
      'Envoyez les documents de la voiture dans Documents.';

  @override
  String get docChooseHow => 'Comment souhaitez-vous l’ajouter ?';

  @override
  String get vehDocsMissingCantDrive =>
      'Véhicule indisponible : documents à transmettre';

  @override
  String get docOpenGuide => 'Ouvrir le guide et envoyer';

  @override
  String docExpiresOnNote(Object date) {
    return 'Expire le $date';
  }

  @override
  String get carFuel => 'Motorisation';

  @override
  String carTypesFitHint(Object country) {
    return 'Seuls les types de voiture adaptés à ce véhicule sont proposés (règles Movera pour $country).';
  }

  @override
  String get carTypesEnterFirst =>
      'Saisissez l’année, les places et le carburant pour voir les types de voiture.';

  @override
  String get carNoTypeFits =>
      'Cette voiture ne correspond à aucun type. Vérifiez l’année, les places et le carburant.';

  @override
  String get carRulesCouldNotLoad =>
      'Impossible de charger les règles Movera pour les voitures.';

  @override
  String get carCategoryNotAllowed =>
      'Cette voiture ne correspond pas à l’un des types choisis.';

  @override
  String get carPhotosTitle => 'Photos de la voiture';

  @override
  String carPhotosIntro(Object car) {
    return 'Movera a besoin de ces 4 photos de $car avant qu’elle puisse rouler.';
  }

  @override
  String get carPhotosDone => 'Terminé';

  @override
  String get vehNotApprovedCantDrive =>
      'Ne peut pas rouler – Movera n’a pas encore validé cette voiture';

  @override
  String get vehDocsMissingOwnerUploads =>
      'Ne peut pas rouler – le gérant de la flotte doit compléter ses documents';

  @override
  String get docFleetOwnerOnly =>
      'Seul le gérant de la flotte peut envoyer ou ouvrir les documents de la voiture.';

  @override
  String get carExtraNeedsRide =>
      'Le rehausseur est une option supplémentaire : sélectionnez aussi une catégorie de véhicule.';

  @override
  String get carRulesNotMet =>
      'Ce véhicule ne respecte pas les règles Movera :';

  @override
  String carProblemLine(Object category, Object problem) {
    return '$category : $problem';
  }

  @override
  String get carWholeCar => 'Le véhicule';

  @override
  String get carProblemYearTooOld => 'le véhicule est trop ancien pour Movera';

  @override
  String carProblemYearTooOldBase(int year) {
    return 'le véhicule doit dater de $year ou plus récent';
  }

  @override
  String get carProblemCategoryOff => 'non proposé dans ce pays';

  @override
  String get carProblemTooFewSeats => 'pas assez de places';

  @override
  String get carProblemFuelNotAllowed => 'ce carburant n’est pas autorisé';

  @override
  String get carProblemFuelRequired => 'choisissez le carburant';

  @override
  String get carProblemExtraNeedsRide => 'seulement avec un type de course';

  @override
  String get carProblemOther => 'ne convient pas au trajet';

  @override
  String get docInvalidFileContent =>
      'Ce fichier n’est pas une photo ni un PDF';

  @override
  String get docExpiryTooFar => 'Vérifiez la date de fin';

  @override
  String get docRenewalWaiting => 'Nouveau document en attente de vérification';

  @override
  String get docRenewalRejected => 'Nouveau document refusé';

  @override
  String get carTypesByMovera =>
      'Movera choisit les types de course quand la voiture est validée.';

  @override
  String get payoutRidesAndTips => 'Courses et pourboires';

  @override
  String get payoutOther => 'Autres';

  @override
  String get payoutToBePaid => 'À verser';

  @override
  String get payoutPaidOut => 'Versé';

  @override
  String get payoutRides => 'Courses';

  @override
  String get payoutTips => 'Pourboires';

  @override
  String get payoutCashReceived => 'Espèces reçues';

  @override
  String get payoutDebtSettled => 'Vous devez à Movera · réglé';

  @override
  String get payoutDebtCarried =>
      'Vous devez à Movera · reporté à la semaine suivante';

  @override
  String get payoutDebtFromLastWeek =>
      'Dette envers Movera (semaine précédente)';

  @override
  String get payoutStatus => 'Statut';

  @override
  String get payoutMoveraFee => 'Frais Movera';

  @override
  String get payoutAdjDispute => 'Litige';

  @override
  String get payoutAdjBonus => 'Bonus';

  @override
  String get payoutAdjCorrection => 'Correction';

  @override
  String get payoutDetailFootnote =>
      'Les espèces reçues sont l\'argent que vous avez déjà reçu dans la voiture. Autres : litiges, bonus et autres corrections de Movera.';

  @override
  String get payoutPrevWeek => 'Semaine précédente';

  @override
  String get payoutNextWeek => 'Semaine suivante';

  @override
  String payoutChipPending(String date) {
    return 'En attente · $date';
  }

  @override
  String payoutChipPaid(String date) {
    return 'Versé le $date';
  }

  @override
  String payoutAdjTrip(String date) {
    return 'course du $date';
  }

  @override
  String payoutDueNote(String date) {
    return 'Versé sur votre compte bancaire $date.';
  }

  @override
  String payoutPaidNote(String date) {
    return 'Envoyé sur votre compte bancaire le $date.';
  }

  @override
  String payoutTripCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courses',
      one: '1 course',
    );
    return '$_temp0';
  }

  @override
  String payoutHeldSentLater(String amount) {
    return 'Retenu, envoyé plus tard : $amount';
  }

  @override
  String payoutSentLater(String amount) {
    return 'Envoyé plus tard : $amount';
  }

  @override
  String get waybillTrip => 'Course';

  @override
  String get yearStatementTitle => 'Relevé annuel';

  @override
  String yearStatementReported(int year) {
    return 'Ce que Movera déclare à l\'administration fiscale pour $year';
  }

  @override
  String get yearStatementEmpty => 'Aucun revenu cette année.';

  @override
  String get yearStatementTooBig =>
      'Trop de courses à afficher en une fois. Choisissez un mois.';

  @override
  String get yearStatementUnavailable =>
      'Le relevé annuel n\'a pas pu être chargé.';

  @override
  String yearStatementRides(int count) {
    return '$count courses';
  }

  @override
  String get yearStatementEarnings => 'Gains';

  @override
  String get yearStatementFares => 'Prix des courses';

  @override
  String get yearStatementCommission => 'Frais Movera';

  @override
  String get yearStatementTips => 'Pourboires';

  @override
  String get yearStatementBonuses => 'Bonus';

  @override
  String get yearStatementCash => 'Espèces à bord';

  @override
  String get yearStatementPaidOut => 'Versé par Movera';

  @override
  String yearStatementOwnPart(String company) {
    return 'Votre part de $company';
  }

  @override
  String get yearStatementBonusLine => 'Campagne de bonus';

  @override
  String get yearStatementShare => 'Partager';

  @override
  String get yearStatementYear => 'Année';

  @override
  String get yearStatementOpen =>
      'Relevé annuel pour l\'administration fiscale';
}
