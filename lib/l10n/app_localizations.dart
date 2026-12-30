import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_sv.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
    Locale('sv'),
  ];

  /// No description provided for @wallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get wallet;

  /// No description provided for @yourDriverStatusIsCurrentlySuspended.
  ///
  /// In en, this message translates to:
  /// **'Your driver status is currently suspended, so new trip requests cannot be accepted and Radar cannot be started.'**
  String get yourDriverStatusIsCurrentlySuspended;

  /// No description provided for @contactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get contactSupport;

  /// No description provided for @rating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get rating;

  /// No description provided for @yourDriverHasArrivedAtPickup.
  ///
  /// In en, this message translates to:
  /// **'Your driver has arrived at the pickup point.'**
  String get yourDriverHasArrivedAtPickup;

  /// No description provided for @yourCurrentTripContinuesNextTrip.
  ///
  /// In en, this message translates to:
  /// **'Your current trip continues. The next trip goes back to dispatch for another driver.'**
  String get yourCurrentTripContinuesNextTrip;

  /// No description provided for @yourAnswerIsSavedToThis.
  ///
  /// In en, this message translates to:
  /// **'Your answer is saved to this trip.'**
  String get yourAnswerIsSavedToThis;

  /// No description provided for @yourAnswersAreSavedToThis.
  ///
  /// In en, this message translates to:
  /// **'Your answers are saved to this trip.'**
  String get yourAnswersAreSavedToThis;

  /// No description provided for @yourDialerOpensWith112Movera.
  ///
  /// In en, this message translates to:
  /// **'Your dialer opens with 112. Movera never calls for you.'**
  String get yourDialerOpensWith112Movera;

  /// No description provided for @yourCurrentTripContinues.
  ///
  /// In en, this message translates to:
  /// **'Your current trip continues.'**
  String get yourCurrentTripContinues;

  /// No description provided for @yourFare.
  ///
  /// In en, this message translates to:
  /// **'Your fare'**
  String get yourFare;

  /// No description provided for @yourTrip.
  ///
  /// In en, this message translates to:
  /// **'Your trip'**
  String get yourTrip;

  /// No description provided for @contactRider.
  ///
  /// In en, this message translates to:
  /// **'Contact rider'**
  String get contactRider;

  /// No description provided for @yourCurrentTripContinuesReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Your current trip continues · reason required'**
  String get yourCurrentTripContinuesReasonRequired;

  /// No description provided for @ratingNotSentDemo.
  ///
  /// In en, this message translates to:
  /// **'Rating not sent (demo)'**
  String get ratingNotSentDemo;

  /// No description provided for @yourEarnings.
  ///
  /// In en, this message translates to:
  /// **'Your earnings'**
  String get yourEarnings;

  /// No description provided for @yourMoveraActivity.
  ///
  /// In en, this message translates to:
  /// **'Your Movera activity'**
  String get yourMoveraActivity;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// LIVE-21 (contract countryLimits.emergencyContactsPerPerson, words Fable 3): 400 too_many_contacts when a contact is saved. The app does not know the number.
  ///
  /// In en, this message translates to:
  /// **'You have reached the limit for emergency contacts.'**
  String get emergencyContactsLimit;

  /// No description provided for @contactCouldNotBeSavedRetry.
  ///
  /// In en, this message translates to:
  /// **'Contact could not be saved. Retry.'**
  String get contactCouldNotBeSavedRetry;

  /// No description provided for @payoutDateIsNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Payout date is not available'**
  String get payoutDateIsNotAvailable;

  /// No description provided for @payoutAccount.
  ///
  /// In en, this message translates to:
  /// **'Payout account'**
  String get payoutAccount;

  /// No description provided for @ratingRiderTripsTrips.
  ///
  /// In en, this message translates to:
  /// **'{rating} · {riderTrips} trips'**
  String ratingRiderTripsTrips(Object rating, Object riderTrips);

  /// No description provided for @prefStandardEveryday.
  ///
  /// In en, this message translates to:
  /// **'Standard • Everyday ride'**
  String get prefStandardEveryday;

  /// No description provided for @prefExtraComfort.
  ///
  /// In en, this message translates to:
  /// **'Extra comfort • Plush'**
  String get prefExtraComfort;

  /// No description provided for @prefLuxuryPremium.
  ///
  /// In en, this message translates to:
  /// **'Luxury • Premium service'**
  String get prefLuxuryPremium;

  /// No description provided for @prefFasterPickup.
  ///
  /// In en, this message translates to:
  /// **'Faster pickup • Priority'**
  String get prefFasterPickup;

  /// No description provided for @prefSixSeat.
  ///
  /// In en, this message translates to:
  /// **'6 seat • Spacious'**
  String get prefSixSeat;

  /// No description provided for @prefLowEmissions.
  ///
  /// In en, this message translates to:
  /// **'Low emissions • Eco'**
  String get prefLowEmissions;

  /// No description provided for @prefPetFriendly.
  ///
  /// In en, this message translates to:
  /// **'Pet friendly • Carrier OK'**
  String get prefPetFriendly;

  /// No description provided for @prefChildSeat.
  ///
  /// In en, this message translates to:
  /// **'Child seat • Kids safe'**
  String get prefChildSeat;

  /// No description provided for @prefCategoriesSaved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 ride category saved} other{{count} ride categories saved}}'**
  String prefCategoriesSaved(int count);

  /// No description provided for @prefActiveOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{active} of {total} active'**
  String prefActiveOfTotal(int active, int total);

  /// No description provided for @prefRideTypes.
  ///
  /// In en, this message translates to:
  /// **'Ride types'**
  String get prefRideTypes;

  /// No description provided for @prefChooseRideOptions.
  ///
  /// In en, this message translates to:
  /// **'Choose your ride options'**
  String get prefChooseRideOptions;

  /// No description provided for @prefSelectRideTypes.
  ///
  /// In en, this message translates to:
  /// **'Select the ride types you\'d like available for your trips'**
  String get prefSelectRideTypes;

  /// No description provided for @prefMoveraSetsFromCar.
  ///
  /// In en, this message translates to:
  /// **'Movera sets these from your car. Switch off any you don’t want.'**
  String get prefMoveraSetsFromCar;

  /// Ride types screen: a tap on a box could not be saved; the box goes back (owner 2026-11-25).
  ///
  /// In en, this message translates to:
  /// **'Not saved, try again'**
  String get prefAutoSaveFailed;

  /// No description provided for @prefSave.
  ///
  /// In en, this message translates to:
  /// **'Save preferences'**
  String get prefSave;

  /// No description provided for @anaPreview.
  ///
  /// In en, this message translates to:
  /// **'Analytics preview'**
  String get anaPreview;

  /// No description provided for @anaSample3Rides.
  ///
  /// In en, this message translates to:
  /// **'Sample: 3 rides completed'**
  String get anaSample3Rides;

  /// No description provided for @anaSampleLastTrip.
  ///
  /// In en, this message translates to:
  /// **'Sample last trip'**
  String get anaSampleLastTrip;

  /// No description provided for @anaSamplePerformance.
  ///
  /// In en, this message translates to:
  /// **'Sample performance'**
  String get anaSamplePerformance;

  /// No description provided for @anaCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get anaCancel;

  /// No description provided for @anaSamePeriodHome.
  ///
  /// In en, this message translates to:
  /// **'Same period as the home sheet'**
  String get anaSamePeriodHome;

  /// No description provided for @anaSampleAcceptance.
  ///
  /// In en, this message translates to:
  /// **'Sample · {rate} of offers accepted'**
  String anaSampleAcceptance(String rate);

  /// No description provided for @anaSampleCancellation.
  ///
  /// In en, this message translates to:
  /// **'Sample · {rate} of accepted trips'**
  String anaSampleCancellation(String rate);

  /// No description provided for @anaSampleStrongestArea.
  ///
  /// In en, this message translates to:
  /// **'Sample strongest area'**
  String get anaSampleStrongestArea;

  /// No description provided for @bankAddHolderName.
  ///
  /// In en, this message translates to:
  /// **'Add the account holder’s name.'**
  String get bankAddHolderName;

  /// No description provided for @bankCheckIban.
  ///
  /// In en, this message translates to:
  /// **'Check the IBAN format and check digits against your bank statement.'**
  String get bankCheckIban;

  /// No description provided for @bankBicFormat.
  ///
  /// In en, this message translates to:
  /// **'BIC / SWIFT has 8 or 11 letters and digits.'**
  String get bankBicFormat;

  /// No description provided for @bankCheckClearing.
  ///
  /// In en, this message translates to:
  /// **'Check the clearing number: 4 digits, or 5 starting with 8 for Swedbank.'**
  String get bankCheckClearing;

  /// No description provided for @bankAccountDigits.
  ///
  /// In en, this message translates to:
  /// **'The account number has 6 to 10 digits.'**
  String get bankAccountDigits;

  /// No description provided for @bankPreviewNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Preview only — account not saved.'**
  String get bankPreviewNotSaved;

  /// No description provided for @bankAccount.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get bankAccount;

  /// No description provided for @bankHolder.
  ///
  /// In en, this message translates to:
  /// **'Holder'**
  String get bankHolder;

  /// No description provided for @bank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get bank;

  /// No description provided for @bankUseIban.
  ///
  /// In en, this message translates to:
  /// **'Use the IBAN on your bank statement. Foreign IBANs show a country code; no bank connection is verified.'**
  String get bankUseIban;

  /// No description provided for @bankFoundFromClearing.
  ///
  /// In en, this message translates to:
  /// **'The bank is found from the clearing number.'**
  String get bankFoundFromClearing;

  /// No description provided for @bankDemoNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Demo: account not saved or sent to a bank'**
  String get bankDemoNotSaved;

  /// No description provided for @bankPreviewAccountDetails.
  ///
  /// In en, this message translates to:
  /// **'Preview account details'**
  String get bankPreviewAccountDetails;

  /// No description provided for @bankLocalPreviewOnly.
  ///
  /// In en, this message translates to:
  /// **'Local preview only. No bank is connected, nothing is verified, and no payout is scheduled.'**
  String get bankLocalPreviewOnly;

  /// No description provided for @bankCheckInPreview.
  ///
  /// In en, this message translates to:
  /// **'You can check account details in the preview form. Details are discarded when you leave the form; no payout account is connected.'**
  String get bankCheckInPreview;

  /// No description provided for @ratingAndRides.
  ///
  /// In en, this message translates to:
  /// **'{rating} ★ · {count, plural, =1{1 ride} other{{count} rides}}'**
  String ratingAndRides(String rating, int count);

  /// No description provided for @anaSampleTripRoute.
  ///
  /// In en, this message translates to:
  /// **'Central Station → Södermalm'**
  String get anaSampleTripRoute;

  /// Section header above the bank account fields.
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT'**
  String get bankAccountSection;

  /// No description provided for @acctDetailsIntro.
  ///
  /// In en, this message translates to:
  /// **'Movera checks these before you can drive. Fill them in once.'**
  String get acctDetailsIntro;

  /// No description provided for @acctFirstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get acctFirstName;

  /// No description provided for @acctLastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get acctLastName;

  /// No description provided for @acctDateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get acctDateOfBirth;

  /// No description provided for @acctPickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get acctPickDate;

  /// No description provided for @acctEmail.
  ///
  /// In en, this message translates to:
  /// **'E-mail'**
  String get acctEmail;

  /// No description provided for @acctCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get acctCountry;

  /// No description provided for @acctCity.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get acctCity;

  /// No description provided for @acctChooseCity.
  ///
  /// In en, this message translates to:
  /// **'Choose your city'**
  String get acctChooseCity;

  /// No description provided for @acctLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get acctLanguage;

  /// No description provided for @acctAccountType.
  ///
  /// In en, this message translates to:
  /// **'Account type'**
  String get acctAccountType;

  /// No description provided for @acctComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get acctComingSoon;

  /// No description provided for @acctCountrySweden.
  ///
  /// In en, this message translates to:
  /// **'Sweden'**
  String get acctCountrySweden;

  /// No description provided for @acctCountryFrance.
  ///
  /// In en, this message translates to:
  /// **'France'**
  String get acctCountryFrance;

  /// No description provided for @acctCountryTunisia.
  ///
  /// In en, this message translates to:
  /// **'Tunisia'**
  String get acctCountryTunisia;

  /// No description provided for @acctTypeDriverTitle.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get acctTypeDriverTitle;

  /// No description provided for @acctTypeDriverBody.
  ///
  /// In en, this message translates to:
  /// **'I drive for a fleet'**
  String get acctTypeDriverBody;

  /// No description provided for @acctTypeFleetTitle.
  ///
  /// In en, this message translates to:
  /// **'Fleet'**
  String get acctTypeFleetTitle;

  /// No description provided for @acctTypeFleetBody.
  ///
  /// In en, this message translates to:
  /// **'I run a company with cars and drivers'**
  String get acctTypeFleetBody;

  /// No description provided for @acctCompanyName.
  ///
  /// In en, this message translates to:
  /// **'Company name'**
  String get acctCompanyName;

  /// No description provided for @acctOrgNumberSe.
  ///
  /// In en, this message translates to:
  /// **'Organisation number'**
  String get acctOrgNumberSe;

  /// No description provided for @acctOrgNumberFr.
  ///
  /// In en, this message translates to:
  /// **'SIREN'**
  String get acctOrgNumberFr;

  /// No description provided for @acctCompanyAddress.
  ///
  /// In en, this message translates to:
  /// **'Company address'**
  String get acctCompanyAddress;

  /// No description provided for @acctJoinNow.
  ///
  /// In en, this message translates to:
  /// **'Join your fleet now'**
  String get acctJoinNow;

  /// No description provided for @acctJoinNowBody.
  ///
  /// In en, this message translates to:
  /// **'Your fleet owner shares a Movera code with you. You can also do this later from Profile › My fleet.'**
  String get acctJoinNowBody;

  /// No description provided for @acctFleetCode.
  ///
  /// In en, this message translates to:
  /// **'Fleet code'**
  String get acctFleetCode;

  /// No description provided for @acctOwnerName.
  ///
  /// In en, this message translates to:
  /// **'Owner’s full name'**
  String get acctOwnerName;

  /// No description provided for @acctOwnerEmail.
  ///
  /// In en, this message translates to:
  /// **'Owner’s e-mail'**
  String get acctOwnerEmail;

  /// No description provided for @acctRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get acctRequired;

  /// No description provided for @acctUnderAge.
  ///
  /// In en, this message translates to:
  /// **'You must be at least {age} to drive with Movera.'**
  String acctUnderAge(int age);

  /// No description provided for @acctInvalidDate.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid date.'**
  String get acctInvalidDate;

  /// No description provided for @acctInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid e-mail.'**
  String get acctInvalidEmail;

  /// No description provided for @acctCountryNotOpen.
  ///
  /// In en, this message translates to:
  /// **'Movera is not open in this country yet.'**
  String get acctCountryNotOpen;

  /// No description provided for @acctInvalidCity.
  ///
  /// In en, this message translates to:
  /// **'Choose a city of your country.'**
  String get acctInvalidCity;

  /// No description provided for @acctTermsRequired.
  ///
  /// In en, this message translates to:
  /// **'Accept the terms to continue.'**
  String get acctTermsRequired;

  /// No description provided for @acctCompanyRequired.
  ///
  /// In en, this message translates to:
  /// **'Fill in your company’s details.'**
  String get acctCompanyRequired;

  /// No description provided for @acctDetailsLocked.
  ///
  /// In en, this message translates to:
  /// **'Your details are already approved. Contact support to change them.'**
  String get acctDetailsLocked;

  /// No description provided for @acctCouldNotSend.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t send your details. Try again.'**
  String get acctCouldNotSend;

  /// No description provided for @acctTooManyTriesHour.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait about an hour and try again.'**
  String get acctTooManyTriesHour;

  /// No description provided for @acctChangedReload.
  ///
  /// In en, this message translates to:
  /// **'Your account changed meanwhile. Pull to refresh and try again.'**
  String get acctChangedReload;

  /// No description provided for @acctCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your account.'**
  String get acctCouldNotLoad;

  /// No description provided for @acctTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get acctTryAgain;

  /// No description provided for @acctDetailsHead.
  ///
  /// In en, this message translates to:
  /// **'Your '**
  String get acctDetailsHead;

  /// No description provided for @acctDetailsAccent.
  ///
  /// In en, this message translates to:
  /// **'details'**
  String get acctDetailsAccent;

  /// No description provided for @acctDetailsEditIntro.
  ///
  /// In en, this message translates to:
  /// **'Movera is checking your account. You can still change these until it is approved.'**
  String get acctDetailsEditIntro;

  /// No description provided for @acctPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get acctPhone;

  /// No description provided for @acctTapToChange.
  ///
  /// In en, this message translates to:
  /// **'Tap to change'**
  String get acctTapToChange;

  /// No description provided for @acctChooseCountry.
  ///
  /// In en, this message translates to:
  /// **'Choose your country'**
  String get acctChooseCountry;

  /// No description provided for @acctChooseCountryBody.
  ///
  /// In en, this message translates to:
  /// **'Where you will drive.'**
  String get acctChooseCountryBody;

  /// No description provided for @acctChooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get acctChooseLanguage;

  /// No description provided for @acctChooseLanguageBody.
  ///
  /// In en, this message translates to:
  /// **'The app’s language. You can change it later.'**
  String get acctChooseLanguageBody;

  /// No description provided for @acctCityStockholmHint.
  ///
  /// In en, this message translates to:
  /// **'Stockholm, Södertälje and the whole county'**
  String get acctCityStockholmHint;

  /// No description provided for @acctCityParisHint.
  ///
  /// In en, this message translates to:
  /// **'Paris and the Île-de-France region'**
  String get acctCityParisHint;

  /// No description provided for @acctFromProvider.
  ///
  /// In en, this message translates to:
  /// **'from {provider}'**
  String acctFromProvider(String provider);

  /// No description provided for @acctOrgNumberSeRule.
  ///
  /// In en, this message translates to:
  /// **'Enter the 10 digits of your organisation number.'**
  String get acctOrgNumberSeRule;

  /// No description provided for @acctOrgNumberFrRule.
  ///
  /// In en, this message translates to:
  /// **'Enter a SIREN (9 digits) or a SIRET (14 digits).'**
  String get acctOrgNumberFrRule;

  /// No description provided for @acctCompanyAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Street, postcode, town'**
  String get acctCompanyAddressHint;

  /// No description provided for @acctOwnerEmailHint.
  ///
  /// In en, this message translates to:
  /// **'name@company.com'**
  String get acctOwnerEmailHint;

  /// No description provided for @acctJoinNowShort.
  ///
  /// In en, this message translates to:
  /// **'Your fleet owner shares a Movera code with you.'**
  String get acctJoinNowShort;

  /// No description provided for @acctLeaveSignUpQ.
  ///
  /// In en, this message translates to:
  /// **'Leave the sign-up?'**
  String get acctLeaveSignUpQ;

  /// No description provided for @acctLeaveSignUpBody.
  ///
  /// In en, this message translates to:
  /// **'You will be signed out and back at the first step. What you typed stays on this phone until you sign in again.'**
  String get acctLeaveSignUpBody;

  /// No description provided for @acctSaveDetails.
  ///
  /// In en, this message translates to:
  /// **'Save details'**
  String get acctSaveDetails;

  /// No description provided for @ratingTagOnTime.
  ///
  /// In en, this message translates to:
  /// **'On time'**
  String get ratingTagOnTime;

  /// No description provided for @ratingTagPolite.
  ///
  /// In en, this message translates to:
  /// **'Polite'**
  String get ratingTagPolite;

  /// No description provided for @ratingTagClearPickup.
  ///
  /// In en, this message translates to:
  /// **'Clear pickup'**
  String get ratingTagClearPickup;

  /// No description provided for @ratingCommentOptional.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get ratingCommentOptional;

  /// No description provided for @ratingCouldNotSend.
  ///
  /// In en, this message translates to:
  /// **'The rating could not be sent.'**
  String get ratingCouldNotSend;

  /// No description provided for @anaYourPerformance.
  ///
  /// In en, this message translates to:
  /// **'Your performance · last 30 days'**
  String get anaYourPerformance;

  /// No description provided for @anaAcceptanceDetail.
  ///
  /// In en, this message translates to:
  /// **'{rate} of offers accepted'**
  String anaAcceptanceDetail(String rate);

  /// No description provided for @anaCancellationDetail.
  ///
  /// In en, this message translates to:
  /// **'{rate} of accepted trips'**
  String anaCancellationDetail(String rate);

  /// No description provided for @anaNotEnoughData.
  ///
  /// In en, this message translates to:
  /// **'Not enough data yet'**
  String get anaNotEnoughData;

  /// No description provided for @walletThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get walletThisWeek;

  /// No description provided for @walletLiveBalanceNote.
  ///
  /// In en, this message translates to:
  /// **'Earned this week, as Movera counts it.'**
  String get walletLiveBalanceNote;

  /// No description provided for @walletLiveNoPayouts.
  ///
  /// In en, this message translates to:
  /// **'No payouts yet.'**
  String get walletLiveNoPayouts;

  /// No description provided for @walletLiveUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not load your earnings. Try again later.'**
  String get walletLiveUnavailable;

  /// No description provided for @walletPayoutPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get walletPayoutPaid;

  /// No description provided for @walletPayoutPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get walletPayoutPending;

  /// New design P4 (SPEC-BUILD 2026-12-24, picture wwal7): the Wallet button that opens the list of recent payouts the server already sent. DRAFT words, the owner reads them before the release.
  ///
  /// In en, this message translates to:
  /// **'See more payouts'**
  String get walletSeeMorePayouts;

  /// New design P4 (SPEC-BUILD 2026-12-24, picture wall2 10): the title of one week's payout page. DRAFT words, the owner reads them before the release.
  ///
  /// In en, this message translates to:
  /// **'Payout'**
  String get walletPayoutWeekTitle;

  /// BQ-M22 payout card line (contract v0.18.92 priceDisplay.payoutSummary.texts.driverGets).
  ///
  /// In en, this message translates to:
  /// **'Driver gets'**
  String get walletPayoutDriverGets;

  /// BQ-M22 payout card line (contract v0.18.92 priceDisplay.payoutSummary.texts.moveraGets).
  ///
  /// In en, this message translates to:
  /// **'Movera gets'**
  String get walletPayoutMoveraGets;

  /// Job A5 / BQ-M13 (contract v0.18.94 payouts.schedule.nextPayout, owner decisions/driver-g10.md:6): Wallet line; when = short weekday + HH:MM of the payout zone time, e.g. Mon 08:00.
  ///
  /// In en, this message translates to:
  /// **'Next payout: {when}'**
  String walletNextPayout(String when);

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'Change phone number'**
  String get contactChangePhone;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'Change e-mail'**
  String get contactChangeEmail;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'New phone number'**
  String get contactNewPhone;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'New e-mail'**
  String get contactNewEmail;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get contactSendCode;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'We sent a code to the new number.'**
  String get contactCodeSentPhone;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'We send a code to the new e-mail.'**
  String get contactCodeSentEmail;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get contactCode;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get contactSave;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'Phone number changed'**
  String get contactPhoneSaved;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'E-mail changed'**
  String get contactEmailSaved;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'This number is already used by another account'**
  String get contactPhoneTaken;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'This e-mail is already used by another account'**
  String get contactEmailTaken;

  /// Decision driver-g1 phone / e-mail change (contract v0.18.14 accountChange).
  ///
  /// In en, this message translates to:
  /// **'Could not change it. Try again.'**
  String get contactChangeFailed;

  /// 403 reauth_required on phone/e-mail change.
  ///
  /// In en, this message translates to:
  /// **'Sign in again first, then change your number/e-mail'**
  String get contactReauthRequired;

  /// 429 change_too_many on phone/e-mail change.
  ///
  /// In en, this message translates to:
  /// **'Too many changes — try again in an hour'**
  String get contactChangeTooMany;

  /// G30 (contract v0.18.76 emailVerified, owner 2026-11-12): title and button of the check of the current address; the Home line's button.
  ///
  /// In en, this message translates to:
  /// **'Verify e-mail'**
  String get contactVerifyEmail;

  /// G30 (contract v0.18.76 emailVerified, owner 2026-11-12): shown only when the server answered delivery sent (Rule 35).
  ///
  /// In en, this message translates to:
  /// **'We sent a code to {email}.'**
  String contactCodeSentTo(String email);

  /// G30 (contract v0.18.76 emailVerified, owner 2026-11-12): delivery pending_provider (owner S1 "Codes can't be sent yet"); = contract emailVerified.texts.codeNotSentYet.
  ///
  /// In en, this message translates to:
  /// **'E-mail codes cannot be sent yet. Try again later.'**
  String get contactCodeNotSentYet;

  /// G30 (contract v0.18.76 emailVerified, owner 2026-11-12): snackbar after the current address was verified.
  ///
  /// In en, this message translates to:
  /// **'E-mail verified'**
  String get contactEmailVerifiedDone;

  /// BQ-V15 (owner driver-g12.md:4): side menu header instead of the rating until the driver's first rating.
  ///
  /// In en, this message translates to:
  /// **'New driver'**
  String get menuNewDriver;

  /// v0.18.134 (contract.json#accountDeletion.closeAtOnce): sign-in answered 403 account_closed.
  ///
  /// In en, this message translates to:
  /// **'This account is closed and is being deleted. It can\'t be used to sign in.'**
  String get acctClosedSignIn;

  /// No description provided for @airportQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Airport queue'**
  String get airportQueueTitle;

  /// No description provided for @airportQueuePlace.
  ///
  /// In en, this message translates to:
  /// **'You are number {place} in line'**
  String airportQueuePlace(Object place);

  /// No description provided for @airportQueueAheadWaiting.
  ///
  /// In en, this message translates to:
  /// **'{ahead} drivers ahead · waiting {minutes} min'**
  String airportQueueAheadWaiting(Object ahead, Object minutes);

  /// No description provided for @airportQueueHow.
  ///
  /// In en, this message translates to:
  /// **'Airport trips go first to the first driver in line. Stay inside the waiting area to keep your place.'**
  String get airportQueueHow;

  /// No description provided for @airportQueueLeft.
  ///
  /// In en, this message translates to:
  /// **'You left the airport queue'**
  String get airportQueueLeft;

  /// No description provided for @tipAirportQueuePlace.
  ///
  /// In en, this message translates to:
  /// **'Airport queue: you are number {place}'**
  String tipAirportQueuePlace(Object place);

  /// v0.18.154 P16c (contract.json#appUpdate.texts.title): full screen when this app is below the zone's minimum version.
  ///
  /// In en, this message translates to:
  /// **'Update Movera to continue'**
  String get minVersionTitle;

  /// v0.18.154 P16c (contract.json#appUpdate.texts.body): the one-line body under the title.
  ///
  /// In en, this message translates to:
  /// **'This version of the app is too old. Install the latest version from the store to keep using Movera.'**
  String get minVersionBody;

  /// Owner 2026-12-25 (must-update-in-sheet-2.png): under the title in the Home sheet; the first half of minVersionBody.
  ///
  /// In en, this message translates to:
  /// **'This version of the app is too old'**
  String get minVersionTooOld;

  /// v0.18.154 P16c (contract.json#appUpdate.texts.button): opens the store.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get minVersionUpdate;

  /// Dark mode S1 (owner 2026-12-30): the picker choice for light by day and dark from sunset to sunrise; also the Dark mode row's value. English words are the owner's; fr and sv are a PROPOSAL (Fable 2026-12-30) for the owner.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get appearanceAuto;

  /// Dark mode S1: the picker choice for always light; also the row's value. fr/sv: PROPOSAL.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get appearanceLight;

  /// Dark mode S1: the picker choice for always dark; also the row's value. fr/sv: PROPOSAL.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get appearanceDark;

  /// No description provided for @phoneVibratesWhenRequestArrives.
  ///
  /// In en, this message translates to:
  /// **'The phone vibrates when a request arrives.'**
  String get phoneVibratesWhenRequestArrives;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @phoneVerification.
  ///
  /// In en, this message translates to:
  /// **'Phone verification'**
  String get phoneVerification;

  /// No description provided for @signInUnavailableInPreview.
  ///
  /// In en, this message translates to:
  /// **'Sign in unavailable in preview'**
  String get signInUnavailableInPreview;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// No description provided for @signInWithPhone.
  ///
  /// In en, this message translates to:
  /// **'Sign in with phone number'**
  String get signInWithPhone;

  /// No description provided for @phoneSignInUnavailableDemo.
  ///
  /// In en, this message translates to:
  /// **'Phone sign-in is unavailable in this demo. No verification code is sent.'**
  String get phoneSignInUnavailableDemo;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumber;

  /// No description provided for @phoneSignInNeedsService.
  ///
  /// In en, this message translates to:
  /// **'Phone sign-in requires the account service.'**
  String get phoneSignInNeedsService;

  /// Divider word between the sign-in options.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get signInOr;

  /// Under the Movera wordmark on the sign-in screens: this is the driver app.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get authDriverWord;

  /// No description provided for @authBrandTagline.
  ///
  /// In en, this message translates to:
  /// **'Moving to a new era.'**
  String get authBrandTagline;

  /// No description provided for @authEnterPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number'**
  String get authEnterPhone;

  /// No description provided for @authTextFourDigitCode.
  ///
  /// In en, this message translates to:
  /// **'We\'ll text you a 6-digit code.'**
  String get authTextFourDigitCode;

  /// No description provided for @authInvalidMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid mobile number.'**
  String get authInvalidMobileNumber;

  /// Owner G1-B5 / B6 (screen reader).
  ///
  /// In en, this message translates to:
  /// **'I accept the terms and the privacy policy'**
  String get authConsentLabel;

  /// Owner G1-B5 (same words as the rider app).
  ///
  /// In en, this message translates to:
  /// **'By continuing you accept the '**
  String get authConsentPrefix;

  /// Owner G1-B5.
  ///
  /// In en, this message translates to:
  /// **'terms'**
  String get authConsentTerms;

  /// Owner G1-B5.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get authAnd;

  /// Owner G1-B5.
  ///
  /// In en, this message translates to:
  /// **'privacy policy'**
  String get authConsentPrivacy;

  /// No description provided for @authConsentTickFirst.
  ///
  /// In en, this message translates to:
  /// **'Tick the box to agree before you continue.'**
  String get authConsentTickFirst;

  /// No description provided for @authContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get authContinue;

  /// No description provided for @authStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String authStepOf(Object step, Object total);

  /// No description provided for @authChangeLanguage.
  ///
  /// In en, this message translates to:
  /// **'Change language'**
  String get authChangeLanguage;

  /// No description provided for @authChooseCountry.
  ///
  /// In en, this message translates to:
  /// **'Choose your country'**
  String get authChooseCountry;

  /// No description provided for @authSearchCountry.
  ///
  /// In en, this message translates to:
  /// **'Search country or code'**
  String get authSearchCountry;

  /// No description provided for @authNoCountryFound.
  ///
  /// In en, this message translates to:
  /// **'No country matches your search.'**
  String get authNoCountryFound;

  /// No description provided for @authPhoneCountryCode.
  ///
  /// In en, this message translates to:
  /// **'Country code: {country}, {dial}'**
  String authPhoneCountryCode(Object country, Object dial);

  /// No description provided for @authChangeCountryCode.
  ///
  /// In en, this message translates to:
  /// **'Change country'**
  String get authChangeCountryCode;

  /// No description provided for @authEnterYourCodeHead.
  ///
  /// In en, this message translates to:
  /// **'Enter your '**
  String get authEnterYourCodeHead;

  /// No description provided for @authEnterYourCodeAccent.
  ///
  /// In en, this message translates to:
  /// **'code'**
  String get authEnterYourCodeAccent;

  /// No description provided for @authCodeSentToPhone.
  ///
  /// In en, this message translates to:
  /// **'We\'ve sent a code to your phone.'**
  String get authCodeSentToPhone;

  /// No description provided for @authSentTo.
  ///
  /// In en, this message translates to:
  /// **'Sent to '**
  String get authSentTo;

  /// No description provided for @authNewCodeSent.
  ///
  /// In en, this message translates to:
  /// **'New code sent.'**
  String get authNewCodeSent;

  /// No description provided for @authReenterPhone.
  ///
  /// In en, this message translates to:
  /// **'Go back and enter your phone number again.'**
  String get authReenterPhone;

  /// No description provided for @authRequestNewCode.
  ///
  /// In en, this message translates to:
  /// **'Go back and request a new code.'**
  String get authRequestNewCode;

  /// No description provided for @authNeverAskCode.
  ///
  /// In en, this message translates to:
  /// **'Movera will never call or text you asking for this code.'**
  String get authNeverAskCode;

  /// No description provided for @authVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get authVerify;

  /// No description provided for @authResendCodeIn.
  ///
  /// In en, this message translates to:
  /// **'Resend code in '**
  String get authResendCodeIn;

  /// No description provided for @authResendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get authResendCode;

  /// No description provided for @authErrOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get authErrOffline;

  /// No description provided for @authErrTooManyWait.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait a moment and try again.'**
  String get authErrTooManyWait;

  /// No description provided for @authErrTooManyIn.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Try again in {wait}.'**
  String authErrTooManyIn(Object wait);

  /// No description provided for @authRetrySeconds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 second} other{{count} seconds}}'**
  String authRetrySeconds(int count);

  /// No description provided for @authErrServer.
  ///
  /// In en, this message translates to:
  /// **'Movera is having trouble right now. Try again in a moment.'**
  String get authErrServer;

  /// No description provided for @authErrWrongCode.
  ///
  /// In en, this message translates to:
  /// **'That code isn\'t right. Check it and try again.'**
  String get authErrWrongCode;

  /// No description provided for @authCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'This code has expired. Tap Resend code for a new one.'**
  String get authCodeExpired;

  /// No description provided for @authErrSendCode.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send the code. Try again.'**
  String get authErrSendCode;

  /// Contract v0.18.133 smsSignIn.texts.smsNotSent (503 unavailable, reason sms_not_sent).
  ///
  /// In en, this message translates to:
  /// **'We could not send the SMS. Check the number and try again.'**
  String get authErrSmsNotSent;

  /// Contract v0.18.133 smsSignIn.texts.smsDailyLimit (503 unavailable, reason sms_daily_limit).
  ///
  /// In en, this message translates to:
  /// **'We cannot send more SMS codes right now. Try again later.'**
  String get authErrSmsDailyLimit;

  /// No description provided for @authErrCheckCode.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check the code. Try again.'**
  String get authErrCheckCode;

  /// Owner G1-B4 (same as the rider app's signInRestricted).
  ///
  /// In en, this message translates to:
  /// **'This number isn’t open for sign-in yet. Join the waiting list and we’ll let you know.'**
  String get authSignInRestricted;

  /// No description provided for @authProviderComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Sign-in with Apple and Google is coming soon. Use your phone number.'**
  String get authProviderComingSoon;

  /// No description provided for @authErrProvider.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t sign in that way. Try again, or use your phone number.'**
  String get authErrProvider;

  /// No description provided for @authLinkExpired.
  ///
  /// In en, this message translates to:
  /// **'That sign-in took too long. Start again with Apple or Google, or use your phone number.'**
  String get authLinkExpired;

  /// No description provided for @authContinueWith.
  ///
  /// In en, this message translates to:
  /// **'Continue with {provider}'**
  String authContinueWith(String provider);

  /// No description provided for @authOr.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get authOr;

  /// No description provided for @authProviderPhoneOnce.
  ///
  /// In en, this message translates to:
  /// **'Confirm your phone number once to finish signing in with {provider}. We’ll text you a 6-digit code.'**
  String authProviderPhoneOnce(String provider);

  /// No description provided for @authUsePhoneInstead.
  ///
  /// In en, this message translates to:
  /// **'Sign in with my phone number only'**
  String get authUsePhoneInstead;

  /// Owner 2026-10-29 decision 1: shown while a sign-in call waits for a sleeping server.
  ///
  /// In en, this message translates to:
  /// **'Starting the server…'**
  String get authStartingServer;

  /// Owner decision 3: after 5 wrong codes. {button} is the resend button label.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong tries – tap {button}'**
  String authErrTooManyWrongCodes(String button);

  /// Owner decision 4: a sign-in wait of a minute or more, rounded up.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 min} other{{count} min}}'**
  String authRetryMinutes(int count);

  /// No description provided for @authJoinWaitlist.
  ///
  /// In en, this message translates to:
  /// **'Join the waiting list'**
  String get authJoinWaitlist;

  /// No description provided for @authWaitlistSaved.
  ///
  /// In en, this message translates to:
  /// **'You’re on the waiting list. We’ll let you know when sign-in opens for your number.'**
  String get authWaitlistSaved;

  /// No description provided for @authNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help?'**
  String get authNeedHelp;

  /// No description provided for @authHelpComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Contact details coming soon'**
  String get authHelpComingSoon;

  /// No description provided for @authHelpEmail.
  ///
  /// In en, this message translates to:
  /// **'E-mail'**
  String get authHelpEmail;

  /// No description provided for @authHelpPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get authHelpPhone;

  /// No description provided for @authHelpCompany.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get authHelpCompany;

  /// No description provided for @authHelpClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get authHelpClose;

  /// Contract v0.18.5 auth.signedOut (G1-D3).
  ///
  /// In en, this message translates to:
  /// **'You were signed out – please sign in again'**
  String get authSignedOutExpired;

  /// Contract v0.18.5 auth.signedOut (G1-D3).
  ///
  /// In en, this message translates to:
  /// **'You were signed out – please sign in again'**
  String get authSignedOutRevoked;

  /// Contract v0.18.5 auth.signedOut (G1-D3).
  ///
  /// In en, this message translates to:
  /// **'You have not used the app for 30 days.'**
  String get authSignedOutDetailExpired;

  /// Contract v0.18.5 auth.signedOut (G1-D3).
  ///
  /// In en, this message translates to:
  /// **'Movera ended your session.'**
  String get authSignedOutDetailRevoked;

  /// Owner G1-B6 screen-reader label.
  ///
  /// In en, this message translates to:
  /// **'Mobile number ({dial})'**
  String authPhoneFieldLabel(String dial);

  /// Owner G1-B6 screen-reader label.
  ///
  /// In en, this message translates to:
  /// **'4-digit code from the SMS'**
  String get authCodeFieldLabel;

  /// Screen-reader label of the code boxes when the code has 6 digits (a code sent by SMS, contract v0.18.133 smsSignIn.codeLength).
  ///
  /// In en, this message translates to:
  /// **'6-digit code from the SMS'**
  String get authCodeFieldLabelSix;

  /// Contract v0.18.14 sign-in (authSignedOutElsewhere).
  ///
  /// In en, this message translates to:
  /// **'Signed in on another phone'**
  String get authSignedOutElsewhere;

  /// Contract v0.18.149 auth.signedOut.byMoveraTexts (owner G12 Q6): an admin signed this phone out. Owner to confirm.
  ///
  /// In en, this message translates to:
  /// **'You were signed out by Movera'**
  String get authSignedOutByMovera;

  /// Contract v0.18.14 sign-in (authErrLockedToday).
  ///
  /// In en, this message translates to:
  /// **'Too many wrong codes today. Try again later.'**
  String get authErrLockedToday;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Use {method} next time?'**
  String bioOptInTitle(String method);

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Sign in without an SMS code.'**
  String get bioOptInBody;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get bioYes;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get bioNotNow;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Unlock Movera'**
  String get bioUnlockTitle;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Sign in with {method}.'**
  String bioUnlockBody(String method);

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Use {method}'**
  String bioUnlockButton(String method);

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Sign in with SMS'**
  String get bioUseSms;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'{method} not recognised'**
  String bioFailTitle(String method);

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Try again or use SMS.'**
  String get bioFailBody;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get bioRetry;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'{method} changed on this phone. Sign in with SMS once to turn it on again.'**
  String bioChangedBody(String method);

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'{method} sign-in is turned off for this account. Sign in with SMS.'**
  String bioRevokedBody(String method);

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Sign in with {method}'**
  String bioSettingRow(String method);

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'Sign in to Movera'**
  String get bioSystemReason;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'fingerprint'**
  String get bioMethodFingerprint;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'face unlock'**
  String get bioMethodFaceUnlock;

  /// v0.18.189 contract.json#biometricSignIn.texts (driver app).
  ///
  /// In en, this message translates to:
  /// **'biometrics'**
  String get bioMethodBiometrics;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 sign-in block, Nordea style).
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get bioWelcomeBack;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 sign-in block, Nordea style).
  ///
  /// In en, this message translates to:
  /// **'Sign in with {method}'**
  String bioQuickButton(String method);

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 final Face ID design, mockups v3 / v2).
  ///
  /// In en, this message translates to:
  /// **'Other method'**
  String get bioOtherMethod;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get bioChoiceBack;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'Sign in to Movera faster and more securely, without an SMS code. Your face is never stored by Movera, it stays on the phone.'**
  String get bioChoiceBodyFace;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'Sign in to Movera faster and more securely, without an SMS code. Your fingerprint is never stored by Movera, it stays on the phone.'**
  String get bioChoiceBodyFinger;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'About {method} and privacy…'**
  String bioChoicePrivacyLink(String method);

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'Use {method}'**
  String bioChoiceUseTitle(String method);

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'Don\'t use {method}'**
  String bioChoiceNoTitle(String method);

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'You can turn it on later in Settings.'**
  String get bioChoiceNoLine;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'Set up later in Settings'**
  String get bioChoiceLater;

  /// v0.18.195 contract.json#biometricSignIn.texts (owner 2026-12-02 Face ID choice screen, driver app).
  ///
  /// In en, this message translates to:
  /// **'Movera never sees your face or fingerprint. The phone compares them itself and only unlocks a random key that exists only on this phone. Movera keeps only a checksum of the key, the phone type and the times.'**
  String get bioPrivacyText;

  /// Owner 2026-12-02: the choice screen after a successful scan, in place of the glyph (bold, black), about 1.5 s.
  ///
  /// In en, this message translates to:
  /// **'Done!'**
  String get bioDoneTitle;

  /// Owner 2026-12-02: the green line under bioDoneTitle (face method).
  ///
  /// In en, this message translates to:
  /// **'Now you sign in with just your face.'**
  String get bioDoneBodyFace;

  /// The green line under bioDoneTitle on a fingerprint phone (the face line would be wrong there).
  ///
  /// In en, this message translates to:
  /// **'Now you sign in with just your fingerprint.'**
  String get bioDoneBodyFinger;

  /// Owner 2026-12-02 (mockup-faceid-login-flow-wait.png): under the green spinner while the server signs in after the scan.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get bioSigningIn;

  /// The white button under "Signing in…" (back to the sign-in screen); also the cancel button of the Android biometric prompt.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get bioSigningInCancel;

  /// The short line on the sign-in screen when the Face ID sign-in got no answer or a server error.
  ///
  /// In en, this message translates to:
  /// **'Could not sign in. Try again.'**
  String get bioSignInError;

  /// Fable round 3: the settings switch could not turn Face ID on (contract texts.switchFailed).
  ///
  /// In en, this message translates to:
  /// **'Could not turn on {method}. Try again.'**
  String bioSwitchFailed(String method);

  /// Fable round 3: the scan is locked after too many tries (contract texts.scanLocked).
  ///
  /// In en, this message translates to:
  /// **'{method} is locked. Try again later or choose Another method.'**
  String bioScanLocked(String method);

  /// Fable round 3: the phone's biometrics do not work right now (contract texts.scanUnavailable).
  ///
  /// In en, this message translates to:
  /// **'{method} is not working right now. Choose Another method.'**
  String bioScanUnavailable(String method);

  /// Fable round 3 (item 30): the system prompt's reason when Face ID is turned on (iOS localizedReason, Android title).
  ///
  /// In en, this message translates to:
  /// **'Turn on quick sign-in to Movera'**
  String get bioEnableReason;

  /// Fable round 4: the phone could not open the Face ID key (an error that is not a cancel, a lockout or broken hardware); contract texts.scanFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open {method}. Try again or choose Another method.'**
  String bioScanFailed(String method);

  /// v0.18.43 §64 (fix job 10): tick on the rating screen at a low rating. The rider is never told.
  ///
  /// In en, this message translates to:
  /// **'Don\'t match me with this rider again'**
  String get dontMatchRiderAgain;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Call failed'**
  String get callFailed;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Calling…'**
  String get callCalling;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get callConnecting;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'In call'**
  String get callConnected;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'The rider is calling'**
  String get callIncomingFromRider;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get callAnswer;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get callDecline;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get callEnd;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get callMute;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Speaker'**
  String get callSpeaker;

  /// v0.18.38 §62 in-app call screen (fix job 8).
  ///
  /// In en, this message translates to:
  /// **'Call ended'**
  String get callEnded;

  /// v0.18.66 §87 (owner 2026-11-11 'Add hint'): under 'Call failed' when the call could not connect within the connect time limit (inAppCalls.texts.connectFailedHint).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Check your network or use chat.'**
  String get callConnectFailedHint;

  /// BQ-V44 (contract v0.18.110 bonusCampaigns.texts.title): the side menu row and the Campaigns screen title on live.
  ///
  /// In en, this message translates to:
  /// **'Campaigns'**
  String get campaignsTitle;

  /// BQ-V44 texts.progressTrips: the server's progress.done and progress.target, plain numbers.
  ///
  /// In en, this message translates to:
  /// **'{done} of {target} trips'**
  String campaignProgressTrips(String done, String target);

  /// BQ-V44 texts.progressHours: done and target are the server's minutes, each written with campaignDuration, e.g. 4 h 20 min of 10 h online.
  ///
  /// In en, this message translates to:
  /// **'{done} of {target} online'**
  String campaignProgressHours(String done, String target);

  /// BQ-V44 texts.earned: the server says earned.
  ///
  /// In en, this message translates to:
  /// **'Earned – added to your next payout'**
  String get campaignEarned;

  /// BQ-V44 texts.startsOn: a scheduled campaign; date is the local start date, e.g. 1 Dec.
  ///
  /// In en, this message translates to:
  /// **'Starts {date}'**
  String campaignStartsOn(String date);

  /// BQ-V44 texts.endsOn: an active or paused campaign; date is the local end date, e.g. 30 Nov.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String campaignEndsOn(String date);

  /// BQ-V44 texts.paused: state chip.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get campaignPaused;

  /// BQ-V44 texts.ended: state chip.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get campaignEnded;

  /// BQ-V44 texts.empty: the server lists no campaign for his zones.
  ///
  /// In en, this message translates to:
  /// **'No campaigns right now'**
  String get campaignsEmpty;

  /// BQ-V44 texts.duration: minutes from the server as hours and minutes, e.g. 4 h 20 min.
  ///
  /// In en, this message translates to:
  /// **'{h} h {m} min'**
  String campaignDuration(int h, int m);

  /// BQ-V44 texts.durationWholeHours: whole hours (no minutes left), e.g. 10 h.
  ///
  /// In en, this message translates to:
  /// **'{h} h'**
  String campaignDurationWholeHours(int h);

  /// BQ-V44: GET /driver/bonuses failed; a Retry button follows. Never shows the demo campaigns.
  ///
  /// In en, this message translates to:
  /// **'Campaigns could not be loaded.'**
  String get campaignsCouldNotLoad;

  /// BQ-V44 (contract EarningsPeriod.bonus): the trip bonuses and campaign bonuses of the period, already inside the total above (net); never added to it again.
  ///
  /// In en, this message translates to:
  /// **'Bonuses (included)'**
  String get earningsBonusIncluded;

  /// Title of a trips campaign on the Campaigns page (wcam7), e.g. 'Bonus 80 kr for 8 trips'; amount is the server's Money.
  ///
  /// In en, this message translates to:
  /// **'Bonus {amount} for {target} trips'**
  String campaignBonusTrips(String amount, String target);

  /// Title of an online-hours campaign (wcam7), e.g. 'Bonus 60 kr for 3 h online'.
  ///
  /// In en, this message translates to:
  /// **'Bonus {amount} for {target} online'**
  String campaignBonusHours(String amount, String target);

  /// Small blue label next to the date of a campaign the driver has not seen yet (wcam7).
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get campaignNew;

  /// Section label above the running and paused campaigns (wcam7).
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get campaignsActive;

  /// Section label above the campaigns that have not started (wcam7).
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get campaignsUpcoming;

  /// Section label above the campaigns that have ended.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get campaignsEndedSection;

  /// No description provided for @cancelNextTripQuestion.
  ///
  /// In en, this message translates to:
  /// **'Cancel the next trip?'**
  String get cancelNextTripQuestion;

  /// No description provided for @cancelThisTripQuestion.
  ///
  /// In en, this message translates to:
  /// **'Cancel this trip?'**
  String get cancelThisTripQuestion;

  /// No description provided for @cancelNextTrip.
  ///
  /// In en, this message translates to:
  /// **'Cancel next trip'**
  String get cancelNextTrip;

  /// No description provided for @cancelTrip.
  ///
  /// In en, this message translates to:
  /// **'Cancel trip'**
  String get cancelTrip;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @noShow.
  ///
  /// In en, this message translates to:
  /// **'No-show'**
  String get noShow;

  /// No description provided for @noShowCanBeApplied.
  ///
  /// In en, this message translates to:
  /// **'No-show can be applied'**
  String get noShowCanBeApplied;

  /// No description provided for @noAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get noAnswer;

  /// No description provided for @noCompletedRidesInThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'No completed rides in this period.'**
  String get noCompletedRidesInThisPeriod;

  /// No description provided for @noCashTripsInThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'No cash trips in this period.'**
  String get noCashTripsInThisPeriod;

  /// No description provided for @noPayoutBalanceUntilPaymentService.
  ///
  /// In en, this message translates to:
  /// **'No payout balance until a payment service is connected.'**
  String get noPayoutBalanceUntilPaymentService;

  /// No description provided for @noAutomaticPayout.
  ///
  /// In en, this message translates to:
  /// **'No automatic payout'**
  String get noAutomaticPayout;

  /// No description provided for @noPayoutsYetLocalPreviewCannot.
  ///
  /// In en, this message translates to:
  /// **'No payouts yet. Local preview cannot invent earnings.'**
  String get noPayoutsYetLocalPreviewCannot;

  /// No description provided for @noPayoutAccountConnected.
  ///
  /// In en, this message translates to:
  /// **'No payout account connected'**
  String get noPayoutAccountConnected;

  /// Cancel reason rider_no_show.
  ///
  /// In en, this message translates to:
  /// **'Rider did not arrive'**
  String get cancelReasonRiderNoShow;

  /// Cancel reason rider_no_show, the line under it.
  ///
  /// In en, this message translates to:
  /// **'The no-show time has passed and the rider is not here'**
  String get cancelReasonRiderNoShowDetail;

  /// Cancel reason rider_requested_cancel.
  ///
  /// In en, this message translates to:
  /// **'Rider asked to cancel'**
  String get cancelReasonRiderRequestedCancel;

  /// Cancel reason rider_requested_cancel, the line under it.
  ///
  /// In en, this message translates to:
  /// **'The rider doesn’t want to continue'**
  String get cancelReasonRiderRequestedCancelDetail;

  /// Cancel reason rider_not_at_pickup.
  ///
  /// In en, this message translates to:
  /// **'Rider not at pickup'**
  String get cancelReasonRiderNotAtPickup;

  /// Cancel reason rider_not_at_pickup, the line under it.
  ///
  /// In en, this message translates to:
  /// **'You arrived but couldn’t find the rider'**
  String get cancelReasonRiderNotAtPickupDetail;

  /// Cancel reason unsafe_pickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup unsafe'**
  String get cancelReasonUnsafePickup;

  /// Cancel reason unsafe_pickup, the line under it.
  ///
  /// In en, this message translates to:
  /// **'You can’t stop there safely'**
  String get cancelReasonUnsafePickupDetail;

  /// Cancel reason vehicle_issue_before_start.
  ///
  /// In en, this message translates to:
  /// **'Vehicle problem'**
  String get cancelReasonVehicleIssueBeforeStart;

  /// Cancel reason vehicle_issue_before_start, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Your car can’t make the trip'**
  String get cancelReasonVehicleIssueBeforeStartDetail;

  /// Cancel reason driver_emergency_before_start.
  ///
  /// In en, this message translates to:
  /// **'Personal emergency'**
  String get cancelReasonDriverEmergencyBeforeStart;

  /// Cancel reason driver_emergency_before_start, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Something urgent came up'**
  String get cancelReasonDriverEmergencyBeforeStartDetail;

  /// Cancel reason other_before_start.
  ///
  /// In en, this message translates to:
  /// **'Other reason'**
  String get cancelReasonOtherBeforeStart;

  /// Cancel reason other_before_start, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Something else stops this pickup'**
  String get cancelReasonOtherBeforeStartDetail;

  /// Cancel reason rider_requested_early_end.
  ///
  /// In en, this message translates to:
  /// **'Rider asked to end the trip'**
  String get cancelReasonRiderRequestedEarlyEnd;

  /// Cancel reason rider_requested_early_end, the line under it.
  ///
  /// In en, this message translates to:
  /// **'The rider wants to leave before the destination'**
  String get cancelReasonRiderRequestedEarlyEndDetail;

  /// Cancel reason safety_concern_on_trip.
  ///
  /// In en, this message translates to:
  /// **'Safety concern'**
  String get cancelReasonSafetyConcernOnTrip;

  /// Cancel reason safety_concern_on_trip, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Continuing the trip may be unsafe'**
  String get cancelReasonSafetyConcernOnTripDetail;

  /// Cancel reason vehicle_issue_on_trip.
  ///
  /// In en, this message translates to:
  /// **'Vehicle problem'**
  String get cancelReasonVehicleIssueOnTrip;

  /// Cancel reason vehicle_issue_on_trip, the line under it.
  ///
  /// In en, this message translates to:
  /// **'A vehicle issue makes it unsafe to continue'**
  String get cancelReasonVehicleIssueOnTripDetail;

  /// Cancel reason accident_or_road_emergency.
  ///
  /// In en, this message translates to:
  /// **'Accident or road emergency'**
  String get cancelReasonAccidentOrRoadEmergency;

  /// Cancel reason accident_or_road_emergency, the line under it.
  ///
  /// In en, this message translates to:
  /// **'An incident or emergency prevents continuing'**
  String get cancelReasonAccidentOrRoadEmergencyDetail;

  /// Cancel reason rider_behavior.
  ///
  /// In en, this message translates to:
  /// **'Rider behavior'**
  String get cancelReasonRiderBehavior;

  /// Cancel reason rider_behavior, the line under it.
  ///
  /// In en, this message translates to:
  /// **'The rider’s behavior requires the trip to end'**
  String get cancelReasonRiderBehaviorDetail;

  /// Cancel reason trip_or_destination_issue.
  ///
  /// In en, this message translates to:
  /// **'Trip or destination issue'**
  String get cancelReasonTripOrDestinationIssue;

  /// Cancel reason trip_or_destination_issue, the line under it.
  ///
  /// In en, this message translates to:
  /// **'A trip detail or destination problem prevents continuing'**
  String get cancelReasonTripOrDestinationIssueDetail;

  /// Cancel reason other_on_trip.
  ///
  /// In en, this message translates to:
  /// **'Other reason'**
  String get cancelReasonOtherOnTrip;

  /// Cancel reason other_on_trip, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Another issue requires the trip to end early'**
  String get cancelReasonOtherOnTripDetail;

  /// Cancel reason scheduled_cannot_make_time.
  ///
  /// In en, this message translates to:
  /// **'I can no longer make the pickup time'**
  String get cancelReasonScheduledCannotMakeTime;

  /// Cancel reason scheduled_vehicle_issue.
  ///
  /// In en, this message translates to:
  /// **'Vehicle issue'**
  String get cancelReasonScheduledVehicleIssue;

  /// Cancel reason scheduled_personal_emergency.
  ///
  /// In en, this message translates to:
  /// **'Personal emergency'**
  String get cancelReasonScheduledPersonalEmergency;

  /// Cancel reason scheduled_pickup_too_far.
  ///
  /// In en, this message translates to:
  /// **'Pickup is too far from me'**
  String get cancelReasonScheduledPickupTooFar;

  /// Cancel reason scheduled_trip_details.
  ///
  /// In en, this message translates to:
  /// **'Trip details no longer work for me'**
  String get cancelReasonScheduledTripDetails;

  /// Cancel reason scheduled_other.
  ///
  /// In en, this message translates to:
  /// **'Other reason'**
  String get cancelReasonScheduledOther;

  /// Cancel reason next_trip_current_running_late.
  ///
  /// In en, this message translates to:
  /// **'Current trip is taking longer'**
  String get cancelReasonNextTripCurrentRunningLate;

  /// Cancel reason next_trip_current_running_late, the line under it.
  ///
  /// In en, this message translates to:
  /// **'You can’t reach the next pickup in time'**
  String get cancelReasonNextTripCurrentRunningLateDetail;

  /// Cancel reason next_trip_pickup_too_far.
  ///
  /// In en, this message translates to:
  /// **'Too far from the pickup'**
  String get cancelReasonNextTripPickupTooFar;

  /// Cancel reason next_trip_pickup_too_far, the line under it.
  ///
  /// In en, this message translates to:
  /// **'The next pickup is further than expected'**
  String get cancelReasonNextTripPickupTooFarDetail;

  /// Cancel reason next_trip_rider_requested.
  ///
  /// In en, this message translates to:
  /// **'Rider asked me to cancel'**
  String get cancelReasonNextTripRiderRequested;

  /// Cancel reason next_trip_rider_requested, the line under it.
  ///
  /// In en, this message translates to:
  /// **'The next rider doesn’t want the trip'**
  String get cancelReasonNextTripRiderRequestedDetail;

  /// Cancel reason next_trip_vehicle_issue.
  ///
  /// In en, this message translates to:
  /// **'Problem with the car'**
  String get cancelReasonNextTripVehicleIssue;

  /// Cancel reason next_trip_vehicle_issue, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Your car can’t make the next trip'**
  String get cancelReasonNextTripVehicleIssueDetail;

  /// Cancel reason next_trip_driver_emergency.
  ///
  /// In en, this message translates to:
  /// **'Personal emergency'**
  String get cancelReasonNextTripDriverEmergency;

  /// Cancel reason next_trip_driver_emergency, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Something urgent came up'**
  String get cancelReasonNextTripDriverEmergencyDetail;

  /// Cancel reason next_trip_other.
  ///
  /// In en, this message translates to:
  /// **'Other reason'**
  String get cancelReasonNextTripOther;

  /// Cancel reason next_trip_other, the line under it.
  ///
  /// In en, this message translates to:
  /// **'Something else stops the next trip'**
  String get cancelReasonNextTripOtherDetail;

  /// Cancel reason pickup_incorrect.
  ///
  /// In en, this message translates to:
  /// **'Pickup point is incorrect'**
  String get cancelReasonPickupIncorrect;

  /// Cancel reason wrong_ride_option.
  ///
  /// In en, this message translates to:
  /// **'I chose the wrong ride option'**
  String get cancelReasonWrongRideOption;

  /// Cancel reason requested_by_mistake.
  ///
  /// In en, this message translates to:
  /// **'I requested the ride by mistake'**
  String get cancelReasonRequestedByMistake;

  /// Cancel reason wait_too_long.
  ///
  /// In en, this message translates to:
  /// **'The wait is taking too long'**
  String get cancelReasonWaitTooLong;

  /// Cancel reason destination_change.
  ///
  /// In en, this message translates to:
  /// **'Destination needs to be changed'**
  String get cancelReasonDestinationChange;

  /// Cancel reason driver_not_suitable.
  ///
  /// In en, this message translates to:
  /// **'Driver/ride details are not suitable'**
  String get cancelReasonDriverNotSuitable;

  /// Cancel reason plans_changed.
  ///
  /// In en, this message translates to:
  /// **'Plans changed'**
  String get cancelReasonPlansChanged;

  /// Cancel reason something_else.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get cancelReasonSomethingElse;

  /// No description provided for @noNotificationsYet.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get noNotificationsYet;

  /// No description provided for @cancelRateTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancelation Rate'**
  String get cancelRateTitle;

  /// No description provided for @cancelRateKeepLow.
  ///
  /// In en, this message translates to:
  /// **'Keep your cancel rate low to keep full access to trips'**
  String get cancelRateKeepLow;

  /// No description provided for @cancelRateEveryCancelCounts.
  ///
  /// In en, this message translates to:
  /// **'Every cancel counts, whatever the reason.'**
  String get cancelRateEveryCancelCounts;

  /// No description provided for @cancelRateHowCalculated.
  ///
  /// In en, this message translates to:
  /// **'How your cancelation is calculated'**
  String get cancelRateHowCalculated;

  /// No description provided for @cancelRateHowBody.
  ///
  /// In en, this message translates to:
  /// **'Your cancellation rate is calculated based on the number of trips you cancel compared to the total trips you confirm. We use your last 100 confirmed trip requests to determine this percentage.'**
  String get cancelRateHowBody;

  /// No description provided for @cancelRateWhyMatters.
  ///
  /// In en, this message translates to:
  /// **'Why cancelation rate matters'**
  String get cancelRateWhyMatters;

  /// No description provided for @cancelRateWhyBody.
  ///
  /// In en, this message translates to:
  /// **'A high cancellation rate affects the reliability of our service and can impact your ability to get ride requests. Maintaining a low cancellation rate helps ensure better service for all users.'**
  String get cancelRateWhyBody;

  /// Contract v0.18.7 pickupWaiting.feeAmountsShown.texts.noShowConfirm (G5 Q6): waiting.noShowDriverShare.
  ///
  /// In en, this message translates to:
  /// **'Mark as no-show? You get {amount}'**
  String noShowConfirmYouGet(Object amount);

  /// Contract v0.18.7 pickupWaiting.feeAmountsShown.texts.noShowConfirmNoFee (G5 Q6).
  ///
  /// In en, this message translates to:
  /// **'Mark as no-show? No fee'**
  String get noShowConfirmNoFee;

  /// Contract v0.18.7 pickupWaiting.terms.texts.cancelAfterArrived (G5 Q2): shown when terms.cancelAfterArrivedIsNoShow.
  ///
  /// In en, this message translates to:
  /// **'Cancelling after the driver has arrived and the free waiting is over counts as a no-show'**
  String get cancelAfterArrivedNote;

  /// G5 checker round 2: the no-show moment from the server (waiting.noShowAt), local clock time.
  ///
  /// In en, this message translates to:
  /// **'Can be applied from {time} if the rider has not arrived.'**
  String noShowFromTime(Object time);

  /// Finder L8 (owner 2026-11-07): subtitle of the cash sheet when the driver ended the trip with the rider on board (End trip early).
  ///
  /// In en, this message translates to:
  /// **'You ended the trip early'**
  String get driverEndedEarlyCollect;

  /// The pop-up after a cancel reason: the small word over the reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get csDriverReasonLabel;

  /// The pop-up after a cancel reason: back to the reasons.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get csDriverChangeReason;

  /// The pop-up after a reason with the rider in the car: the red button.
  ///
  /// In en, this message translates to:
  /// **'End early'**
  String get csDriverEndEarly;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverWhySub (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Choose the reason that fits best.'**
  String get csDriverWhySub;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverContinue (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get csDriverContinue;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverCancelThisQ (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Cancel this ride?'**
  String get csDriverCancelThisQ;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverReasonLine (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String csDriverReasonLine(String reason);

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverSentToOther (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'The ride is sent to another driver.'**
  String get csDriverSentToOther;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverWaitedSub (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'You have waited {minutes} min at the pickup.'**
  String csDriverWaitedSub(String minutes);

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverNoShowQ (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Mark as no-show?'**
  String get csDriverNoShowQ;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverNoShowFee (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'No-show fee'**
  String get csDriverNoShowFee;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverNoShowNotCounted (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Does not count on your cancellation rate.'**
  String get csDriverNoShowNotCounted;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverMarkNoShow (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Mark no-show'**
  String get csDriverMarkNoShow;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverWaitMore (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Wait a little longer'**
  String get csDriverWaitMore;

  /// v0.18.186 contract.json#upgradeWhileSearching.texts.driverScheduledNote (cancel screens, owner 2026-11-29 mockup-v1).
  ///
  /// In en, this message translates to:
  /// **'Free cancellation until {window} before pickup. Less than {window} before, the cancellation is late and can lead to a pause.'**
  String csDriverScheduledNote(String window);

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Title of the make picker sheet (Lägg till bil / Lägg till fordon, Märke field).
  ///
  /// In en, this message translates to:
  /// **'Choose make'**
  String get carPickMake;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Title of the model picker sheet.
  ///
  /// In en, this message translates to:
  /// **'Choose model'**
  String get carPickModel;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Search field hint in the make picker.
  ///
  /// In en, this message translates to:
  /// **'Search make'**
  String get carSearchMake;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Search field hint in the model picker.
  ///
  /// In en, this message translates to:
  /// **'Search model'**
  String get carSearchModel;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Header above the A-Z list of makes.
  ///
  /// In en, this message translates to:
  /// **'Makes'**
  String get carMakesHeader;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Header above the list of models.
  ///
  /// In en, this message translates to:
  /// **'Models'**
  String get carModelsHeader;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Bottom row of every list when the search is empty: the driver types the make/model himself.
  ///
  /// In en, this message translates to:
  /// **'Other – type it'**
  String get carOtherTypeIt;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Line under the Other row in the make picker.
  ///
  /// In en, this message translates to:
  /// **'Can\'t find your car? Type the make.'**
  String get carOtherMakeHelp;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Line under the Other row in the model picker.
  ///
  /// In en, this message translates to:
  /// **'Can\'t find your model? Type the model.'**
  String get carOtherModelHelp;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): The search finds no make.
  ///
  /// In en, this message translates to:
  /// **'No make found for \"{query}\".'**
  String carNoMakeMatch(String query);

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): The search finds no model.
  ///
  /// In en, this message translates to:
  /// **'No model found for \"{query}\".'**
  String carNoModelMatch(String query);

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Bottom row when the search has text: save the typed text as is (optional; closing also saves it when nothing matches).
  ///
  /// In en, this message translates to:
  /// **'Use \"{query}\"'**
  String carUseTyped(String query);

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Line under the Use row.
  ///
  /// In en, this message translates to:
  /// **'Saved as you typed it.'**
  String get carSavedAsTyped;

  /// v0.18.178 contract.json#carCatalogue (owner 2026-11-28 car make/model picker; owner OK of the 14 texts pending): Link under a typed make/model field: back to the picker.
  ///
  /// In en, this message translates to:
  /// **'Pick from the list'**
  String get carBackToList;

  /// My bank: title while the driver has no active payout account (contract v0.18.223 cardPayments.driverApp; owner 2026-12-14).
  ///
  /// In en, this message translates to:
  /// **'Add bank to get paid'**
  String get payoutAddBankTitle;

  /// My bank: why to add the bank (owner: driver without bank still gets card rides; money kept, all paid when bank added; weekly; Movera pays fee).
  ///
  /// In en, this message translates to:
  /// **'You still get card and Apple Pay rides without a bank. Your money is kept and all of it is paid out when you add your bank. Payouts are weekly; Movera pays the card fee.'**
  String get payoutAddBankBody;

  /// My bank: card-ride money kept until the bank is added (DriverPayoutAccount.heldBalance).
  ///
  /// In en, this message translates to:
  /// **'Waiting for you: {amount}'**
  String payoutHeldBalance(String amount);

  /// My bank: opens Stripe's own page (Connect Express) in the browser.
  ///
  /// In en, this message translates to:
  /// **'Add bank'**
  String get payoutAddBankButton;

  /// My bank: the Stripe onboarding was started but not finished (status pending).
  ///
  /// In en, this message translates to:
  /// **'Finish adding bank'**
  String get payoutFinishBankButton;

  /// My bank: payout account active.
  ///
  /// In en, this message translates to:
  /// **'Bank added: card rides are paid every week'**
  String get payoutActiveTitle;

  /// My bank: date of the next weekly payout.
  ///
  /// In en, this message translates to:
  /// **'Next payout: {date}'**
  String payoutNextPayout(String date);

  /// My bank: GET /driver/payout-account failed; never a made-up amount.
  ///
  /// In en, this message translates to:
  /// **'Could not load your bank details. Try again.'**
  String get payoutLoadFailed;

  /// My bank: the onboarding link could not be made or opened.
  ///
  /// In en, this message translates to:
  /// **'Could not open the bank page. Try again.'**
  String get payoutLinkFailed;

  /// Collect sheet and ride lines on a card or Apple Pay trip (contract v0.18.223 cardPayments.driverApp).
  ///
  /// In en, this message translates to:
  /// **'Paid by card – collect nothing'**
  String get paidByCardCollectNothing;

  /// Collect sheet subtitle on a card or Apple Pay trip.
  ///
  /// In en, this message translates to:
  /// **'The rider paid in the app. Take no money from the rider.'**
  String get paidByCardCollectNothingSub;

  /// Payment method name: Apple Pay (contract PaymentMethod apple_pay).
  ///
  /// In en, this message translates to:
  /// **'Apple Pay'**
  String get paymentApplePay;

  /// Payment method name: Google Pay (contract PaymentMethod google_pay, v0.18.223 cardPayments.googlePay; text only, no logo).
  ///
  /// In en, this message translates to:
  /// **'Google Pay'**
  String get paymentGooglePay;

  /// My bank: a driver of a cash-only country (Tunisia) cannot add a bank for Stripe payouts; also POST /driver/payout-account/onboarding-link 409 conflict reason payout_country_not_supported. Verbatim contract.json#cardPayments.errorTexts (Fable 2 payment review 2026-12-14).
  ///
  /// In en, this message translates to:
  /// **'Bank payouts are not offered in your country.'**
  String get payErrPayoutCountryNotSupported;

  /// My bank: POST /driver/payout-account/onboarding-link 503 reason payout_onboarding_unavailable (Stripe not configured). Verbatim contract.json#cardPayments.errorTexts.
  ///
  /// In en, this message translates to:
  /// **'Adding a bank is not available now.'**
  String get payErrPayoutOnboardingUnavailable;

  /// Pay Movera by card: POST /driver/pay-movera/pay 503 reason payments_unavailable. Verbatim contract.json#cardPayments.errorTexts.
  ///
  /// In en, this message translates to:
  /// **'Card payment is not available now.'**
  String get payErrPaymentsUnavailable;

  /// No description provided for @noticePaysInCarTitle.
  ///
  /// In en, this message translates to:
  /// **'The rider pays in the car'**
  String get noticePaysInCarTitle;

  /// contract.json#cardPayments.renewalRefused.texts.driver_rider_pays_in_car, word for word
  ///
  /// In en, this message translates to:
  /// **'Take {amount} at the end of the ride.'**
  String noticePaysInCarBody(String amount);

  /// Trip island: the rider switched the ride to pay in car during the ride (from the Movera wallet, contract v0.18.223 cardPayments.switchMethod / methodLocked); amount = the server's cashToCollect.
  ///
  /// In en, this message translates to:
  /// **'Payment changed: collect {amount} in cash'**
  String paymentSwitchedToCash(String amount);

  /// My bank and wallet: a bank change pause runs (DriverPayoutAccount.bankHold; contract v0.18.226 payoutHold.bankChange.driverAppTexts.paused, owner Q4). until = date and time in the phone's time zone.
  ///
  /// In en, this message translates to:
  /// **'Payouts paused until {until} because your bank account was changed.'**
  String payoutPausedBankChange(String until);

  /// The end of a payout pause, put in payoutPausedBankChange: 19 Dec 2026 at 11:00.
  ///
  /// In en, this message translates to:
  /// **'{date} at {time}'**
  String payoutUntilAt(String date, String time);

  /// Pay Movera by card: POST /driver/pay-movera/pay 409 reason payment_processing (the last payment is not done yet; the server never starts a second one).
  ///
  /// In en, this message translates to:
  /// **'Your last payment is still being processed. You can make a new one when it is done.'**
  String get payErrPaymentProcessing;

  /// Pay Movera by card: POST /driver/pay-movera/pay 409 reason nothing_owed. The screen then reads the amount again.
  ///
  /// In en, this message translates to:
  /// **'You owe Movera nothing right now.'**
  String get payErrNothingOwed;

  /// My bank and Pay Movera: 404 reason no_country. A driver who is not approved picks the country at sign-in; for an approved driver only Movera can set it (contract.json#driverCountryFirst).
  ///
  /// In en, this message translates to:
  /// **'Your account has no country yet. Contact Movera support to add it.'**
  String get payErrNoCountry;

  /// Wallet, the Payout account row: his bank is active (GET /driver/payout-account). Never the bank's name or number.
  ///
  /// In en, this message translates to:
  /// **'Bank added'**
  String get payoutBankAdded;

  /// My bank: a fleet's driver who is not its owner gets no bank page: POST /driver/payout-account/onboarding-link 409 conflict reason payout_goes_to_company (server #444). Shown at once when the profile on the phone says so. Words: Fable 3, 2026-12-22.
  ///
  /// In en, this message translates to:
  /// **'You drive for a fleet, so your payouts go to the fleet. Ask the fleet owner about your pay. For money from before you joined, contact Movera support.'**
  String get payErrPayoutGoesToFleet;

  /// My bank and wallet: a fleet's driver who is not its owner (Driver.payoutTo fleet); the fleet's name is not known (server #444).
  ///
  /// In en, this message translates to:
  /// **'The money from your card rides goes to your fleet.'**
  String get payoutToFleet;

  /// The same, with the fleet's name.
  ///
  /// In en, this message translates to:
  /// **'The money from your card rides goes to your fleet, {name}.'**
  String payoutToFleetNamed(String name);

  /// My bank and wallet: DriverPayoutAccount.payoutPause.reason left_company (server #444): the driver left or was removed from a fleet with money earned there.
  ///
  /// In en, this message translates to:
  /// **'Your payouts are paused. You are no longer in the fleet. The money from your card rides there goes to the fleet, and Movera is checking it first. Questions? Contact Movera support.'**
  String get payoutPausedLeftFleet;

  /// My bank and wallet: DriverPayoutAccount.payoutPause.reason admin, or one this app does not know.
  ///
  /// In en, this message translates to:
  /// **'Your payouts are paused. Contact Movera support.'**
  String get payoutPausedByMovera;

  /// The driver's booked ride, before the server's amount. Verbatim contract.json#finish.paymentMethods.texts.cash.
  ///
  /// In en, this message translates to:
  /// **'Pay in car'**
  String get bookedPayInCar;

  /// My bank, over the total while the bank is not approved. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you'**
  String get bankWaitingForYou;

  /// My bank, under the total while the bank is not approved. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'You get this total when your bank is approved.'**
  String get bankTotalWhenApproved;

  /// My bank, under the total when the bank is approved. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'All your waiting weeks are included.'**
  String get bankAllWeeksIncluded;

  /// My bank, the button when there is no bank. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get bankRowAdd;

  /// My bank, the button when there is a bank. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get bankRowChange;

  /// My bank, the title over the waiting weeks. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Payouts'**
  String get bankPayouts;

  /// My bank, under a waiting week without a bank. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Waiting for bank details'**
  String get bankWeekNeedsBank;

  /// My bank, under a waiting week while the bank is checked. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Waiting for review'**
  String get bankWeekInReview;

  /// My bank, under a waiting week when the bank is approved. French: the approved picture; en/sv PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Payout on {date}'**
  String bankWeekPayoutOn(String date);

  /// 403 reauth_required on the bank form (the same rule as contactReauthRequired). PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Sign in again first, then save your bank account'**
  String get bankErrSignInAgain;

  /// 409 recent_contact_change on the bank form. PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'You changed your phone number or e-mail recently. For your safety, wait a few days before you save a bank account.'**
  String get bankErrRecentContactChange;

  /// IBAN of another country on the bank form. PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'The bank account must be in Sweden or France.'**
  String get bankErrIbanCountry;

  /// Any other failed save of the bank form. PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Could not save your bank account. Try again.'**
  String get bankErrNotSaved;

  /// contract.json#driverBankDetails.refusalTexts.own, word for word. PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'The account holder\'s name must be your own name, {first} {last}. Check the name and try again.'**
  String bankErrHolderOwn(String first, String last);

  /// contract.json#driverBankDetails.refusalTexts.company, word for word. PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'The account holder\'s name must be the company owner\'s name, {first} {last}. Check the name and try again.'**
  String bankErrHolderCompany(String first, String last);

  /// The owner's words, 26 Dec 2026: a company's driver (not its owner) taps the bank on My bank, or the server refuses his save (company_driver_no_bank).
  ///
  /// In en, this message translates to:
  /// **'You are connected to your fleet\'s bank.'**
  String get bankFleetConnected;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Problem? Use Support or SOS'**
  String get chatHeaderLine;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Translate to {language}'**
  String chatTranslateTo(String language);

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'See original'**
  String get chatSeeOriginal;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Translation coming soon'**
  String get chatTranslationComingSoon;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Translation is turned off'**
  String get chatTranslationOff;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Could not translate. Try again.'**
  String get chatTranslationFailed;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get chatOwnLanguageName;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get chatAutomatic;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'From {name}'**
  String chatCardFrom(String name);

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get chatCardOpen;

  /// v0.18.56 §78 G9 part 2 chat (owner Q79–Q85, 2026-11-10).
  ///
  /// In en, this message translates to:
  /// **'Quick replies'**
  String get chatQuickReplies;

  /// Title of the driver's cleaning fee page (decision 187 picture, left side).
  ///
  /// In en, this message translates to:
  /// **'Dirty car?'**
  String get cleaningFeeTitle;

  /// Line under the title of the cleaning fee page.
  ///
  /// In en, this message translates to:
  /// **'Take photos. We help you get the cleaning paid.'**
  String get cleaningFeeIntro;

  /// Tile that adds a photo of the dirty car.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get cleaningFeeAddPhoto;

  /// Screen reader label of the button that removes one photo.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get cleaningFeeRemovePhoto;

  /// Label above the amount the driver asks for.
  ///
  /// In en, this message translates to:
  /// **'Cleaning cost'**
  String get cleaningFeeCost;

  /// The ride the claim is about: when it ended and the rider's first name.
  ///
  /// In en, this message translates to:
  /// **'{when} · Ride with {name}'**
  String cleaningFeeRide(String when, String name);

  /// Button that sends the cleaning fee claim.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get cleaningFeeSend;

  /// Shown when sending the claim failed; the photos and amount are kept.
  ///
  /// In en, this message translates to:
  /// **'Could not send. Try again.'**
  String get cleaningFeeSendFailed;

  /// Shown when the page could not load the ride's claim details.
  ///
  /// In en, this message translates to:
  /// **'Could not load. Try again.'**
  String get cleaningFeeLoadFailed;

  /// The time to ask after the ride has ended.
  ///
  /// In en, this message translates to:
  /// **'Too late to ask: it was possible until {time}.'**
  String cleaningFeeTooLate(String time);

  /// Title of the page once the claim is sent.
  ///
  /// In en, this message translates to:
  /// **'Cleaning fee'**
  String get cleaningFeeSentTitle;

  /// Step 1 of a sent claim.
  ///
  /// In en, this message translates to:
  /// **'Photos sent'**
  String get cleaningFeeStepPhotos;

  /// Step 2 of a sent claim (same words as the customer's page).
  ///
  /// In en, this message translates to:
  /// **'Checked by our support'**
  String get cleaningFeeStepSupport;

  /// Step 3 of a sent claim: the money is the driver's.
  ///
  /// In en, this message translates to:
  /// **'Paid to you'**
  String get cleaningFeeStepPaid;

  /// Step 2 when support said no.
  ///
  /// In en, this message translates to:
  /// **'Not approved by our support'**
  String get cleaningFeeRefused;

  /// Label of the required words of a cleaning fee claim (CleaningClaimUpload.words).
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get cleaningFeeWordsLabel;

  /// Trip details: opens the cleaning fee page; shown only when the server says the zone has it.
  ///
  /// In en, this message translates to:
  /// **'Report a dirty car'**
  String get cleaningFeeReport;

  /// Under the big time left on the Driving logs page (wlog3), e.g. '6 h 40 min' / 'left to drive'.
  ///
  /// In en, this message translates to:
  /// **'left to drive'**
  String get logsLeftToDrive;

  /// Driving logs page, under the car, while the driver has not reached the limit.
  ///
  /// In en, this message translates to:
  /// **'You can drive now'**
  String get logsCanDriveNow;

  /// Driving logs row title: the time driven since the last full rest.
  ///
  /// In en, this message translates to:
  /// **'Driven'**
  String get logsDriven;

  /// Driving logs row, second line of Driven: only driving to pickups and on trips counts.
  ///
  /// In en, this message translates to:
  /// **'To pickups and on trips'**
  String get logsDrivenWhat;

  /// Driving logs row title: the most driving time allowed.
  ///
  /// In en, this message translates to:
  /// **'Driving limit'**
  String get logsLimit;

  /// Driving logs row, second line of Driving limit (the server counts at most the last 24 hours).
  ///
  /// In en, this message translates to:
  /// **'In 24 hours'**
  String get logsLimitWhen;

  /// Driving logs row title: the offline time that starts the count again.
  ///
  /// In en, this message translates to:
  /// **'Rest'**
  String get logsRest;

  /// Driving logs row, second line of Rest.
  ///
  /// In en, this message translates to:
  /// **'Offline in a row, then it starts again'**
  String get logsRestWhat;

  /// No description provided for @fleetJoinTitle.
  ///
  /// In en, this message translates to:
  /// **'Join your fleet'**
  String get fleetJoinTitle;

  /// No description provided for @fleetJoinBody.
  ///
  /// In en, this message translates to:
  /// **'Your fleet owner shares the Movera code with you. Enter it with the owner’s name and e-mail as registered with Movera.'**
  String get fleetJoinBody;

  /// No description provided for @fleetJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get fleetJoin;

  /// No description provided for @fleetJoined.
  ///
  /// In en, this message translates to:
  /// **'You’re in {name}.'**
  String fleetJoined(Object name);

  /// No description provided for @fleetJoinMismatch.
  ///
  /// In en, this message translates to:
  /// **'The code, the owner’s name and e-mail don’t match a fleet. Check them with your fleet owner.'**
  String get fleetJoinMismatch;

  /// No description provided for @fleetAlreadyIn.
  ///
  /// In en, this message translates to:
  /// **'You’re already in a fleet. Leave it first.'**
  String get fleetAlreadyIn;

  /// Contract v0.18.109 (BQ-FLEETCUR, owner 2026-11-15): 409 fleet_other_country, a fleet works in one country.
  ///
  /// In en, this message translates to:
  /// **'The driver and the fleet are in different countries. A fleet works in one country only.'**
  String get fleetOtherCountry;

  /// No description provided for @fleetAccountHasOwn.
  ///
  /// In en, this message translates to:
  /// **'A fleet account has its own fleet.'**
  String get fleetAccountHasOwn;

  /// No description provided for @fleetOnTrip.
  ///
  /// In en, this message translates to:
  /// **'Finish the trip first.'**
  String get fleetOnTrip;

  /// No description provided for @fleetOwnerCannotLeave.
  ///
  /// In en, this message translates to:
  /// **'The owner can’t leave the fleet.'**
  String get fleetOwnerCannotLeave;

  /// No description provided for @fleetNotInOne.
  ///
  /// In en, this message translates to:
  /// **'You’re not in a fleet.'**
  String get fleetNotInOne;

  /// No description provided for @fleetOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the fleet owner can do that.'**
  String get fleetOwnerOnly;

  /// No description provided for @fleetYourCompany.
  ///
  /// In en, this message translates to:
  /// **'Your company'**
  String get fleetYourCompany;

  /// No description provided for @fleetYourFleet.
  ///
  /// In en, this message translates to:
  /// **'Your fleet'**
  String get fleetYourFleet;

  /// No description provided for @fleetCode.
  ///
  /// In en, this message translates to:
  /// **'Fleet code'**
  String get fleetCode;

  /// No description provided for @fleetCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Share it with your drivers together with your name and e-mail.'**
  String get fleetCodeHint;

  /// No description provided for @fleetCodeWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Movera’s approval'**
  String get fleetCodeWaiting;

  /// No description provided for @fleetCodeShareText.
  ///
  /// In en, this message translates to:
  /// **'Join {name} on Movera Driver. Code: {code}. Owner: {owner}, {email}.'**
  String fleetCodeShareText(
    Object name,
    Object code,
    Object owner,
    Object email,
  );

  /// No description provided for @fleetShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get fleetShare;

  /// No description provided for @fleetCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get fleetCopy;

  /// No description provided for @fleetCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get fleetCodeCopied;

  /// No description provided for @fleetDrivers.
  ///
  /// In en, this message translates to:
  /// **'Drivers'**
  String get fleetDrivers;

  /// No description provided for @fleetNoDrivers.
  ///
  /// In en, this message translates to:
  /// **'No drivers yet. Share your code.'**
  String get fleetNoDrivers;

  /// No description provided for @fleetRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get fleetRemove;

  /// No description provided for @fleetRemoveDriverQ.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from your fleet?'**
  String fleetRemoveDriverQ(Object name);

  /// No description provided for @fleetCars.
  ///
  /// In en, this message translates to:
  /// **'Cars'**
  String get fleetCars;

  /// No description provided for @fleetNoCars.
  ///
  /// In en, this message translates to:
  /// **'No cars yet.'**
  String get fleetNoCars;

  /// No description provided for @fleetNoCarsMember.
  ///
  /// In en, this message translates to:
  /// **'Your fleet has no approved car yet.'**
  String get fleetNoCarsMember;

  /// No description provided for @fleetAddCar.
  ///
  /// In en, this message translates to:
  /// **'Add car'**
  String get fleetAddCar;

  /// No description provided for @fleetChooseCar.
  ///
  /// In en, this message translates to:
  /// **'Choose this car'**
  String get fleetChooseCar;

  /// No description provided for @fleetYourCar.
  ///
  /// In en, this message translates to:
  /// **'Your car'**
  String get fleetYourCar;

  /// No description provided for @fleetInUse.
  ///
  /// In en, this message translates to:
  /// **'In use by another driver'**
  String get fleetInUse;

  /// No description provided for @fleetPickedBy.
  ///
  /// In en, this message translates to:
  /// **'Picked by {name}'**
  String fleetPickedBy(Object name);

  /// No description provided for @fleetLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave fleet'**
  String get fleetLeave;

  /// No description provided for @fleetLeaveQ.
  ///
  /// In en, this message translates to:
  /// **'Leave {name}? The money from your card rides here stays with the fleet. If a payout is still open, your payouts are paused until Movera has checked it. To join another fleet you need a new code.'**
  String fleetLeaveQ(Object name);

  /// No description provided for @fleetCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your fleet.'**
  String get fleetCouldNotLoad;

  /// No description provided for @fleetStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval'**
  String get fleetStatusPending;

  /// No description provided for @fleetStatusBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get fleetStatusBlocked;

  /// No description provided for @fleetVehicleInUse.
  ///
  /// In en, this message translates to:
  /// **'Another driver is driving this car right now.'**
  String get fleetVehicleInUse;

  /// No description provided for @fleetVehicleNotApproved.
  ///
  /// In en, this message translates to:
  /// **'This car isn’t approved yet.'**
  String get fleetVehicleNotApproved;

  /// No description provided for @fleetVehicleNotYours.
  ///
  /// In en, this message translates to:
  /// **'This car isn’t your fleet’s.'**
  String get fleetVehicleNotYours;

  /// No description provided for @fleetPlateTaken.
  ///
  /// In en, this message translates to:
  /// **'A car with this plate is already registered.'**
  String get fleetPlateTaken;

  /// No description provided for @fleetCarAdded.
  ///
  /// In en, this message translates to:
  /// **'Car added. Movera checks it.'**
  String get fleetCarAdded;

  /// No description provided for @fleetCouldNotAddCar.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t add the car. Try again.'**
  String get fleetCouldNotAddCar;

  /// No description provided for @fleetCouldNotPick.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t choose the car. Try again.'**
  String get fleetCouldNotPick;

  /// No description provided for @fleetColour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get fleetColour;

  /// No description provided for @fleetPlate.
  ///
  /// In en, this message translates to:
  /// **'Plate'**
  String get fleetPlate;

  /// No description provided for @fleetSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats'**
  String get fleetSeats;

  /// No description provided for @fleetCarTypes.
  ///
  /// In en, this message translates to:
  /// **'Car types'**
  String get fleetCarTypes;

  /// No description provided for @fleetMemberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 driver} other{{count} drivers}}'**
  String fleetMemberCount(int count);

  /// No description provided for @fleetCarCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 car} other{{count} cars}}'**
  String fleetCarCount(int count);

  /// No description provided for @fleetOrgNumber.
  ///
  /// In en, this message translates to:
  /// **'Org. no. {number}'**
  String fleetOrgNumber(Object number);

  /// No description provided for @fleetOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get fleetOnline;

  /// No description provided for @fleetOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get fleetOffline;

  /// No description provided for @fleetCarSeatsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 seat} other{{count} seats}}'**
  String fleetCarSeatsCount(int count);

  /// No description provided for @fleetJoinLink.
  ///
  /// In en, this message translates to:
  /// **'Join a fleet'**
  String get fleetJoinLink;

  /// No description provided for @fleetVehiclesAwait.
  ///
  /// In en, this message translates to:
  /// **'Your fleet adds its cars; you pick the one you drive here.'**
  String get fleetVehiclesAwait;

  /// No description provided for @fleetRequestPending.
  ///
  /// In en, this message translates to:
  /// **'You already asked a fleet. Wait for its answer or cancel that request.'**
  String get fleetRequestPending;

  /// No description provided for @fleetInvitePending.
  ///
  /// In en, this message translates to:
  /// **'That number already has an open invitation.'**
  String get fleetInvitePending;

  /// No description provided for @fleetInviteLimitSent.
  ///
  /// In en, this message translates to:
  /// **'Your fleet has sent {max} invitations in the last 24 hours.'**
  String fleetInviteLimitSent(String max);

  /// No description provided for @fleetInviteLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Your fleet has sent the most invitations allowed in 24 hours.'**
  String get fleetInviteLimitReached;

  /// No description provided for @fleetInviteLimitLater.
  ///
  /// In en, this message translates to:
  /// **'Try again later.'**
  String get fleetInviteLimitLater;

  /// No description provided for @fleetInviteLimitAfter.
  ///
  /// In en, this message translates to:
  /// **'Try again after {time}.'**
  String fleetInviteLimitAfter(String time);

  /// No description provided for @fleetOwnPhone.
  ///
  /// In en, this message translates to:
  /// **'That is your own number.'**
  String get fleetOwnPhone;

  /// No description provided for @fleetInvalidPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter the number in international form, e.g. +46 70 123 45 67.'**
  String get fleetInvalidPhone;

  /// No description provided for @fleetNotApprovedYet.
  ///
  /// In en, this message translates to:
  /// **'Movera has not approved your fleet yet. You can invite drivers after that.'**
  String get fleetNotApprovedYet;

  /// No description provided for @fleetInvitationExpired.
  ///
  /// In en, this message translates to:
  /// **'This invitation has expired.'**
  String get fleetInvitationExpired;

  /// No description provided for @fleetInvitationGone.
  ///
  /// In en, this message translates to:
  /// **'This invitation is no longer open.'**
  String get fleetInvitationGone;

  /// No description provided for @fleetADriver.
  ///
  /// In en, this message translates to:
  /// **'A driver'**
  String get fleetADriver;

  /// No description provided for @fleetRequestBodyOwner.
  ///
  /// In en, this message translates to:
  /// **'Wants to join your fleet with your code.'**
  String get fleetRequestBodyOwner;

  /// No description provided for @fleetInviteWaitsSignUp.
  ///
  /// In en, this message translates to:
  /// **'Invited. Waiting for this number to sign up in Movera Driver.'**
  String get fleetInviteWaitsSignUp;

  /// No description provided for @fleetInviteWaitsAnswer.
  ///
  /// In en, this message translates to:
  /// **'Invited. Waiting for the driver’s answer.'**
  String get fleetInviteWaitsAnswer;

  /// No description provided for @fleetInviteBodyDriver.
  ///
  /// In en, this message translates to:
  /// **'Invites you to its fleet. Accept to drive its cars; Movera then checks your documents.'**
  String get fleetInviteBodyDriver;

  /// No description provided for @fleetRequestWaitsOwner.
  ///
  /// In en, this message translates to:
  /// **'Your request is sent. The fleet owner accepts it in the app.'**
  String get fleetRequestWaitsOwner;

  /// No description provided for @fleetInviteNew.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get fleetInviteNew;

  /// No description provided for @fleetInviteExpires.
  ///
  /// In en, this message translates to:
  /// **'Valid until {date}'**
  String fleetInviteExpires(String date);

  /// No description provided for @fleetAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get fleetAccept;

  /// No description provided for @fleetDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get fleetDecline;

  /// No description provided for @fleetCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get fleetCancelling;

  /// No description provided for @fleetPendingInvitations.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 invitation waiting for your answer} other{{count} invitations waiting for your answer}}'**
  String fleetPendingInvitations(int count);

  /// No description provided for @fleetInviteDriver.
  ///
  /// In en, this message translates to:
  /// **'Invite driver'**
  String get fleetInviteDriver;

  /// No description provided for @fleetInviteDriverBody.
  ///
  /// In en, this message translates to:
  /// **'The driver’s phone number, the one he signs in with. He accepts in his app.'**
  String get fleetInviteDriverBody;

  /// No description provided for @fleetInviteDriverHint.
  ///
  /// In en, this message translates to:
  /// **'The invitation is valid for 7 days.'**
  String get fleetInviteDriverHint;

  /// No description provided for @fleetSendInvite.
  ///
  /// In en, this message translates to:
  /// **'Send invitation'**
  String get fleetSendInvite;

  /// No description provided for @fleetAskToJoin.
  ///
  /// In en, this message translates to:
  /// **'Ask to join'**
  String get fleetAskToJoin;

  /// No description provided for @fleetAskToJoinHint.
  ///
  /// In en, this message translates to:
  /// **'The fleet owner accepts your request in his app.'**
  String get fleetAskToJoinHint;

  /// No description provided for @fleetCancelInviteQ.
  ///
  /// In en, this message translates to:
  /// **'Take back this invitation?'**
  String get fleetCancelInviteQ;

  /// No description provided for @fleetDeclineInviteQ.
  ///
  /// In en, this message translates to:
  /// **'Decline {name}?'**
  String fleetDeclineInviteQ(String name);

  /// No description provided for @fleetCancelInvite.
  ///
  /// In en, this message translates to:
  /// **'Take back'**
  String get fleetCancelInvite;

  /// No description provided for @fleetDriverJoined.
  ///
  /// In en, this message translates to:
  /// **'{name} is now in your fleet.'**
  String fleetDriverJoined(String name);

  /// No description provided for @fleetInviteSent.
  ///
  /// In en, this message translates to:
  /// **'Invitation sent to {who}.'**
  String fleetInviteSent(String who);

  /// L-INVITE-RAN-OUT-DRIVER: an owner invitation that ran out, a quiet line.
  ///
  /// In en, this message translates to:
  /// **'Invitation to {who} ran out'**
  String fleetInviteRanOut(String who);

  /// No description provided for @fleetRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests to join'**
  String get fleetRequests;

  /// No description provided for @fleetInvitationCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 pending} other{{count} pending}}'**
  String fleetInvitationCount(int count);

  /// No description provided for @fleetInvites.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get fleetInvites;

  /// No description provided for @fleetNoInvites.
  ///
  /// In en, this message translates to:
  /// **'No open invitation. Invite a driver by phone number, or share your code.'**
  String get fleetNoInvites;

  /// No description provided for @fleetYourRequest.
  ///
  /// In en, this message translates to:
  /// **'Your request'**
  String get fleetYourRequest;

  /// No description provided for @fleetRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent to {name}. The owner answers in the app.'**
  String fleetRequestSent(String name);

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Add a car below or finish its documents. Drivers can go online once a car is approved.'**
  String get fleetNoApprovedCarOwnerHere;

  /// Contract v0.18.159 fleet needs a car (owner 2026-11-24, mockup PROPOSAL-fleet-add-car-2026-11-24.html); texts approved by the owner.
  ///
  /// In en, this message translates to:
  /// **'No car yet'**
  String get fleetNoCarYet;

  /// Contract v0.18.159 fleet needs a car (owner 2026-11-24, mockup PROPOSAL-fleet-add-car-2026-11-24.html); texts approved by the owner.
  ///
  /// In en, this message translates to:
  /// **'Add a car so your fleet can be approved and drive.'**
  String get fleetNoCarYetBody;

  /// The chip on an open fleet invitation or request: it waits for an answer.
  ///
  /// In en, this message translates to:
  /// **'Waiting for answer'**
  String get fleetInviteWaiting;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Movera Driver'**
  String get appTitle;

  /// No description provided for @hideReservationRequest.
  ///
  /// In en, this message translates to:
  /// **'Hide reservation request'**
  String get hideReservationRequest;

  /// No description provided for @findingTrips.
  ///
  /// In en, this message translates to:
  /// **'Finding trips'**
  String get findingTrips;

  /// No description provided for @inbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get inbox;

  /// No description provided for @destinationSet.
  ///
  /// In en, this message translates to:
  /// **'Destination Set'**
  String get destinationSet;

  /// No description provided for @destination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destination;

  /// No description provided for @driverStatus.
  ///
  /// In en, this message translates to:
  /// **'DRIVER STATUS'**
  String get driverStatus;

  /// No description provided for @accountAccessPaused.
  ///
  /// In en, this message translates to:
  /// **'Account access paused'**
  String get accountAccessPaused;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @arrive.
  ///
  /// In en, this message translates to:
  /// **'Arrive'**
  String get arrive;

  /// No description provided for @backToRequest.
  ///
  /// In en, this message translates to:
  /// **'Back to request'**
  String get backToRequest;

  /// No description provided for @dropOff.
  ///
  /// In en, this message translates to:
  /// **'Drop-off'**
  String get dropOff;

  /// No description provided for @destinationModeUntilUntil.
  ///
  /// In en, this message translates to:
  /// **'Destination mode until {until}'**
  String destinationModeUntilUntil(Object until);

  /// No description provided for @couldNotOpenUpdatePleaseTry.
  ///
  /// In en, this message translates to:
  /// **'Could not open the update. Please try again.'**
  String get couldNotOpenUpdatePleaseTry;

  /// No description provided for @goOfflineQuestion.
  ///
  /// In en, this message translates to:
  /// **'Go offline?'**
  String get goOfflineQuestion;

  /// No description provided for @goOffline.
  ///
  /// In en, this message translates to:
  /// **'Go offline'**
  String get goOffline;

  /// No description provided for @findingYourLocation.
  ///
  /// In en, this message translates to:
  /// **'Finding your location'**
  String get findingYourLocation;

  /// No description provided for @documentExpired.
  ///
  /// In en, this message translates to:
  /// **'Document expired'**
  String get documentExpired;

  /// No description provided for @headToYourPickupTimePickup.
  ///
  /// In en, this message translates to:
  /// **'Head to your {pickupTime} pickup now: {pickupAddress}.'**
  String headToYourPickupTimePickup(Object pickupTime, Object pickupAddress);

  /// No description provided for @headToYourPickupTimePickup2.
  ///
  /// In en, this message translates to:
  /// **'Head to your {pickupTime} pickup'**
  String headToYourPickupTimePickup2(Object pickupTime);

  /// No description provided for @goOnlineNowForYourPickup.
  ///
  /// In en, this message translates to:
  /// **'Go online now for your {pickupTime} pickup.'**
  String goOnlineNowForYourPickup(Object pickupTime);

  /// No description provided for @goOnlineForPickupTimePickup.
  ///
  /// In en, this message translates to:
  /// **'Go online for {pickupTime} pickup'**
  String goOnlineForPickupTimePickup(Object pickupTime);

  /// No description provided for @acceptance.
  ///
  /// In en, this message translates to:
  /// **'Acceptance'**
  String get acceptance;

  /// No description provided for @cancellation.
  ///
  /// In en, this message translates to:
  /// **'Cancellation'**
  String get cancellation;

  /// No description provided for @drivingTime.
  ///
  /// In en, this message translates to:
  /// **'Driving time'**
  String get drivingTime;

  /// No description provided for @countsOnlyWhileDriving.
  ///
  /// In en, this message translates to:
  /// **'Counts only while you drive to the pickup and on the trip. After {workHours} h you can go online again once you have been offline {restHours} h in a row.'**
  String countsOnlyWhileDriving(Object workHours, Object restHours);

  /// No description provided for @closeSheet.
  ///
  /// In en, this message translates to:
  /// **'Close sheet'**
  String get closeSheet;

  /// No description provided for @closeTrip.
  ///
  /// In en, this message translates to:
  /// **'Close trip'**
  String get closeTrip;

  /// No description provided for @closeUnreadableTrip.
  ///
  /// In en, this message translates to:
  /// **'Close unreadable trip'**
  String get closeUnreadableTrip;

  /// No description provided for @finishOrCloseSavedTripBefore.
  ///
  /// In en, this message translates to:
  /// **'Finish or close the saved trip before going online.'**
  String get finishOrCloseSavedTripBefore;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get connecting;

  /// No description provided for @currentTrip.
  ///
  /// In en, this message translates to:
  /// **'Current trip'**
  String get currentTrip;

  /// No description provided for @couldNotSaveRiderCancellationRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not save rider cancellation. Retry.'**
  String get couldNotSaveRiderCancellationRetry;

  /// No description provided for @couldNotFinishSavingThisTrip.
  ///
  /// In en, this message translates to:
  /// **'Could not finish saving this trip. Retry completion; the receipt will not duplicate.'**
  String get couldNotFinishSavingThisTrip;

  /// No description provided for @alongYourDestination.
  ///
  /// In en, this message translates to:
  /// **'Along your destination'**
  String get alongYourDestination;

  /// No description provided for @endThisTripEarlyQuestion.
  ///
  /// In en, this message translates to:
  /// **'End this trip early?'**
  String get endThisTripEarlyQuestion;

  /// No description provided for @endTripEarly.
  ///
  /// In en, this message translates to:
  /// **'End trip early'**
  String get endTripEarly;

  /// No description provided for @keepTrip.
  ///
  /// In en, this message translates to:
  /// **'Keep trip'**
  String get keepTrip;

  /// No description provided for @couldNotSaveCancellationRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not save cancellation. Retry.'**
  String get couldNotSaveCancellationRetry;

  /// No description provided for @firstTripEndedStartingNextOne.
  ///
  /// In en, this message translates to:
  /// **'First trip ended · starting the next one'**
  String get firstTripEndedStartingNextOne;

  /// No description provided for @arrival.
  ///
  /// In en, this message translates to:
  /// **'Arrival'**
  String get arrival;

  /// No description provided for @arriving.
  ///
  /// In en, this message translates to:
  /// **'Arriving'**
  String get arriving;

  /// No description provided for @demoValue.
  ///
  /// In en, this message translates to:
  /// **'Demo: {value}'**
  String demoValue(Object value);

  /// No description provided for @addressUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Address unavailable'**
  String get addressUnavailable;

  /// No description provided for @doesnTCount.
  ///
  /// In en, this message translates to:
  /// **'Doesn’t count'**
  String get doesnTCount;

  /// No description provided for @headingToStopNumber.
  ///
  /// In en, this message translates to:
  /// **'Heading to stop {number}'**
  String headingToStopNumber(Object number);

  /// No description provided for @droppingOffRiderName.
  ///
  /// In en, this message translates to:
  /// **'Dropping off {riderName}'**
  String droppingOffRiderName(Object riderName);

  /// No description provided for @driveToStopNumber.
  ///
  /// In en, this message translates to:
  /// **'Drive to stop {number}'**
  String driveToStopNumber(Object number);

  /// No description provided for @dropOffRiderName.
  ///
  /// In en, this message translates to:
  /// **'Drop off {riderName}'**
  String dropOffRiderName(Object riderName);

  /// No description provided for @enRoute.
  ///
  /// In en, this message translates to:
  /// **'En route'**
  String get enRoute;

  /// No description provided for @includedWaitThenPaid.
  ///
  /// In en, this message translates to:
  /// **'Included wait · then paid'**
  String get includedWaitThenPaid;

  /// No description provided for @actionCouldNotBeCompletedPlease.
  ///
  /// In en, this message translates to:
  /// **'The action could not be completed. Please retry.'**
  String get actionCouldNotBeCompletedPlease;

  /// No description provided for @confirmThisTripActionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Confirm this trip action?'**
  String get confirmThisTripActionQuestion;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @finishSoSoonQuestion.
  ///
  /// In en, this message translates to:
  /// **'Finish so soon?'**
  String get finishSoSoonQuestion;

  /// No description provided for @backToRide.
  ///
  /// In en, this message translates to:
  /// **'Back to ride'**
  String get backToRide;

  /// No description provided for @finishTrip.
  ///
  /// In en, this message translates to:
  /// **'Finish trip'**
  String get finishTrip;

  /// No description provided for @isEverythingOkQuestion.
  ///
  /// In en, this message translates to:
  /// **'Is everything OK?'**
  String get isEverythingOkQuestion;

  /// No description provided for @iMOk.
  ///
  /// In en, this message translates to:
  /// **'I\'m OK'**
  String get iMOk;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @couldNotOpenDialerDial112.
  ///
  /// In en, this message translates to:
  /// **'Could not open the dialer. Dial 112 manually.'**
  String get couldNotOpenDialerDial112;

  /// No description provided for @ifSomeoneIsHurtOrIn.
  ///
  /// In en, this message translates to:
  /// **'If someone is hurt or in danger, call emergency services.'**
  String get ifSomeoneIsHurtOrIn;

  /// No description provided for @audioStoppedWhenAppLeft.
  ///
  /// In en, this message translates to:
  /// **'stopped when Movera left the screen'**
  String get audioStoppedWhenAppLeft;

  /// No description provided for @audioSavedTime.
  ///
  /// In en, this message translates to:
  /// **'Audio saved · {time}'**
  String audioSavedTime(Object time);

  /// No description provided for @allowMicrophoneFirst.
  ///
  /// In en, this message translates to:
  /// **'allow the microphone first'**
  String get allowMicrophoneFirst;

  /// No description provided for @couldNotRecordTryAgain.
  ///
  /// In en, this message translates to:
  /// **'could not record, try again'**
  String get couldNotRecordTryAgain;

  /// No description provided for @bodyYourNextTripStartsNow.
  ///
  /// In en, this message translates to:
  /// **'{body} Your next trip starts now.'**
  String bodyYourNextTripStartsNow(Object body);

  /// No description provided for @goToNextTrip.
  ///
  /// In en, this message translates to:
  /// **'Go to next trip'**
  String get goToNextTrip;

  /// No description provided for @headingToPickup.
  ///
  /// In en, this message translates to:
  /// **'Heading to pickup'**
  String get headingToPickup;

  /// No description provided for @afterThisDropOff.
  ///
  /// In en, this message translates to:
  /// **'After this drop-off'**
  String get afterThisDropOff;

  /// No description provided for @availableAfterYourCurrentDropOff.
  ///
  /// In en, this message translates to:
  /// **'Available after your current drop-off'**
  String get availableAfterYourCurrentDropOff;

  /// No description provided for @deny.
  ///
  /// In en, this message translates to:
  /// **'Deny'**
  String get deny;

  /// No description provided for @demoOffers.
  ///
  /// In en, this message translates to:
  /// **'Demo offers'**
  String get demoOffers;

  /// No description provided for @demoOffersLiveLocationUnavailableStale.
  ///
  /// In en, this message translates to:
  /// **'Demo offers — live location unavailable/stale'**
  String get demoOffersLiveLocationUnavailableStale;

  /// No description provided for @googleMapsIsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Google Maps is unavailable.'**
  String get googleMapsIsUnavailable;

  /// No description provided for @currentWaybill.
  ///
  /// In en, this message translates to:
  /// **'Current waybill'**
  String get currentWaybill;

  /// No description provided for @currentTripWaybill.
  ///
  /// In en, this message translates to:
  /// **'Current trip waybill'**
  String get currentTripWaybill;

  /// No description provided for @activeTripCancelledByRider.
  ///
  /// In en, this message translates to:
  /// **'Active trip cancelled by rider'**
  String get activeTripCancelledByRider;

  /// No description provided for @keepControlOfVehicleAndStop.
  ///
  /// In en, this message translates to:
  /// **'Keep control of the vehicle and stop safely before continuing.'**
  String get keepControlOfVehicleAndStop;

  /// No description provided for @iHaveStoppedSafely.
  ///
  /// In en, this message translates to:
  /// **'I have stopped safely'**
  String get iHaveStoppedSafely;

  /// No description provided for @collectAmountInCash.
  ///
  /// In en, this message translates to:
  /// **'Collect {amount} in cash'**
  String collectAmountInCash(Object amount);

  /// No description provided for @collect.
  ///
  /// In en, this message translates to:
  /// **'Collect'**
  String get collect;

  /// No description provided for @inCash.
  ///
  /// In en, this message translates to:
  /// **'in cash'**
  String get inCash;

  /// No description provided for @dropOffTripMinutesMinTrip.
  ///
  /// In en, this message translates to:
  /// **'Drop-off · {tripMinutes} min trip'**
  String dropOffTripMinutesMinTrip(Object tripMinutes);

  /// No description provided for @everyMinuteIsPaid.
  ///
  /// In en, this message translates to:
  /// **'Every minute is paid'**
  String get everyMinuteIsPaid;

  /// No description provided for @includedTime.
  ///
  /// In en, this message translates to:
  /// **'Included time'**
  String get includedTime;

  /// No description provided for @addedFromFirstSecondAtThis.
  ///
  /// In en, this message translates to:
  /// **'Added from the first second at this stop.'**
  String get addedFromFirstSecondAtThis;

  /// No description provided for @addedToFareWhenThisTrip.
  ///
  /// In en, this message translates to:
  /// **'Added to the fare when this trip is completed.'**
  String get addedToFareWhenThisTrip;

  /// No description provided for @canBeAppliedAfterNoShow.
  ///
  /// In en, this message translates to:
  /// **'Can be applied after {noShowAfterMinutes} min if the rider has not arrived.'**
  String canBeAppliedAfterNoShow(Object noShowAfterMinutes);

  /// No description provided for @amountsCanChangeWithTaxesAnd.
  ///
  /// In en, this message translates to:
  /// **'Amounts can change with taxes and fees.'**
  String get amountsCanChangeWithTaxesAnd;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @includedMinutes.
  ///
  /// In en, this message translates to:
  /// **'Included minutes'**
  String get includedMinutes;

  /// No description provided for @eachMinuteAfterIncludedTimeIs.
  ///
  /// In en, this message translates to:
  /// **'Each minute after the included time is added when the trip ends.'**
  String get eachMinuteAfterIncludedTimeIs;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @fare.
  ///
  /// In en, this message translates to:
  /// **'Fare'**
  String get fare;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @driver.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get driver;

  /// No description provided for @inApp.
  ///
  /// In en, this message translates to:
  /// **'In the app'**
  String get inApp;

  /// No description provided for @basePriceService.
  ///
  /// In en, this message translates to:
  /// **'Base price · {service}'**
  String basePriceService(Object service);

  /// No description provided for @feature.
  ///
  /// In en, this message translates to:
  /// **'Feature'**
  String get feature;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @earningsPreview.
  ///
  /// In en, this message translates to:
  /// **'Earnings preview'**
  String get earningsPreview;

  /// No description provided for @demoRider.
  ///
  /// In en, this message translates to:
  /// **'Demo rider'**
  String get demoRider;

  /// No description provided for @dropOffLocation.
  ///
  /// In en, this message translates to:
  /// **'Drop off location'**
  String get dropOffLocation;

  /// No description provided for @answerAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer: {answer}'**
  String answerAnswer(Object answer);

  /// No description provided for @audioSavedOnlyOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'Audio saved only on this phone · {time}'**
  String audioSavedOnlyOnThisPhone(Object time);

  /// No description provided for @cancelledByRider.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by rider'**
  String get cancelledByRider;

  /// No description provided for @cancelledByDriver.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by driver'**
  String get cancelledByDriver;

  /// No description provided for @cancelledBySupport.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by support'**
  String get cancelledBySupport;

  /// No description provided for @cancelledByMovera.
  ///
  /// In en, this message translates to:
  /// **'Cancelled by Movera'**
  String get cancelledByMovera;

  /// No description provided for @couldNotLoadRideHistory.
  ///
  /// In en, this message translates to:
  /// **'Could not load ride history.'**
  String get couldNotLoadRideHistory;

  /// No description provided for @earningsHistory.
  ///
  /// In en, this message translates to:
  /// **'Earnings & history'**
  String get earningsHistory;

  /// No description provided for @allRides.
  ///
  /// In en, this message translates to:
  /// **'All rides'**
  String get allRides;

  /// No description provided for @earningsBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Earnings breakdown'**
  String get earningsBreakdown;

  /// No description provided for @fareFareFormattedCashCashCollected.
  ///
  /// In en, this message translates to:
  /// **'Earnings {fareFormatted} · Cash {cashCollectedFormatted}'**
  String fareFareFormattedCashCashCollected(
    Object fareFormatted,
    Object cashCollectedFormatted,
  );

  /// No description provided for @driver2.
  ///
  /// In en, this message translates to:
  /// **'DRIVER'**
  String get driver2;

  /// No description provided for @accountVehicleAndDocuments.
  ///
  /// In en, this message translates to:
  /// **'Account, vehicle and documents'**
  String get accountVehicleAndDocuments;

  /// No description provided for @earningsAndWeeklyPayouts.
  ///
  /// In en, this message translates to:
  /// **'Earnings and weekly payouts'**
  String get earningsAndWeeklyPayouts;

  /// No description provided for @completedAndPreviousRides.
  ///
  /// In en, this message translates to:
  /// **'Completed and previous rides'**
  String get completedAndPreviousRides;

  /// No description provided for @chooseCategoriesYouWantToReceive.
  ///
  /// In en, this message translates to:
  /// **'Choose categories you want to receive'**
  String get chooseCategoriesYouWantToReceive;

  /// No description provided for @bonusesAndCampaignOffers.
  ///
  /// In en, this message translates to:
  /// **'Bonuses and campaign offers'**
  String get bonusesAndCampaignOffers;

  /// No description provided for @drivingLogs.
  ///
  /// In en, this message translates to:
  /// **'Driving logs'**
  String get drivingLogs;

  /// No description provided for @hoursOnlineAndRestRules.
  ///
  /// In en, this message translates to:
  /// **'Hours online and rest rules'**
  String get hoursOnlineAndRestRules;

  /// No description provided for @appAndDriverSettings.
  ///
  /// In en, this message translates to:
  /// **'App and driver settings'**
  String get appAndDriverSettings;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @changesNotSavedRetry.
  ///
  /// In en, this message translates to:
  /// **'Changes not saved — Retry'**
  String get changesNotSavedRetry;

  /// No description provided for @couldNotLoadSavedPreferencesRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved preferences — Retry'**
  String get couldNotLoadSavedPreferencesRetry;

  /// No description provided for @generalVolume.
  ///
  /// In en, this message translates to:
  /// **'General volume'**
  String get generalVolume;

  /// No description provided for @alwaysPlayTripRequests.
  ///
  /// In en, this message translates to:
  /// **'Always play trip requests'**
  String get alwaysPlayTripRequests;

  /// No description provided for @accessibility.
  ///
  /// In en, this message translates to:
  /// **'Accessibility'**
  String get accessibility;

  /// No description provided for @hearing.
  ///
  /// In en, this message translates to:
  /// **'Hearing'**
  String get hearing;

  /// No description provided for @demoPreviewNoInformationIsShared.
  ///
  /// In en, this message translates to:
  /// **'Demo preview — no information is shared with riders.'**
  String get demoPreviewNoInformationIsShared;

  /// No description provided for @closePreview.
  ///
  /// In en, this message translates to:
  /// **'Close preview'**
  String get closePreview;

  /// No description provided for @flashForRequests.
  ///
  /// In en, this message translates to:
  /// **'Flash for requests'**
  String get flashForRequests;

  /// No description provided for @appSettings.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get appSettings;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// No description provided for @emergencyContacts.
  ///
  /// In en, this message translates to:
  /// **'Emergency contacts'**
  String get emergencyContacts;

  /// No description provided for @dialerIsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Dialer is unavailable.'**
  String get dialerIsUnavailable;

  /// No description provided for @addTrustedContact.
  ///
  /// In en, this message translates to:
  /// **'Add trusted contact'**
  String get addTrustedContact;

  /// No description provided for @couldNotLoadTrustedContactsRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load trusted contacts — Retry'**
  String get couldNotLoadTrustedContactsRetry;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get enterName;

  /// No description provided for @enterValidPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number'**
  String get enterValidPhoneNumber;

  /// No description provided for @closeOffer.
  ///
  /// In en, this message translates to:
  /// **'Close offer'**
  String get closeOffer;

  /// No description provided for @demoModeNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Demo mode — no account'**
  String get demoModeNoAccount;

  /// No description provided for @gpsRestored.
  ///
  /// In en, this message translates to:
  /// **'GPS restored'**
  String get gpsRestored;

  /// No description provided for @arrivingSoon.
  ///
  /// In en, this message translates to:
  /// **'Arriving soon'**
  String get arrivingSoon;

  /// No description provided for @arrivingInEtaMinTimeTime2.
  ///
  /// In en, this message translates to:
  /// **'Arriving in {eta} min · {time}:{time2}'**
  String arrivingInEtaMinTimeTime2(Object eta, Object time, Object time2);

  /// No description provided for @assignedByMovera.
  ///
  /// In en, this message translates to:
  /// **'Assigned by Movera'**
  String get assignedByMovera;

  /// No description provided for @hideRequest.
  ///
  /// In en, this message translates to:
  /// **'Hide request'**
  String get hideRequest;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @enterValidPhoneForCode.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number where we will send a verification code'**
  String get enterValidPhoneForCode;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// No description provided for @byContinuingIAgreeTo.
  ///
  /// In en, this message translates to:
  /// **' By continuing, I agree to the '**
  String get byContinuingIAgreeTo;

  /// No description provided for @andWord.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get andWord;

  /// No description provided for @codeDeliveryUnavailableDemo.
  ///
  /// In en, this message translates to:
  /// **'Code delivery is unavailable in this demo'**
  String get codeDeliveryUnavailableDemo;

  /// No description provided for @accountVerificationNeedsService.
  ///
  /// In en, this message translates to:
  /// **' Account verification requires the account service.'**
  String get accountVerificationNeedsService;

  /// No description provided for @didNotGetCode.
  ///
  /// In en, this message translates to:
  /// **'Didn’t get the code?'**
  String get didNotGetCode;

  /// No description provided for @continueWithPhone.
  ///
  /// In en, this message translates to:
  /// **'Continue with phone'**
  String get continueWithPhone;

  /// No description provided for @continueWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with apple'**
  String get continueWithApple;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get dontHaveAccount;

  /// No description provided for @enterValidPhoneWeWillSend.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number where we will send'**
  String get enterValidPhoneWeWillSend;

  /// No description provided for @insurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get insurance;

  /// No description provided for @inDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{in 1 day} other{in {count} days}}'**
  String inDaysCount(int count);

  /// No description provided for @approveDemo.
  ///
  /// In en, this message translates to:
  /// **'Approve (demo)'**
  String get approveDemo;

  /// No description provided for @documents.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documents;

  /// No description provided for @goodToKnow.
  ///
  /// In en, this message translates to:
  /// **'Good to know'**
  String get goodToKnow;

  /// No description provided for @chooseBestReason.
  ///
  /// In en, this message translates to:
  /// **'Choose the reason that best matches.'**
  String get chooseBestReason;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @enterSubject.
  ///
  /// In en, this message translates to:
  /// **'Enter a subject'**
  String get enterSubject;

  /// No description provided for @enterMessage.
  ///
  /// In en, this message translates to:
  /// **'Enter a message'**
  String get enterMessage;

  /// No description provided for @addVehicle.
  ///
  /// In en, this message translates to:
  /// **'Add vehicle'**
  String get addVehicle;

  /// No description provided for @demoDriverIdentityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Demo driver — identity unavailable'**
  String get demoDriverIdentityUnavailable;

  /// No description provided for @analytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get analytics;

  /// No description provided for @earnings.
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get earnings;

  /// No description provided for @acceptanceRate.
  ///
  /// In en, this message translates to:
  /// **'Acceptance rate'**
  String get acceptanceRate;

  /// No description provided for @cancellationRate.
  ///
  /// In en, this message translates to:
  /// **'Cancellation rate'**
  String get cancellationRate;

  /// No description provided for @countrySweden.
  ///
  /// In en, this message translates to:
  /// **'Sweden'**
  String get countrySweden;

  /// No description provided for @international.
  ///
  /// In en, this message translates to:
  /// **'International'**
  String get international;

  /// No description provided for @country.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get country;

  /// No description provided for @clearing.
  ///
  /// In en, this message translates to:
  /// **'Clearing'**
  String get clearing;

  /// No description provided for @checkDetails.
  ///
  /// In en, this message translates to:
  /// **'Check details'**
  String get checkDetails;

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours} h ago'**
  String hoursAgo(int hours);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days} days ago'**
  String daysAgo(int days);

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterDemand.
  ///
  /// In en, this message translates to:
  /// **'Demand'**
  String get filterDemand;

  /// No description provided for @emEmergencyServices112.
  ///
  /// In en, this message translates to:
  /// **'Emergency services — 112'**
  String get emEmergencyServices112;

  /// No description provided for @emEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get emEmergency;

  /// No description provided for @emAlreadyInContacts.
  ///
  /// In en, this message translates to:
  /// **'This number is already in your contacts.'**
  String get emAlreadyInContacts;

  /// No description provided for @emFamily.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get emFamily;

  /// No description provided for @earnTypeTab.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get earnTypeTab;

  /// No description provided for @earnMoveraDemo.
  ///
  /// In en, this message translates to:
  /// **'Movera demo'**
  String get earnMoveraDemo;

  /// No description provided for @completedTripsLower.
  ///
  /// In en, this message translates to:
  /// **'completed trips'**
  String get completedTripsLower;

  /// No description provided for @canceledTrips.
  ///
  /// In en, this message translates to:
  /// **'Canceled trips'**
  String get canceledTrips;

  /// No description provided for @acceptedOffersLower.
  ///
  /// In en, this message translates to:
  /// **'accepted offers'**
  String get acceptedOffersLower;

  /// No description provided for @declinedOrMissed.
  ///
  /// In en, this message translates to:
  /// **'declined or missed'**
  String get declinedOrMissed;

  /// No description provided for @chooseVehicleColor.
  ///
  /// In en, this message translates to:
  /// **'Choose vehicle color'**
  String get chooseVehicleColor;

  /// No description provided for @closeColorPicker.
  ///
  /// In en, this message translates to:
  /// **'Close color picker'**
  String get closeColorPicker;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @demoDataBadge.
  ///
  /// In en, this message translates to:
  /// **'DEMO DATA'**
  String get demoDataBadge;

  /// No description provided for @drivingInHeader.
  ///
  /// In en, this message translates to:
  /// **'DRIVING IN'**
  String get drivingInHeader;

  /// No description provided for @demandBusy.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get demandBusy;

  /// No description provided for @demandSteady.
  ///
  /// In en, this message translates to:
  /// **'Steady'**
  String get demandSteady;

  /// No description provided for @demandQuiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet'**
  String get demandQuiet;

  /// No description provided for @aroundStockholm.
  ///
  /// In en, this message translates to:
  /// **'Around Stockholm'**
  String get aroundStockholm;

  /// Snackbar action: show the system location prompt again (driver-r5-51).
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allowLocation;

  /// Ride category name (built-in Comfort).
  ///
  /// In en, this message translates to:
  /// **'Comfort'**
  String get categoryComfort;

  /// Ride category name (built-in Priority).
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get categoryPriority;

  /// Ride category name (built-in Electric).
  ///
  /// In en, this message translates to:
  /// **'Electric'**
  String get categoryElectric;

  /// Ride category name (built-in Booster Seat).
  ///
  /// In en, this message translates to:
  /// **'Booster Seat'**
  String get categoryBoosterSeat;

  /// Destination mode demo trip: its pickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup near you'**
  String get demoPickupNearYou;

  /// Destination mode demo trip: ends near the destination.
  ///
  /// In en, this message translates to:
  /// **'Near {place}'**
  String demoNearPlace(String place);

  /// Destination mode demo trip: the destination when it has no name.
  ///
  /// In en, this message translates to:
  /// **'your destination'**
  String get demoYourDestination;

  /// Destination mode demo trip: ends this far along the route.
  ///
  /// In en, this message translates to:
  /// **'On your way · {percent} %'**
  String demoOnYourWayPercent(int percent);

  /// Destination mode demo trip: far off the route.
  ///
  /// In en, this message translates to:
  /// **'Away from your route'**
  String get demoAwayFromRoute;

  /// Destination mode demo trip: behind the driver.
  ///
  /// In en, this message translates to:
  /// **'Behind you'**
  String get demoBehindYou;

  /// No description provided for @docsNotApprovedCar.
  ///
  /// In en, this message translates to:
  /// **'This car can\'t be driven until its documents are approved. Missing: {names}'**
  String docsNotApprovedCar(String names);

  /// No description provided for @docsNotApprovedAccount.
  ///
  /// In en, this message translates to:
  /// **'Your account can\'t be used until these documents are approved: {names}'**
  String docsNotApprovedAccount(String names);

  /// No description provided for @gateSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get gateSignOut;

  /// No description provided for @gateTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get gateTryAgain;

  /// No description provided for @infoHowToBook.
  ///
  /// In en, this message translates to:
  /// **'How to book your info session'**
  String get infoHowToBook;

  /// No description provided for @infoHowToBookShort.
  ///
  /// In en, this message translates to:
  /// **'How to book'**
  String get infoHowToBookShort;

  /// No description provided for @infoNoContent.
  ///
  /// In en, this message translates to:
  /// **'Movera will contact you to book a time. You don\'t need to do anything else now.'**
  String get infoNoContent;

  /// No description provided for @infoHeld.
  ///
  /// In en, this message translates to:
  /// **'Movera has marked your info session as held.'**
  String get infoHeld;

  /// No description provided for @infoOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Open the booking page'**
  String get infoOpenLink;

  /// No description provided for @infoRequiredBeforeOnline.
  ///
  /// In en, this message translates to:
  /// **'The info session is needed before you can go online.'**
  String get infoRequiredBeforeOnline;

  /// No description provided for @fuelPetrol.
  ///
  /// In en, this message translates to:
  /// **'Petrol'**
  String get fuelPetrol;

  /// No description provided for @fuelDiesel.
  ///
  /// In en, this message translates to:
  /// **'Diesel'**
  String get fuelDiesel;

  /// No description provided for @fuelHybrid.
  ///
  /// In en, this message translates to:
  /// **'Hybrid'**
  String get fuelHybrid;

  /// No description provided for @fuelElectric.
  ///
  /// In en, this message translates to:
  /// **'Electric'**
  String get fuelElectric;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Movera is online'**
  String get backgroundLocationTitle;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Your position is sent so you get trips'**
  String get backgroundLocationBody;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Battery saver is on. Movera may stop sending your position – turn it off to get trips.'**
  String get batterySaverWarning;

  /// Contract v0.18.6 dispatchTools.events.texts.running (G4-F6).
  ///
  /// In en, this message translates to:
  /// **'Happening now'**
  String get eventRunning;

  /// Contract v0.18.6 dispatchTools.events.texts.upcoming (G4-F6).
  ///
  /// In en, this message translates to:
  /// **'Starts {time}'**
  String eventStarts(String time);

  /// Owner 2026-12-25 (pair-10-event-6.png): the badge of an event that starts today; another day keeps eventStarts.
  ///
  /// In en, this message translates to:
  /// **'Start at {time}'**
  String eventStartAt(String time);

  /// Owner 2026-12-25 (pair-10-event-6.png): opens the way to the event in the driver's map app.
  ///
  /// In en, this message translates to:
  /// **'Drive there'**
  String get eventDriveThere;

  /// Contract v0.18.6 dispatchTools.events.texts.pickupNote (G4-F6).
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get eventPickupNote;

  /// Contract v0.18.7 pickupWaiting.feeAmountsShown.texts.riderNoShowFee (G5 Q2/Q6): cancellation.feeKind no_show.
  ///
  /// In en, this message translates to:
  /// **'No-show fee {amount}'**
  String feeKindNoShow(Object amount);

  /// Contract v0.18.7 pickupWaiting.feeAmountsShown.texts.riderFee (G5 Q2/Q6): cancellation.feeKind cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancellation fee {amount}'**
  String feeKindCancel(Object amount);

  /// Contract v0.18.7 pickupWaiting.eta.texts.arrivesIn (G5 Q4): the server's ETA to the pickup.
  ///
  /// In en, this message translates to:
  /// **'Arrives in {min} min · {distance}'**
  String etaArrivesIn(Object min, Object distance);

  /// Contract v0.18.7 pickupWaiting.eta.texts.toDropoff (G5 Q4): the server's ETA to the drop-off.
  ///
  /// In en, this message translates to:
  /// **'There in {min} min · {distance}'**
  String etaToDropoff(Object min, Object distance);

  /// Contract v0.18.7 pickupWaiting.eta.distanceDisplay: kilometres with one decimal (the decimal mark is navDecimalMark).
  ///
  /// In en, this message translates to:
  /// **'{value} km'**
  String distanceKm(Object value);

  /// Contract v0.18.7 pickupWaiting.eta.distanceDisplay: metres in 100 m / 10 m steps.
  ///
  /// In en, this message translates to:
  /// **'{value} m'**
  String distanceM(Object value);

  /// G5 checker M2: TripEta.source stale (no driver position for 2 min); the last ETA the server kept.
  ///
  /// In en, this message translates to:
  /// **'Last known: {eta}'**
  String etaLastKnown(Object eta);

  /// G5 checker M3: rider-cancel island when the server sent the fee kind but not the driver share (no amount shown).
  ///
  /// In en, this message translates to:
  /// **'No-show fee'**
  String get feeKindNoShowShort;

  /// G5 checker M3: rider-cancel island when the server sent the fee kind but not the driver share (no amount shown).
  ///
  /// In en, this message translates to:
  /// **'Cancellation fee'**
  String get feeKindCancelShort;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Pickup over {km} km away'**
  String g6RuleFarPickup(Object km);

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Airport pickup'**
  String get g6RuleAirport;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Booked ride'**
  String get g6RuleScheduled;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Event pickup'**
  String get g6RuleEvent;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Ask the rider for the 4-digit code'**
  String get g6PinAsk;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Wrong code. {left} tries left'**
  String g6PinWrong(Object left);

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Try again in {min} min'**
  String g6PinLocked(Object min);

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Rider’s code'**
  String get g6PinTitle;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Confirm and start'**
  String get g6PinConfirm;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Enter 4 digits'**
  String get g6PinFourDigits;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'This trip needs the rider’s code before it starts'**
  String get g6PinNeeded;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Paid waiting has started'**
  String get g6AlertPaid;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'You can now mark a no-show'**
  String get g6AlertNoShow;

  /// Driver G6 (contract 0.18.8 arrivedWaiting).
  ///
  /// In en, this message translates to:
  /// **'Free wait at this stop: {min} min'**
  String g6StopFreeWait(Object min);

  /// Driver G6 round 1 (contract 0.18.8).
  ///
  /// In en, this message translates to:
  /// **'Too many wrong codes. Call Movera support'**
  String get g6PinBlocked;

  /// Driver G6 round 1 (contract 0.18.8).
  ///
  /// In en, this message translates to:
  /// **'Enter the code once you have arrived at the pickup'**
  String get g6PinNotNow;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'The rider wants to change the route'**
  String get g7RouteAsk;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'New earnings {earnings} ({difference})'**
  String g7RouteEarnings(String earnings, String difference);

  /// The words of g7RouteEarnings over the sum alone.
  ///
  /// In en, this message translates to:
  /// **'New earnings'**
  String get g7RouteNewEarnings;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get g7RouteAccept;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'Refuse'**
  String get g7RouteRefuse;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'The route was changed by the rider.'**
  String get g7RouteChanged;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'Waiting at a stop: {perMin}/min'**
  String g7StopPrice(String perMin);

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'{min} min free at each stop, then {perMin}/min'**
  String g7StopFree(int min, String perMin);

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'You can add at most {max} stops.'**
  String g7MaxStops(int max);

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'{seconds} s left to answer'**
  String g7RouteSecondsLeft(int seconds);

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'New destination'**
  String get g7RouteNewDestination;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'Stops: {count} (max {max})'**
  String g7RouteStops(int count, int max);

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'New route accepted'**
  String get g7RouteAcceptedIsland;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'Route change refused. Continue to the first destination'**
  String get g7RouteRefusedIsland;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'No answer in time. The route stays the same'**
  String get g7RouteExpiredIsland;

  /// Driver G7 (contract 0.18.9 onTrip).
  ///
  /// In en, this message translates to:
  /// **'The rider withdrew the route change'**
  String get g7RouteWithdrawnIsland;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get g8LineTrip;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get g8LinePickupPay;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Bonus'**
  String get g8LineBonus;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get g8LineTip;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Changed by Movera'**
  String get g8LineAdjustment;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Your share'**
  String get g8YourShare;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Tip from the rider: {amount}'**
  String g8TipGot(String amount);

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'The rider gives you a {amount} tip in cash.'**
  String g8TipCash(String amount);

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'The rider ended the trip. Collect {amount}.'**
  String g8RiderEndedCollect(String amount);

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'The price is for the distance driven.'**
  String get g8PricedForDriven;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'The booked price applies.'**
  String get g8BookedPriceStands;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Ended early'**
  String get g8EndedEarly;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'The rider ended the trip early.'**
  String get g8RiderEnded;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'The driver ended the trip before the destination.'**
  String get g8DriverEnded;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Earlier unpaid fee (to that trip)'**
  String get g8DebtLine;

  /// Driver G8 (contract 0.18.10 finish).
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get g8Continue;

  /// No description provided for @g8StarLabel.
  ///
  /// In en, this message translates to:
  /// **'{stars} of 5 stars'**
  String g8StarLabel(int stars);

  /// No description provided for @accessibilitySavedOnPhone.
  ///
  /// In en, this message translates to:
  /// **'These preferences are saved on this phone.'**
  String get accessibilitySavedOnPhone;

  /// No description provided for @hearingComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Telling riders about your hearing is coming soon.'**
  String get hearingComingSoon;

  /// Fix job 0 (A2-2, contract 0.18.39 outstandingFee.receiptText.driver): under the earlier unpaid fee line on the finished trip.
  ///
  /// In en, this message translates to:
  /// **'The rider had an unpaid fee from an earlier trip. It is in the price and goes to Movera.'**
  String get fixJob0DebtNote;

  /// No description provided for @historyMonthBack.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get historyMonthBack;

  /// No description provided for @historyMonthNext.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get historyMonthNext;

  /// No description provided for @n1Stop.
  ///
  /// In en, this message translates to:
  /// **'1 stop'**
  String get n1Stop;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @scheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get scheduled;

  /// No description provided for @recommendations.
  ///
  /// In en, this message translates to:
  /// **'Recommendations'**
  String get recommendations;

  /// No description provided for @moveraWillUseAuthoritativeAccountStatus.
  ///
  /// In en, this message translates to:
  /// **'Movera will use the authoritative account status. This screen does not guess a reason or unlock time.'**
  String get moveraWillUseAuthoritativeAccountStatus;

  /// No description provided for @showRoute.
  ///
  /// In en, this message translates to:
  /// **'Show route'**
  String get showRoute;

  /// No description provided for @turnOffDestination.
  ///
  /// In en, this message translates to:
  /// **'Turn off destination'**
  String get turnOffDestination;

  /// No description provided for @versionLatestVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {latestVersion}'**
  String versionLatestVersion(Object latestVersion);

  /// BQ-V46: the update prompt line with the version and build number on this phone, e.g. Installed: 1.4.0 (583).
  ///
  /// In en, this message translates to:
  /// **'Installed: {version}'**
  String versionInstalled(String version);

  /// No description provided for @openingUpdateEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Opening update…'**
  String get openingUpdateEllipsis;

  /// No description provided for @updating.
  ///
  /// In en, this message translates to:
  /// **'UPDATING'**
  String get updating;

  /// No description provided for @slideToOpen.
  ///
  /// In en, this message translates to:
  /// **'SLIDE TO OPEN'**
  String get slideToOpen;

  /// No description provided for @youStopGettingTripOffersUntil.
  ///
  /// In en, this message translates to:
  /// **'You stop getting trip offers until you go online again.'**
  String get youStopGettingTripOffersUntil;

  /// No description provided for @stayOnline.
  ///
  /// In en, this message translates to:
  /// **'Stay online'**
  String get stayOnline;

  /// No description provided for @restUntilTime.
  ///
  /// In en, this message translates to:
  /// **'Rest until {time}'**
  String restUntilTime(Object time);

  /// No description provided for @timeLeftToDrive.
  ///
  /// In en, this message translates to:
  /// **'{time} left to drive'**
  String timeLeftToDrive(Object time);

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @untilTime.
  ///
  /// In en, this message translates to:
  /// **'Until {time}'**
  String untilTime(Object time);

  /// No description provided for @skipExclusiveOffer.
  ///
  /// In en, this message translates to:
  /// **'Skip Exclusive offer'**
  String get skipExclusiveOffer;

  /// No description provided for @pleaseWait.
  ///
  /// In en, this message translates to:
  /// **'Please wait'**
  String get pleaseWait;

  /// No description provided for @tapToAccept.
  ///
  /// In en, this message translates to:
  /// **'Tap here'**
  String get tapToAccept;

  /// No description provided for @scheduledRide.
  ///
  /// In en, this message translates to:
  /// **'Scheduled ride'**
  String get scheduledRide;

  /// No description provided for @matching.
  ///
  /// In en, this message translates to:
  /// **'Matching'**
  String get matching;

  /// No description provided for @recenter.
  ///
  /// In en, this message translates to:
  /// **'Recenter'**
  String get recenter;

  /// No description provided for @skipDemo.
  ///
  /// In en, this message translates to:
  /// **'Skip demo'**
  String get skipDemo;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @searchDestination.
  ///
  /// In en, this message translates to:
  /// **'Search destination'**
  String get searchDestination;

  /// No description provided for @lastTrip.
  ///
  /// In en, this message translates to:
  /// **'LAST TRIP'**
  String get lastTrip;

  /// No description provided for @rightNow.
  ///
  /// In en, this message translates to:
  /// **'Right now'**
  String get rightNow;

  /// No description provided for @performance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get performance;

  /// No description provided for @latestWaybill.
  ///
  /// In en, this message translates to:
  /// **'Latest waybill'**
  String get latestWaybill;

  /// No description provided for @noneYet.
  ///
  /// In en, this message translates to:
  /// **'None yet'**
  String get noneYet;

  /// No description provided for @worked.
  ///
  /// In en, this message translates to:
  /// **'Worked'**
  String get worked;

  /// No description provided for @leftBeforeRest.
  ///
  /// In en, this message translates to:
  /// **'Left before rest'**
  String get leftBeforeRest;

  /// No description provided for @restUntil.
  ///
  /// In en, this message translates to:
  /// **'Rest until'**
  String get restUntil;

  /// No description provided for @workLimit.
  ///
  /// In en, this message translates to:
  /// **'Work limit'**
  String get workLimit;

  /// No description provided for @restAfterIt.
  ///
  /// In en, this message translates to:
  /// **'Rest after it'**
  String get restAfterIt;

  /// Driving time sheet: the break length the admin set for the country (contract drivingLimits.restMinutes).
  ///
  /// In en, this message translates to:
  /// **'Break'**
  String get suggestedBreak;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @moveraRadar.
  ///
  /// In en, this message translates to:
  /// **'Movera Radar'**
  String get moveraRadar;

  /// No description provided for @savedTripCouldNotBeOpened.
  ///
  /// In en, this message translates to:
  /// **'The saved trip could not be opened.'**
  String get savedTripCouldNotBeOpened;

  /// No description provided for @unresolvedTrip.
  ///
  /// In en, this message translates to:
  /// **'Unresolved trip'**
  String get unresolvedTrip;

  /// No description provided for @thisSavedTripIsOlderThan.
  ///
  /// In en, this message translates to:
  /// **'This saved trip is older than six hours. Resume it or close it explicitly.'**
  String get thisSavedTripIsOlderThan;

  /// No description provided for @savedRouteCoordinatesAreUnavailableClose.
  ///
  /// In en, this message translates to:
  /// **'Saved route coordinates are unavailable. Close this trip explicitly before accepting another.'**
  String get savedRouteCoordinatesAreUnavailableClose;

  /// No description provided for @resumeTrip.
  ///
  /// In en, this message translates to:
  /// **'Resume trip'**
  String get resumeTrip;

  /// No description provided for @savedTripCouldNotBeClosed.
  ///
  /// In en, this message translates to:
  /// **'The saved trip could not be closed.'**
  String get savedTripCouldNotBeClosed;

  /// No description provided for @savedTripCannotBeRead.
  ///
  /// In en, this message translates to:
  /// **'Saved trip cannot be read'**
  String get savedTripCannotBeRead;

  /// No description provided for @savedTripCouldNotBeRead.
  ///
  /// In en, this message translates to:
  /// **'A saved trip could not be read. Close it to go online.'**
  String get savedTripCouldNotBeRead;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @unreadableTripCouldNotBeClosed.
  ///
  /// In en, this message translates to:
  /// **'The unreadable trip could not be closed.'**
  String get unreadableTripCouldNotBeClosed;

  /// No description provided for @openSavedTrip.
  ///
  /// In en, this message translates to:
  /// **'Open saved trip'**
  String get openSavedTrip;

  /// No description provided for @radar.
  ///
  /// In en, this message translates to:
  /// **'Radar'**
  String get radar;

  /// No description provided for @tapForDetails.
  ///
  /// In en, this message translates to:
  /// **'Tap for details'**
  String get tapForDetails;

  /// No description provided for @notActive.
  ///
  /// In en, this message translates to:
  /// **'Not active'**
  String get notActive;

  /// No description provided for @tapToScan.
  ///
  /// In en, this message translates to:
  /// **'Tap to scan'**
  String get tapToScan;

  /// No description provided for @tapForAll.
  ///
  /// In en, this message translates to:
  /// **'Tap for all'**
  String get tapForAll;

  /// No description provided for @scanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning'**
  String get scanning;

  /// No description provided for @retryNow.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get retryNow;

  /// No description provided for @thisStopNeedsVerifiedMapLocation.
  ///
  /// In en, this message translates to:
  /// **'This stop needs a verified map location before arrival.'**
  String get thisStopNeedsVerifiedMapLocation;

  /// No description provided for @locationUnavailableEnableLocationToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Location unavailable. Enable location to confirm arrival.'**
  String get locationUnavailableEnableLocationToConfirm;

  /// No description provided for @preciseLocationOff.
  ///
  /// In en, this message translates to:
  /// **'Precise location is off. Turn it on in Settings to show your position and confirm arrival.'**
  String get preciseLocationOff;

  /// No description provided for @preciseLocationOffShort.
  ///
  /// In en, this message translates to:
  /// **'Precise location off'**
  String get preciseLocationOffShort;

  /// No description provided for @locationUpdatingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Location updating…'**
  String get locationUpdatingEllipsis;

  /// No description provided for @reasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Reason: {title}'**
  String reasonTitle(Object title);

  /// No description provided for @onlyEndTripAfterYouHave.
  ///
  /// In en, this message translates to:
  /// **'Only end the trip after you have stopped in a safe place and the rider can exit safely.'**
  String get onlyEndTripAfterYouHave;

  /// No description provided for @thisTripCannotBeCancelledRight.
  ///
  /// In en, this message translates to:
  /// **'This trip cannot be cancelled right now.'**
  String get thisTripCannotBeCancelledRight;

  /// No description provided for @now.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get now;

  /// No description provided for @turnExclusiveOffersOff.
  ///
  /// In en, this message translates to:
  /// **'Turn Exclusive offers off'**
  String get turnExclusiveOffersOff;

  /// No description provided for @turnExclusiveOffersOn.
  ///
  /// In en, this message translates to:
  /// **'Turn Exclusive offers on'**
  String get turnExclusiveOffersOn;

  /// No description provided for @paidByCard.
  ///
  /// In en, this message translates to:
  /// **'Paid by card'**
  String get paidByCard;

  /// No description provided for @routeProgress.
  ///
  /// In en, this message translates to:
  /// **'Route progress'**
  String get routeProgress;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @pickingUpRiderName.
  ///
  /// In en, this message translates to:
  /// **'Picking up {riderName}'**
  String pickingUpRiderName(Object riderName);

  /// No description provided for @pickUpRiderName.
  ///
  /// In en, this message translates to:
  /// **'Pick up {riderName}'**
  String pickUpRiderName(Object riderName);

  /// No description provided for @paidWaitAtStopNumber.
  ///
  /// In en, this message translates to:
  /// **'Paid wait at stop {number}'**
  String paidWaitAtStopNumber(Object number);

  /// No description provided for @paidWaitRunning.
  ///
  /// In en, this message translates to:
  /// **'Paid wait running'**
  String get paidWaitRunning;

  /// No description provided for @paidWaitNoShowAvailable.
  ///
  /// In en, this message translates to:
  /// **'Paid wait · no-show available'**
  String get paidWaitNoShowAvailable;

  /// No description provided for @toDropOff.
  ///
  /// In en, this message translates to:
  /// **'To drop-off'**
  String get toDropOff;

  /// No description provided for @thenDropOff.
  ///
  /// In en, this message translates to:
  /// **'Then drop-off'**
  String get thenDropOff;

  /// No description provided for @youPickedUpRiderMinutesMin.
  ///
  /// In en, this message translates to:
  /// **'You picked up the rider {minutes} min ago. Finish only if the trip really ended.'**
  String youPickedUpRiderMinutesMin(Object minutes);

  /// No description provided for @orTellUsWhatSHappening.
  ///
  /// In en, this message translates to:
  /// **'Or tell us what\'s happening'**
  String get orTellUsWhatSHappening;

  /// No description provided for @whatIsHappeningQuestion.
  ///
  /// In en, this message translates to:
  /// **'What is happening?'**
  String get whatIsHappeningQuestion;

  /// No description provided for @thanksThisIsSavedToTrip.
  ///
  /// In en, this message translates to:
  /// **'Thanks, this is saved to the trip.'**
  String get thanksThisIsSavedToTrip;

  /// No description provided for @moveraCouldNotBeAlerted.
  ///
  /// In en, this message translates to:
  /// **'Movera could not be alerted'**
  String get moveraCouldNotBeAlerted;

  /// No description provided for @moveraSafetyTeamAlerted.
  ///
  /// In en, this message translates to:
  /// **'Movera safety team alerted'**
  String get moveraSafetyTeamAlerted;

  /// No description provided for @tellUsInFewWords.
  ///
  /// In en, this message translates to:
  /// **'Tell us in a few words'**
  String get tellUsInFewWords;

  /// No description provided for @recordingTime.
  ///
  /// In en, this message translates to:
  /// **'Recording {time}'**
  String recordingTime(Object time);

  /// No description provided for @savedOnlyOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'saved only on this phone'**
  String get savedOnlyOnThisPhone;

  /// No description provided for @recordAudio.
  ///
  /// In en, this message translates to:
  /// **'Record audio'**
  String get recordAudio;

  /// No description provided for @onlyOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'only on this phone'**
  String get onlyOnThisPhone;

  /// No description provided for @notAvailableOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'not available on this device'**
  String get notAvailableOnThisDevice;

  /// No description provided for @moveraRecordedThisTripAsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Movera recorded this trip as completed.'**
  String get moveraRecordedThisTripAsCompleted;

  /// No description provided for @moveraCancelledThisTripStopIn.
  ///
  /// In en, this message translates to:
  /// **'Movera cancelled this trip. Stop in a safe place before leaving this screen.'**
  String get moveraCancelledThisTripStopIn;

  /// No description provided for @moveraClosedThisTripStopIn.
  ///
  /// In en, this message translates to:
  /// **'Movera closed this trip. Stop in a safe place before leaving this screen.'**
  String get moveraClosedThisTripStopIn;

  /// No description provided for @thisTripWasCancelledFromYour.
  ///
  /// In en, this message translates to:
  /// **'This trip was cancelled from your account.'**
  String get thisTripWasCancelledFromYour;

  /// No description provided for @thisPickupWasClosedBecauseRider.
  ///
  /// In en, this message translates to:
  /// **'This pickup was closed because the rider did not arrive.'**
  String get thisPickupWasClosedBecauseRider;

  /// No description provided for @thisTripIsNoLongerActive.
  ///
  /// In en, this message translates to:
  /// **'This trip is no longer active.'**
  String get thisTripIsNoLongerActive;

  /// No description provided for @moveraGaveThisTripBackTo.
  ///
  /// In en, this message translates to:
  /// **'Movera gave this trip back to dispatch. Stop in a safe place before leaving this screen.'**
  String get moveraGaveThisTripBackTo;

  /// No description provided for @toNextStop.
  ///
  /// In en, this message translates to:
  /// **'To next stop'**
  String get toNextStop;

  /// No description provided for @onYourWay.
  ///
  /// In en, this message translates to:
  /// **'On your way'**
  String get onYourWay;

  /// No description provided for @onThisRide.
  ///
  /// In en, this message translates to:
  /// **'On this ride'**
  String get onThisRide;

  /// No description provided for @navigateWithGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Navigate with Google Maps'**
  String get navigateWithGoogleMaps;

  /// No description provided for @messageRider.
  ///
  /// In en, this message translates to:
  /// **'Message rider'**
  String get messageRider;

  /// No description provided for @retryRoute.
  ///
  /// In en, this message translates to:
  /// **'Retry route'**
  String get retryRoute;

  /// No description provided for @routeUnavailableYourTripRemainsActive.
  ///
  /// In en, this message translates to:
  /// **'Route unavailable. Your trip remains active.'**
  String get routeUnavailableYourTripRemainsActive;

  /// No description provided for @shareTripRecordAudioGetHelp.
  ///
  /// In en, this message translates to:
  /// **'Share trip, record audio, get help'**
  String get shareTripRecordAudioGetHelp;

  /// No description provided for @shareTripGetHelp.
  ///
  /// In en, this message translates to:
  /// **'Share trip, get help'**
  String get shareTripGetHelp;

  /// No description provided for @whyAreYouCancellingNextTripQuestion.
  ///
  /// In en, this message translates to:
  /// **'Why are you cancelling the next trip?'**
  String get whyAreYouCancellingNextTripQuestion;

  /// No description provided for @whyAreYouEndingTripQuestion.
  ///
  /// In en, this message translates to:
  /// **'Why are you ending the trip?'**
  String get whyAreYouEndingTripQuestion;

  /// No description provided for @whyAreYouCancellingQuestion.
  ///
  /// In en, this message translates to:
  /// **'Why are you cancelling?'**
  String get whyAreYouCancellingQuestion;

  /// No description provided for @pickReasonThatFitsBest.
  ///
  /// In en, this message translates to:
  /// **'Pick the reason that fits best.'**
  String get pickReasonThatFitsBest;

  /// No description provided for @returnToRequests.
  ///
  /// In en, this message translates to:
  /// **'Return to requests'**
  String get returnToRequests;

  /// No description provided for @takeCashBeforeYouFinish.
  ///
  /// In en, this message translates to:
  /// **'Take the cash before you finish.'**
  String get takeCashBeforeYouFinish;

  /// No description provided for @takeCashFromFirstBeforeYou.
  ///
  /// In en, this message translates to:
  /// **'Take the cash from {first} before you finish.'**
  String takeCashFromFirstBeforeYou(Object first);

  /// No description provided for @notYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get notYet;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'TO'**
  String get to;

  /// No description provided for @openWaybill.
  ///
  /// In en, this message translates to:
  /// **'Open waybill'**
  String get openWaybill;

  /// No description provided for @waybill.
  ///
  /// In en, this message translates to:
  /// **'Waybill'**
  String get waybill;

  /// No description provided for @thisStopHasNoFreeMinutes.
  ///
  /// In en, this message translates to:
  /// **'This stop has no free minutes. The whole wait is added to the fare.'**
  String get thisStopHasNoFreeMinutes;

  /// No description provided for @ruleForThisPickupRule.
  ///
  /// In en, this message translates to:
  /// **'Rule for this pickup: {rule}'**
  String ruleForThisPickupRule(Object rule);

  /// No description provided for @openingMinutesStayInsideFare.
  ///
  /// In en, this message translates to:
  /// **'The opening minutes stay inside the fare.'**
  String get openingMinutesStayInsideFare;

  /// No description provided for @waitTime.
  ///
  /// In en, this message translates to:
  /// **'Wait time'**
  String get waitTime;

  /// No description provided for @perMinuteFormattedMin.
  ///
  /// In en, this message translates to:
  /// **'{perMinuteFormatted} / min'**
  String perMinuteFormattedMin(Object perMinuteFormatted);

  /// No description provided for @youGetDriverShareWaitPercent.
  ///
  /// In en, this message translates to:
  /// **'You get {driverShareWaitPercent}% of the wait time.'**
  String youGetDriverShareWaitPercent(Object driverShareWaitPercent);

  /// No description provided for @youGetDriverShareWaitPercent2.
  ///
  /// In en, this message translates to:
  /// **'You get {driverShareWaitPercent}% of the wait time and {driverShareNoShowPercent}% of the no-show fee ({driverNoShowFeeFormatted}).'**
  String youGetDriverShareWaitPercent2(
    Object driverShareWaitPercent,
    Object driverShareNoShowPercent,
    Object driverNoShowFeeFormatted,
  );

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @theseFirstMinutesAreAlreadyPart.
  ///
  /// In en, this message translates to:
  /// **'These first minutes are already part of the fare.'**
  String get theseFirstMinutesAreAlreadyPart;

  /// No description provided for @waitTimeIsRunning.
  ///
  /// In en, this message translates to:
  /// **'Wait time is running'**
  String get waitTimeIsRunning;

  /// No description provided for @payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get payment;

  /// No description provided for @lastWaybill.
  ///
  /// In en, this message translates to:
  /// **'Last waybill'**
  String get lastWaybill;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @rateRider.
  ///
  /// In en, this message translates to:
  /// **'Rate {rider}'**
  String rateRider(Object rider);

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @passenger.
  ///
  /// In en, this message translates to:
  /// **'Passenger'**
  String get passenger;

  /// No description provided for @via.
  ///
  /// In en, this message translates to:
  /// **'Via'**
  String get via;

  /// No description provided for @to2.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to2;

  /// No description provided for @licensePlate.
  ///
  /// In en, this message translates to:
  /// **'License plate'**
  String get licensePlate;

  /// No description provided for @passengerCapacity.
  ///
  /// In en, this message translates to:
  /// **'Passenger capacity'**
  String get passengerCapacity;

  /// No description provided for @paidByPassenger.
  ///
  /// In en, this message translates to:
  /// **'Paid by the passenger'**
  String get paidByPassenger;

  /// No description provided for @moveraFee.
  ///
  /// In en, this message translates to:
  /// **'Movera fee'**
  String get moveraFee;

  /// No description provided for @roundToNearestWholeKronaIn.
  ///
  /// In en, this message translates to:
  /// **'* Round to the nearest whole krona in the taximeter.'**
  String get roundToNearestWholeKronaIn;

  /// No description provided for @samplePeriod.
  ///
  /// In en, this message translates to:
  /// **'Sample period'**
  String get samplePeriod;

  /// No description provided for @sampleDistance.
  ///
  /// In en, this message translates to:
  /// **'Sample distance'**
  String get sampleDistance;

  /// No description provided for @sample.
  ///
  /// In en, this message translates to:
  /// **'Sample'**
  String get sample;

  /// No description provided for @samplePickupStockholm.
  ///
  /// In en, this message translates to:
  /// **'Sample pickup, Stockholm'**
  String get samplePickupStockholm;

  /// No description provided for @sampleDropOffStockholm.
  ///
  /// In en, this message translates to:
  /// **'Sample drop-off, Stockholm'**
  String get sampleDropOffStockholm;

  /// No description provided for @pastRideRouteDriven.
  ///
  /// In en, this message translates to:
  /// **'Route driven'**
  String get pastRideRouteDriven;

  /// No description provided for @pastRidePlannedRoute.
  ///
  /// In en, this message translates to:
  /// **'Planned route'**
  String get pastRidePlannedRoute;

  /// No description provided for @pastRideRouteUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Route not available'**
  String get pastRideRouteUnavailable;

  /// No description provided for @paymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentMethod;

  /// No description provided for @settledInYourNextPayout.
  ///
  /// In en, this message translates to:
  /// **'Settled in your next payout'**
  String get settledInYourNextPayout;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get last7Days;

  /// No description provided for @loadingRideHistoryEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading ride history…'**
  String get loadingRideHistoryEllipsis;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @rides.
  ///
  /// In en, this message translates to:
  /// **'Rides'**
  String get rides;

  /// No description provided for @latestRides.
  ///
  /// In en, this message translates to:
  /// **'Latest rides'**
  String get latestRides;

  /// No description provided for @viewAllVisibleRideCountRides.
  ///
  /// In en, this message translates to:
  /// **'View all {visibleRideCount} rides'**
  String viewAllVisibleRideCountRides(Object visibleRideCount);

  /// No description provided for @periodRidesRidesInPeriodLabel.
  ///
  /// In en, this message translates to:
  /// **'{periodRides} rides in {periodLabel}'**
  String periodRidesRidesInPeriodLabel(Object periodRides, Object periodLabel);

  /// No description provided for @week.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get week;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @recordedFares.
  ///
  /// In en, this message translates to:
  /// **'Recorded earnings'**
  String get recordedFares;

  /// No description provided for @tipsAndFees.
  ///
  /// In en, this message translates to:
  /// **'Tips and fees'**
  String get tipsAndFees;

  /// No description provided for @notAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get notAvailable;

  /// No description provided for @otherEarnings.
  ///
  /// In en, this message translates to:
  /// **'Other earnings'**
  String get otherEarnings;

  /// No description provided for @otherEarningsTripsLengthCash.
  ///
  /// In en, this message translates to:
  /// **'Other earnings · {tripsLength} cash'**
  String otherEarningsTripsLengthCash(Object tripsLength);

  /// No description provided for @totalYouOweMovera.
  ///
  /// In en, this message translates to:
  /// **'Total you owe Movera'**
  String get totalYouOweMovera;

  /// No description provided for @totalMoveraOwesYou.
  ///
  /// In en, this message translates to:
  /// **'Total Movera owes you'**
  String get totalMoveraOwesYou;

  /// No description provided for @totalBalance.
  ///
  /// In en, this message translates to:
  /// **'Total balance'**
  String get totalBalance;

  /// No description provided for @settledInYourNextPayout2.
  ///
  /// In en, this message translates to:
  /// **'Settled in your next payout.'**
  String get settledInYourNextPayout2;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @work.
  ///
  /// In en, this message translates to:
  /// **'WORK'**
  String get work;

  /// No description provided for @scheduledRides.
  ///
  /// In en, this message translates to:
  /// **'Scheduled rides'**
  String get scheduledRides;

  /// No description provided for @reservationsAndAcceptedTrips.
  ///
  /// In en, this message translates to:
  /// **'Reservations and accepted trips'**
  String get reservationsAndAcceptedTrips;

  /// No description provided for @promotions.
  ///
  /// In en, this message translates to:
  /// **'Promotions'**
  String get promotions;

  /// No description provided for @messagesAndSupportTickets.
  ///
  /// In en, this message translates to:
  /// **'Messages and support tickets'**
  String get messagesAndSupportTickets;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @sampleRating.
  ///
  /// In en, this message translates to:
  /// **'Sample rating {rating}'**
  String sampleRating(Object rating);

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @soundVoice.
  ///
  /// In en, this message translates to:
  /// **'Sound & voice'**
  String get soundVoice;

  /// No description provided for @savingPreferencesEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Saving preferences…'**
  String get savingPreferencesEllipsis;

  /// No description provided for @localDemoPreferencesSavedOnThis.
  ///
  /// In en, this message translates to:
  /// **'Local demo preferences — saved on this device; effects are previews.'**
  String get localDemoPreferencesSavedOnThis;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @playsEvenWhenPhoneIsSilent.
  ///
  /// In en, this message translates to:
  /// **'Plays even when the phone is silent'**
  String get playsEvenWhenPhoneIsSilent;

  /// No description provided for @voice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get voice;

  /// No description provided for @voiceNavigation.
  ///
  /// In en, this message translates to:
  /// **'Voice navigation'**
  String get voiceNavigation;

  /// No description provided for @spokenTurnsWhileYouDrive.
  ///
  /// In en, this message translates to:
  /// **'Spoken turns while you drive'**
  String get spokenTurnsWhileYouDrive;

  /// No description provided for @readRiderMessages.
  ///
  /// In en, this message translates to:
  /// **'Read rider messages'**
  String get readRiderMessages;

  /// No description provided for @readsNewChatMessagesAloud.
  ///
  /// In en, this message translates to:
  /// **'Reads new chat messages aloud'**
  String get readsNewChatMessagesAloud;

  /// No description provided for @testAlerts.
  ///
  /// In en, this message translates to:
  /// **'Test alerts'**
  String get testAlerts;

  /// No description provided for @testVoice.
  ///
  /// In en, this message translates to:
  /// **'Test voice'**
  String get testVoice;

  /// No description provided for @playingAlertSoundMock.
  ///
  /// In en, this message translates to:
  /// **'Playing alert sound (mock)'**
  String get playingAlertSoundMock;

  /// No description provided for @playingVoiceSoundMock.
  ///
  /// In en, this message translates to:
  /// **'Playing voice sound (mock)'**
  String get playingVoiceSoundMock;

  /// No description provided for @tellRidersIfYouAreDeaf.
  ///
  /// In en, this message translates to:
  /// **'Tell riders if you are deaf or hard of hearing.'**
  String get tellRidersIfYouAreDeaf;

  /// No description provided for @screenFlashesWhenRequestArrives.
  ///
  /// In en, this message translates to:
  /// **'The screen flashes when a request arrives.'**
  String get screenFlashesWhenRequestArrives;

  /// No description provided for @vibrationForRequests.
  ///
  /// In en, this message translates to:
  /// **'Vibration for requests'**
  String get vibrationForRequests;

  /// No description provided for @unavailableInDemo.
  ///
  /// In en, this message translates to:
  /// **'Unavailable in demo'**
  String get unavailableInDemo;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @trustedContact.
  ///
  /// In en, this message translates to:
  /// **'Trusted contact'**
  String get trustedContact;

  /// No description provided for @trustedContactsStayOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Trusted contacts stay on this device. Calling opens your dialer.'**
  String get trustedContactsStayOnThisDevice;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @relation.
  ///
  /// In en, this message translates to:
  /// **'Relation'**
  String get relation;

  /// No description provided for @savingContactEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Saving contact…'**
  String get savingContactEllipsis;

  /// No description provided for @saveContact.
  ///
  /// In en, this message translates to:
  /// **'Save contact'**
  String get saveContact;

  /// No description provided for @recentPayouts.
  ///
  /// In en, this message translates to:
  /// **'Recent payouts'**
  String get recentPayouts;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @previewOnly.
  ///
  /// In en, this message translates to:
  /// **'Preview only'**
  String get previewOnly;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @priority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get priority;

  /// No description provided for @labelUnavailableInDemo.
  ///
  /// In en, this message translates to:
  /// **'{label} — unavailable in demo'**
  String labelUnavailableInDemo(Object label);

  /// No description provided for @routeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Route updated'**
  String get routeUpdated;

  /// No description provided for @paidWaiting.
  ///
  /// In en, this message translates to:
  /// **'Paid waiting'**
  String get paidWaiting;

  /// No description provided for @nearValue.
  ///
  /// In en, this message translates to:
  /// **'Near {value}'**
  String nearValue(Object value);

  /// No description provided for @trafficAheadValueMin.
  ///
  /// In en, this message translates to:
  /// **'Traffic ahead · +{value} min'**
  String trafficAheadValueMin(Object value);

  /// No description provided for @tollAhead.
  ///
  /// In en, this message translates to:
  /// **'Toll ahead'**
  String get tollAhead;

  /// Notification title: a scheduled ride was reassigned because the driver's ETA was too late.
  ///
  /// In en, this message translates to:
  /// **'Ride given to another driver'**
  String get lateEtaReassignedTitle;

  /// Why a scheduled ride was reassigned early: the driver's ETA to the pickup was too late.
  ///
  /// In en, this message translates to:
  /// **'Ride given to another driver — you would reach the {time} pickup about {minutes} min late.'**
  String lateEtaReassignedNote(String time, int minutes);

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @languageZoneDefault.
  ///
  /// In en, this message translates to:
  /// **'Default for your zone'**
  String get languageZoneDefault;

  /// No description provided for @languageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Language not saved. Try again.'**
  String get languageSaveFailed;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @todayCaps.
  ///
  /// In en, this message translates to:
  /// **'TODAY'**
  String get todayCaps;

  /// No description provided for @statusRest.
  ///
  /// In en, this message translates to:
  /// **'REST'**
  String get statusRest;

  /// No description provided for @statusHold.
  ///
  /// In en, this message translates to:
  /// **'HOLD'**
  String get statusHold;

  /// No description provided for @whenInMinutes.
  ///
  /// In en, this message translates to:
  /// **'In {minutes} min'**
  String whenInMinutes(Object minutes);

  /// No description provided for @whenInHours.
  ///
  /// In en, this message translates to:
  /// **'In {hours} h'**
  String whenInHours(Object hours);

  /// No description provided for @whenToday.
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String whenToday(Object time);

  /// No description provided for @whenTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow {time}'**
  String whenTomorrow(Object time);

  /// No description provided for @menuOnline.
  ///
  /// In en, this message translates to:
  /// **'ONLINE'**
  String get menuOnline;

  /// No description provided for @menuOffline.
  ///
  /// In en, this message translates to:
  /// **'OFFLINE'**
  String get menuOffline;

  /// No description provided for @menuReady.
  ///
  /// In en, this message translates to:
  /// **'READY'**
  String get menuReady;

  /// No description provided for @menuPending.
  ///
  /// In en, this message translates to:
  /// **'PENDING'**
  String get menuPending;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @tripsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 trip} other{{count} trips}}'**
  String tripsCount(int count);

  /// No description provided for @stopsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 stop} other{{count} stops}}'**
  String stopsCount(int count);

  /// No description provided for @licensePlateNumber.
  ///
  /// In en, this message translates to:
  /// **'License plate number'**
  String get licensePlateNumber;

  /// No description provided for @termsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get termsOfUse;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @verificationUnavailableDemo.
  ///
  /// In en, this message translates to:
  /// **'Verification is unavailable in this demo.'**
  String get verificationUnavailableDemo;

  /// No description provided for @welcomeBackRiding.
  ///
  /// In en, this message translates to:
  /// **'Welcome back! Let’s get you riding'**
  String get welcomeBackRiding;

  /// No description provided for @socialSignInNeedsService.
  ///
  /// In en, this message translates to:
  /// **'Apple and Google sign-in require the account service.'**
  String get socialSignInNeedsService;

  /// No description provided for @todayLower.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get todayLower;

  /// No description provided for @tomorrowLower.
  ///
  /// In en, this message translates to:
  /// **'tomorrow'**
  String get tomorrowLower;

  /// No description provided for @youCanGoOnlineNow.
  ///
  /// In en, this message translates to:
  /// **'You can go online now.'**
  String get youCanGoOnlineNow;

  /// No description provided for @uploadNew.
  ///
  /// In en, this message translates to:
  /// **'Upload new'**
  String get uploadNew;

  /// No description provided for @vehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get vehicle;

  /// No description provided for @reminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get reminder;

  /// No description provided for @laterLower.
  ///
  /// In en, this message translates to:
  /// **'later'**
  String get laterLower;

  /// No description provided for @route.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get route;

  /// No description provided for @tomorrowAtClock.
  ///
  /// In en, this message translates to:
  /// **'tomorrow {clock}'**
  String tomorrowAtClock(String clock);

  /// No description provided for @subject.
  ///
  /// In en, this message translates to:
  /// **'Subject'**
  String get subject;

  /// No description provided for @tellUsWhatHappened.
  ///
  /// In en, this message translates to:
  /// **'Tell us what happened'**
  String get tellUsWhatHappened;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// No description provided for @vehicles.
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get vehicles;

  /// No description provided for @year.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get year;

  /// No description provided for @make.
  ///
  /// In en, this message translates to:
  /// **'Make'**
  String get make;

  /// No description provided for @searchByMake.
  ///
  /// In en, this message translates to:
  /// **'Search by make'**
  String get searchByMake;

  /// No description provided for @model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// No description provided for @searchByModel.
  ///
  /// In en, this message translates to:
  /// **'Search by model'**
  String get searchByModel;

  /// No description provided for @selectEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Select...'**
  String get selectEllipsis;

  /// No description provided for @requiredMark.
  ///
  /// In en, this message translates to:
  /// **'* Required'**
  String get requiredMark;

  /// No description provided for @takingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Taking photo…'**
  String get takingPhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @waybillLocalDemo.
  ///
  /// In en, this message translates to:
  /// **'Local demo'**
  String get waybillLocalDemo;

  /// No description provided for @waybillDemoRadar.
  ///
  /// In en, this message translates to:
  /// **'Demo Radar'**
  String get waybillDemoRadar;

  /// No description provided for @vehicleDataUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Vehicle data unavailable'**
  String get vehicleDataUnavailable;

  /// No description provided for @positionOfCount.
  ///
  /// In en, this message translates to:
  /// **'{position} of {count}'**
  String positionOfCount(int position, int count);

  /// No description provided for @moveraDriver.
  ///
  /// In en, this message translates to:
  /// **'Movera Driver'**
  String get moveraDriver;

  /// No description provided for @legalPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'Movera Driver uses location, trip and vehicle data to assign rides, show routes and keep a waybill on this device.\n\nDemo builds keep this information in memory on the phone. Nothing is sold to advertisers. You can log out at any time from Profile.\n\nWhen a live backend is connected, the same screens will keep using this policy text until a signed version is published.'**
  String get legalPrivacyBody;

  /// No description provided for @legalTermsBody.
  ///
  /// In en, this message translates to:
  /// **'You agree to drive only with a valid licence, insurance and a vehicle that matches the documents in this app.\n\nRadar offers are first-come. Matching another order while on a trip is optional. Completing a trip creates a waybill you can reopen from Home.\n\nMovera may suspend a demo account that misuses Safety tools or emergency calling.\n\nCrash and error reports: when the app crashes or shows an error, it automatically sends a report to Movera so we can fix it: the error, where in the app it happened, the app version, the platform and the time. Names, phone numbers, e-mail addresses, addresses and locations are removed before the report leaves your device. Reports are kept for 30 days.'**
  String get legalTermsBody;

  /// No description provided for @privacyPolicyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicyTitle;

  /// No description provided for @termsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get termsOfService;

  /// No description provided for @myBank.
  ///
  /// In en, this message translates to:
  /// **'My bank'**
  String get myBank;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @stay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stay;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String minutesAgo(int minutes);

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @logsPreview.
  ///
  /// In en, this message translates to:
  /// **'Driving log preview'**
  String get logsPreview;

  /// No description provided for @logsSampleNotLive.
  ///
  /// In en, this message translates to:
  /// **'Sample driving-time data · not live'**
  String get logsSampleNotLive;

  /// No description provided for @logsSampleWeek.
  ///
  /// In en, this message translates to:
  /// **'Sample week'**
  String get logsSampleWeek;

  /// No description provided for @monday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get monday;

  /// No description provided for @tuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get tuesday;

  /// No description provided for @wednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get wednesday;

  /// No description provided for @thursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get thursday;

  /// No description provided for @logsOnlineFromTo.
  ///
  /// In en, this message translates to:
  /// **'Online {from} – {to}'**
  String logsOnlineFromTo(String from, String to);

  /// No description provided for @logsSampleOnlineState.
  ///
  /// In en, this message translates to:
  /// **'Sample online state'**
  String get logsSampleOnlineState;

  /// No description provided for @logsDemoCompliance.
  ///
  /// In en, this message translates to:
  /// **'Demo compliance copy only. Driving and break limits are not connected to live account or regulatory data.'**
  String get logsDemoCompliance;

  /// No description provided for @notYourRealRateYet.
  ///
  /// In en, this message translates to:
  /// **'not your real rate yet'**
  String get notYourRealRateYet;

  /// No description provided for @tripsConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Trips confirmed'**
  String get tripsConfirmed;

  /// No description provided for @sampleNumbersNotReal.
  ///
  /// In en, this message translates to:
  /// **'Sample numbers for this preview, not your real rate.'**
  String get sampleNumbersNotReal;

  /// No description provided for @moreInformation.
  ///
  /// In en, this message translates to:
  /// **'More Information'**
  String get moreInformation;

  /// No description provided for @view.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get view;

  /// No description provided for @selectCountry.
  ///
  /// In en, this message translates to:
  /// **'Select Country'**
  String get selectCountry;

  /// No description provided for @searchCountry.
  ///
  /// In en, this message translates to:
  /// **'Search Country'**
  String get searchCountry;

  /// BQ-V42: the Arrive hint; meters = the trip's terms.autoArriveMeters (contract v0.18.93, admin setting per zone), 100 when the server sends none.
  ///
  /// In en, this message translates to:
  /// **'Move within {meters} m of the pickup to arrive.'**
  String moveWithin100MOfPickup(int meters);

  /// BQ-V42: the Arrive hint at a middle stop; meters = the trip's terms.autoArriveMeters, 100 when the server sends none.
  ///
  /// In en, this message translates to:
  /// **'Move within {meters} m of the stop to arrive.'**
  String moveWithin100MOfStop(int meters);

  /// No description provided for @recordAudioStarting.
  ///
  /// In en, this message translates to:
  /// **'starting…'**
  String get recordAudioStarting;

  /// No description provided for @photoTooLargeForDevice.
  ///
  /// In en, this message translates to:
  /// **'Photo is too large to keep on this device.'**
  String get photoTooLargeForDevice;

  /// No description provided for @photoStorageFull.
  ///
  /// In en, this message translates to:
  /// **'Photo storage on this device is full. Remove photos from another vehicle first.'**
  String get photoStorageFull;

  /// Payment method: paid by card in the app.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get paymentCard;

  /// Label after the live offer count on the Radar list.
  ///
  /// In en, this message translates to:
  /// **'OFFERS'**
  String get offersBadge;

  /// No description provided for @locationNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Movera can\'t see your location, so trips can\'t reach you.'**
  String get locationNotAllowed;

  /// No description provided for @locationBlockedSettings.
  ///
  /// In en, this message translates to:
  /// **'Location is blocked for Movera. Allow it in Settings to get trips.'**
  String get locationBlockedSettings;

  /// No description provided for @myFleet.
  ///
  /// In en, this message translates to:
  /// **'My fleet'**
  String get myFleet;

  /// No description provided for @notifCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your notifications.'**
  String get notifCouldNotLoad;

  /// No description provided for @notifNone.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet. Fleet invitations and answers show here.'**
  String get notifNone;

  /// No description provided for @notifTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifTitle;

  /// No description provided for @notifSectionNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get notifSectionNew;

  /// No description provided for @notifSectionEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get notifSectionEarlier;

  /// No description provided for @notifYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get notifYesterday;

  /// No description provided for @notifEmptyTrips.
  ///
  /// In en, this message translates to:
  /// **'No trip notices yet.'**
  String get notifEmptyTrips;

  /// No description provided for @notifEmptyMoney.
  ///
  /// In en, this message translates to:
  /// **'Nothing about your money today.'**
  String get notifEmptyMoney;

  /// No description provided for @notifEmptyAccount.
  ///
  /// In en, this message translates to:
  /// **'No notices about your account.'**
  String get notifEmptyAccount;

  /// No description provided for @notifEmptyMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages from Movera yet.'**
  String get notifEmptyMessages;

  /// No description provided for @notifPageFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load more notifications.'**
  String get notifPageFailed;

  /// No description provided for @supportClosedByMovera.
  ///
  /// In en, this message translates to:
  /// **'Closed by Movera. You can’t reply here any more.'**
  String get supportClosedByMovera;

  /// No description provided for @message.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get message;

  /// Contract status word statusWords.families.tripStatus.draft (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get swTripStatusDraft;

  /// Contract status word statusWords.families.tripStatus.quoted (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Quoted'**
  String get swTripStatusQuoted;

  /// Contract status word statusWords.families.tripStatus.requested (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get swTripStatusRequested;

  /// Contract status word statusWords.families.tripStatus.searching (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Searching'**
  String get swTripStatusSearching;

  /// Contract status word statusWords.families.tripStatus.offered (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Offered'**
  String get swTripStatusOffered;

  /// Contract status word statusWords.families.tripStatus.accepted (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get swTripStatusAccepted;

  /// Contract status word statusWords.families.tripStatus.driver_to_pickup (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Driver to pickup'**
  String get swTripStatusDriverToPickup;

  /// Contract status word statusWords.families.tripStatus.arrived (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get swTripStatusArrived;

  /// Contract status word statusWords.families.tripStatus.rider_onboard (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Rider onboard'**
  String get swTripStatusRiderOnboard;

  /// Contract status word statusWords.families.tripStatus.in_trip (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'In trip'**
  String get swTripStatusInTrip;

  /// Contract status word statusWords.families.tripStatus.approaching_dropoff (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Approaching drop-off'**
  String get swTripStatusApproachingDropoff;

  /// Contract status word statusWords.families.tripStatus.completed (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get swTripStatusCompleted;

  /// Contract status word statusWords.families.tripStatus.cancelled_by_rider (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Cancelled by rider'**
  String get swTripStatusCancelledByRider;

  /// Contract status word statusWords.families.tripStatus.cancelled_by_driver (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Cancelled by driver'**
  String get swTripStatusCancelledByDriver;

  /// Contract status word statusWords.families.tripStatus.cancelled_by_admin (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Cancelled by admin'**
  String get swTripStatusCancelledByAdmin;

  /// Contract status word statusWords.families.tripStatus.cancelled_by_system (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Cancelled by system'**
  String get swTripStatusCancelledBySystem;

  /// Contract status word statusWords.families.tripStatus.no_show (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'No show'**
  String get swTripStatusNoShow;

  /// Contract status word statusWords.families.tripStatus.expired (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get swTripStatusExpired;

  /// Contract status word statusWords.families.tripStatus.failed (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get swTripStatusFailed;

  /// Contract status word statusWords.families.driverAccountStatus.pending (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get swDriverAccountStatusPending;

  /// Contract status word statusWords.families.driverAccountStatus.active (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get swDriverAccountStatusActive;

  /// Contract status word statusWords.families.driverAccountStatus.on_hold (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Awaiting review'**
  String get swDriverAccountStatusOnHold;

  /// Contract status word statusWords.families.driverAccountStatus.suspended (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get swDriverAccountStatusSuspended;

  /// Contract status word statusWords.families.driverOnlineStatus.offline (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get swDriverOnlineStatusOffline;

  /// Contract status word statusWords.families.driverOnlineStatus.going_online (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Going online'**
  String get swDriverOnlineStatusGoingOnline;

  /// Contract status word statusWords.families.driverOnlineStatus.online (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get swDriverOnlineStatusOnline;

  /// Contract status word statusWords.families.driverOnlineStatus.on_trip (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'On a trip'**
  String get swDriverOnlineStatusOnTrip;

  /// Contract status word statusWords.families.driverOnlineStatus.suspended (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get swDriverOnlineStatusSuspended;

  /// Contract status word statusWords.families.paymentStatus.pending (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get swPaymentStatusPending;

  /// Contract status word statusWords.families.paymentStatus.authorized (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Authorized'**
  String get swPaymentStatusAuthorized;

  /// Contract status word statusWords.families.paymentStatus.captured (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Captured'**
  String get swPaymentStatusCaptured;

  /// Contract status word statusWords.families.paymentStatus.failed (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get swPaymentStatusFailed;

  /// Contract status word statusWords.families.paymentStatus.refunded (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get swPaymentStatusRefunded;

  /// Contract status word statusWords.families.paymentStatus.partially_refunded (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Partially refunded'**
  String get swPaymentStatusPartiallyRefunded;

  /// Contract status word statusWords.families.feeStatus.paid (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get swFeeStatusPaid;

  /// Contract status word statusWords.families.feeStatus.owed (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Owed'**
  String get swFeeStatusOwed;

  /// Contract status word statusWords.families.feeStatus.waived (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Waived'**
  String get swFeeStatusWaived;

  /// Contract status word statusWords.families.payoutStatus.pending (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get swPayoutStatusPending;

  /// Contract status word statusWords.families.payoutStatus.paid (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get swPayoutStatusPaid;

  /// Contract status word statusWords.families.documentStatus.needed (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Needed'**
  String get swDocumentStatusNeeded;

  /// Contract status word statusWords.families.documentStatus.in_review (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get swDocumentStatusInReview;

  /// Contract status word statusWords.families.documentStatus.approved (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get swDocumentStatusApproved;

  /// Contract status word statusWords.families.documentStatus.rejected (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get swDocumentStatusRejected;

  /// Contract status word statusWords.families.documentStatus.expired (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get swDocumentStatusExpired;

  /// Contract status word statusWords.families.documentStatus.expiring (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Expiring'**
  String get swDocumentStatusExpiring;

  /// Contract status word statusWords.families.documentStatus.missing (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get swDocumentStatusMissing;

  /// Contract status word statusWords.families.documentStatus.waiting_for_movera (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Waiting for Movera'**
  String get swDocumentStatusWaitingForMovera;

  /// Contract status word statusWords.families.ticketStatus.open (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get swTicketStatusOpen;

  /// Contract status word statusWords.families.ticketStatus.pending (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get swTicketStatusPending;

  /// Contract status word statusWords.families.ticketStatus.resolved (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Solved'**
  String get swTicketStatusResolved;

  /// Contract status word statusWords.families.ticketStatus.closed (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get swTicketStatusClosed;

  /// Contract status word statusWords.families.vehicleReviewStatus.in_review (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get swVehicleReviewStatusInReview;

  /// Contract status word statusWords.families.vehicleReviewStatus.approved (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get swVehicleReviewStatusApproved;

  /// Contract status word statusWords.families.vehicleReviewStatus.rejected (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get swVehicleReviewStatusRejected;

  /// Contract status word statusWords.families.offerStatus.open (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get swOfferStatusOpen;

  /// Contract status word statusWords.families.offerStatus.claimed (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get swOfferStatusClaimed;

  /// Contract status word statusWords.families.offerStatus.claimed_elsewhere (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Claimed elsewhere'**
  String get swOfferStatusClaimedElsewhere;

  /// Contract status word statusWords.families.offerStatus.declined (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get swOfferStatusDeclined;

  /// Contract status word statusWords.families.offerStatus.expired (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get swOfferStatusExpired;

  /// Contract status word statusWords.families.offerStatus.withdrawn (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get swOfferStatusWithdrawn;

  /// Contract status word statusWords.families.ratingStatus.not_requested (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Not requested'**
  String get swRatingStatusNotRequested;

  /// Contract status word statusWords.families.ratingStatus.pending (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get swRatingStatusPending;

  /// Contract status word statusWords.families.ratingStatus.submitted (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get swRatingStatusSubmitted;

  /// Contract status word statusWords.families.ratingStatus.skipped (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get swRatingStatusSkipped;

  /// Contract v0.18.3 R7 push (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Get notices when the app is closed?'**
  String get pushAskTitle;

  /// Contract v0.18.3 R7 push (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Movera tells you when a document is about to expire, when Movera has checked your documents or car, about fleet invitations and messages from riders. You can turn this off at any time in your browser or phone settings.'**
  String get pushAskBody;

  /// Contract v0.18.3 R7 push (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get pushAskAllow;

  /// Contract v0.18.3 R7 push (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get pushAskLater;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Turn on location to go online'**
  String get locationRequired;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get locationOpenSettings;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'You were set offline – tap to go online again'**
  String get setOfflineLine;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'You are not eligible to drive in this area'**
  String get outsideAreaTitle;

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'You get no trips here. Drive back to {zones} to get trips.'**
  String outsideAreaBody(String zones);

  /// Contract v0.18.4 driverHome (driver group 3, owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get outsideAreaOk;

  /// Contract v0.18.5 legal (G1-B2).
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load the text. Check the connection and try again.'**
  String get legalCouldNotLoad;

  /// G4 decision 2: online with the sound off (app text; not in contract v0.18.6).
  ///
  /// In en, this message translates to:
  /// **'Sound is off – you may miss offers'**
  String get soundOffNotice;

  /// G4 decision 2: the browser plays no sound before a tap.
  ///
  /// In en, this message translates to:
  /// **'Tap to allow sound'**
  String get soundOffTapToAllow;

  /// G5 status item 3 (driver-g5.md): the Google Maps / Waze choice.
  ///
  /// In en, this message translates to:
  /// **'Navigation app'**
  String get navigationApp;

  /// G5 status item 3: under the navigation app choice.
  ///
  /// In en, this message translates to:
  /// **'Opens from the map button during a trip'**
  String get navigationAppHint;

  /// G5 status item 3: the trip map button when Waze is chosen.
  ///
  /// In en, this message translates to:
  /// **'Navigate with Waze'**
  String get navigateWithWaze;

  /// G5 status item 3: Waze could not be opened.
  ///
  /// In en, this message translates to:
  /// **'Waze is unavailable.'**
  String get wazeIsUnavailable;

  /// G5 status item 3: the trip settings could not be saved on the phone.
  ///
  /// In en, this message translates to:
  /// **'Navigation app not saved. Try again.'**
  String get navigationAppSaveFailed;

  /// No description provided for @suspendedShortBody.
  ///
  /// In en, this message translates to:
  /// **'Your account is paused. Contact support.'**
  String get suspendedShortBody;

  /// No description provided for @previewBanner.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get previewBanner;

  /// No description provided for @previewNotSent.
  ///
  /// In en, this message translates to:
  /// **'Preview – not sent'**
  String get previewNotSent;

  /// Contract status word statusWords.families.payoutStatus.pending_approval (tool/gen_status_words.py).
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval'**
  String get swPayoutStatusPendingApproval;

  /// Status strip under the clock while the driver is online (owner-approved).
  ///
  /// In en, this message translates to:
  /// **'You\'re online'**
  String get statusStripOnline;

  /// v0.18.37 §61: trip settings row; he goes offline when his trips end.
  ///
  /// In en, this message translates to:
  /// **'Go offline after this trip'**
  String get goOfflineAfterTrip;

  /// v0.18.37 §61: trip sheet banner while the server holds Driver.offlineAfterTrip.
  ///
  /// In en, this message translates to:
  /// **'Going offline after this trip'**
  String get goingOfflineAfterTrip;

  /// v0.18.37 §61: undo of going offline after the trip.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get goingOfflineUndo;

  /// v0.18.37 §61: contract.json driverHome.setOffline.reasons.after_trip.
  ///
  /// In en, this message translates to:
  /// **'You went offline after your trip'**
  String get offlineReasonAfterTrip;

  /// v0.18.65 §86: the trip radar's stop / start of next trips did not reach the server; the radar goes back.
  ///
  /// In en, this message translates to:
  /// **'Next trips could not be changed. Try again.'**
  String get nextTripsSwitchFailed;

  /// v0.18.205 guest booking: grey line under the guest's name on a trip card; name = the account holder's first name.
  ///
  /// In en, this message translates to:
  /// **'Guest of {name}'**
  String guestOfName(String name);

  /// v0.18.205 screen reader label of the guest name block: guest name, then the account holder's first name.
  ///
  /// In en, this message translates to:
  /// **'{guest}, guest of {name}'**
  String guestSpokenLabel(String guest, String name);

  /// Home sheet row: the car photos
  ///
  /// In en, this message translates to:
  /// **'Car photos'**
  String get homeRowCarPhotos;

  /// Home sheet row: the e-mail
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get homeRowNotVerified;

  /// Home sheet row: why the e-mail must be verified
  ///
  /// In en, this message translates to:
  /// **'It is needed for approval.'**
  String get homeRowEmailForApproval;

  /// Home sheet row: Movera rejected the document
  ///
  /// In en, this message translates to:
  /// **'Not approved'**
  String get homeRowNotApproved;

  /// Home sheet row: the document is in review
  ///
  /// In en, this message translates to:
  /// **'Movera is checking it'**
  String get homeRowMoveraChecks;

  /// Home sheet row; when: "in 12 days", "tomorrow"
  ///
  /// In en, this message translates to:
  /// **'Expires {when}'**
  String homeRowExpires(String when);

  /// Home sheet row: the driver is in no fleet
  ///
  /// In en, this message translates to:
  /// **'You are not in a fleet'**
  String get homeRowNoFleet;

  /// Home sheet row under the name of the fleet
  ///
  /// In en, this message translates to:
  /// **'Invited you'**
  String get homeRowInvited;

  /// Home sheet row: what the driver owes
  ///
  /// In en, this message translates to:
  /// **'Debt to Movera'**
  String get homeRowDebt;

  /// Home sheet row: what he owes and the limit, both from the server
  ///
  /// In en, this message translates to:
  /// **'{owed} (limit {limit})'**
  String homeRowOwes(String owed, String limit);

  /// Home sheet row, under the debt
  ///
  /// In en, this message translates to:
  /// **'You get no cash trips until you pay Movera.'**
  String get homeRowOwesDetail;

  /// Home sheet row: a new kind of reminder
  ///
  /// In en, this message translates to:
  /// **'Needs action'**
  String get homeRowToDo;

  /// Home sheet row: button that opens the car list
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get homeRowChoose;

  /// Share my location switch on the trip sheet (v0.18.144, owner OK pending).
  ///
  /// In en, this message translates to:
  /// **'Share my location'**
  String get liveShareSwitch;

  /// Under the switch: the rider sees the driver (v0.18.144).
  ///
  /// In en, this message translates to:
  /// **'{rider} sees you on the map.'**
  String liveDriverShareBody(String rider);

  /// Consent / privacy line under the switch (v0.18.144, owner + legal OK pending).
  ///
  /// In en, this message translates to:
  /// **'Your live location is sent only to your rider until pickup and is not saved.'**
  String get liveDriverPrivacyNote;

  /// The rider shares; metres from the pickup (v0.18.144).
  ///
  /// In en, this message translates to:
  /// **'{rider} is sharing their location ({meters} m from pickup)'**
  String liveRiderSharing(String rider, String meters);

  /// Map label of the rider live dot (v0.18.144).
  ///
  /// In en, this message translates to:
  /// **'{rider} · live'**
  String liveRiderLive(String rider);

  /// Contract v0.18.209 moveraCredit (Lane B job 1): trip end subtitle of the collect sheet when Movera pays part of the fare; cash = what the rider pays in the car (the server's cashDue), credit = Movera's part (the server's moveraCredit). Verbatim contract texts.driverCollect.
  ///
  /// In en, this message translates to:
  /// **'Collect {cash}. Movera pays {credit} of the fare for the rider.'**
  String creditCollectLine(String cash, String credit);

  /// Contract v0.18.209 moveraCredit (Lane B job 1): trip summary row: the full fare incl. VAT (the server's total). Verbatim contract texts.receiptFare.
  ///
  /// In en, this message translates to:
  /// **'Fare incl. VAT'**
  String get creditReceiptFare;

  /// Contract v0.18.209 moveraCredit (Lane B job 1): short form of Movera's part of the fare: trip summary row, wallet week line and year statement line. Verbatim contract texts.line.
  ///
  /// In en, this message translates to:
  /// **'Movera promotion'**
  String get creditPromotionLine;

  /// Contract v0.18.209 moveraCredit (Lane B job 1): trip summary row: the cash the rider pays the driver (the server's cashDue). Verbatim contract texts.receiptPaidToDriver.
  ///
  /// In en, this message translates to:
  /// **'Paid to driver'**
  String get creditReceiptPaidToDriver;

  /// Contract v0.18.209 moveraCredit (Lane B job 1): the full label of Movera's part of the fare of one trip (collect sheet note, year statement trip line). Verbatim contract texts.ledgerLine.
  ///
  /// In en, this message translates to:
  /// **'Promotion paid by Movera on behalf of the rider, part of the fare for trip {trip}'**
  String creditLedgerLine(String trip);

  /// Contract v0.18.209 moveraCredit (Lane B job 1): trip summary row: the wallet part of the fare (the server's walletApplied), on its own row.
  ///
  /// In en, this message translates to:
  /// **'Paid from the rider\'s wallet'**
  String get creditWalletPart;

  /// Contract v0.18.209 moveraCredit (Lane B job 1): collect sheet row: the driver's money for the trip (the server's driverTotal), worked out by the server on the full fare.
  ///
  /// In en, this message translates to:
  /// **'You earn'**
  String get creditYouEarn;

  /// Contract v0.18.209 moveraCredit (Lane B job 1): collect sheet note under the summary rows: Movera's part is settled in the weekly payout.
  ///
  /// In en, this message translates to:
  /// **'Movera settles the {credit} in your weekly payout.'**
  String creditPaidInWeeklyPayout(String credit);

  /// Contract v0.18.209 moveraCredit (Lane B job 1): collect sheet chip when the phone has no connection and the amount stored at trip start is shown.
  ///
  /// In en, this message translates to:
  /// **'Offline · amount fixed at trip start'**
  String get creditOfflineFixed;

  /// Contract v0.18.209 moveraCredit (Lane B job 1): shown when Payment collected is tapped offline: a route change may have made a new amount.
  ///
  /// In en, this message translates to:
  /// **'No connection. The server must confirm the amount before the trip is finished.'**
  String get creditNeedsServer;

  /// Contract v0.18.209 moveraCredit (Lane B job 1): wallet note under the Movera promotion line.
  ///
  /// In en, this message translates to:
  /// **'Paid in your weekly payout.'**
  String get creditWalletPaidOut;

  /// No description provided for @islandRadarOffers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 offer · radar} other{{count} offers · radar}}'**
  String islandRadarOffers(int count);

  /// Admin text key island.online (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Radar online'**
  String get islandOnline;

  /// Admin text key island.offline (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Radar offline'**
  String get islandOffline;

  /// Admin text key island.riderCancelled (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Rider cancelled'**
  String get islandRiderCancelled;

  /// Admin text key island.riderEndedTrip (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Rider ended trip'**
  String get islandRiderEndedTrip;

  /// Admin text key island.tripRemoved (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Trip removed by Movera'**
  String get islandTripRemoved;

  /// Admin text key island.cancelFee (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'+{amount}'**
  String islandCancelFee(Object amount);

  /// Admin text key island.cancelNoFee (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'no fee'**
  String get islandCancelNoFee;

  /// Admin text key island.reservationCancelled (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'{time} cancelled'**
  String islandReservationCancelled(Object time);

  /// Admin text key island.matching (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Matching…'**
  String get islandMatching;

  /// Admin text key island.matched (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Trip matched'**
  String get islandMatched;

  /// Admin text key island.takenByOther (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Taken by another driver'**
  String get islandTakenByOther;

  /// Admin text key island.tripUnavailable (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Trip unavailable'**
  String get islandTripUnavailable;

  /// Admin text key island.noConnection (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get islandNoConnection;

  /// Admin text key island.contactSupport (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get islandContactSupport;

  /// Admin text key island.accountOnHold (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Account on hold · Contact support'**
  String get islandAccountOnHold;

  /// Admin text key island.accountNotActive (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Account not active · Finish sign-up'**
  String get islandAccountNotActive;

  /// Admin text key island.newReservation (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'New reservation'**
  String get islandNewReservation;

  /// Admin text key island.exclusiveRide (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Exclusive ride'**
  String get islandExclusiveRide;

  /// Admin text key island.exclusiveReservation (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Exclusive reservation'**
  String get islandExclusiveReservation;

  /// Admin text key island.reservationAccepted (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Reservation accepted'**
  String get islandReservationAccepted;

  /// Admin text key island.reservationAcceptedAt (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Accepted · pickup {time}'**
  String islandReservationAcceptedAt(Object time);

  /// Admin text key island.noLongerAvailable (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'No longer available'**
  String get islandNoLongerAvailable;

  /// Admin text key island.assignedByMovera (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Assigned by Movera'**
  String get islandAssignedByMovera;

  /// Admin text key island.assignmentAccepted (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Scheduled ride accepted'**
  String get islandAssignmentAccepted;

  /// Admin text key island.assignmentNotAccepted (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Assignment not accepted'**
  String get islandAssignmentNotAccepted;

  /// Admin text key island.pickupIn (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'{time} pickup in {left}'**
  String islandPickupIn(Object time, Object left);

  /// Admin text key island.goOnlineFor (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Go online for {time} pickup'**
  String islandGoOnlineFor(Object time);

  /// Admin text key island.leaveNow (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Leave for {time}'**
  String islandLeaveNow(Object time);

  /// Admin text key island.headToPickup (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Head to your {time} pickup'**
  String islandHeadToPickup(Object time);

  /// Admin text key island.givenToBackup (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Given to backup driver'**
  String get islandGivenToBackup;

  /// Admin text key island.lateReassigned (Content › Driver app texts). The ETA showed the driver would reach the scheduled pickup too late, so the ride went to another driver.
  ///
  /// In en, this message translates to:
  /// **'Reassigned · {minutes} min late'**
  String islandLateReassigned(Object minutes);

  /// Admin text key island.cashOn (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Cash rides on'**
  String get islandCashOn;

  /// Admin text key island.cashOff (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Cash rides off'**
  String get islandCashOff;

  /// Admin text key island.offlineMissed (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Offline: {count} offers missed'**
  String islandOfflineMissed(Object count);

  /// Admin text key island.drivingLeft (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left to drive'**
  String islandDrivingLeft(Object minutes);

  /// Admin text key island.restUntil (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Rest until {time}'**
  String islandRestUntil(Object time);

  /// Admin text key island.restOver (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Rest over'**
  String get islandRestOver;

  /// Admin text key island.documentExpires (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'{document} expires {when}'**
  String islandDocumentExpires(Object document, Object when);

  /// Admin text key island.documentExpired (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'{document} expired'**
  String islandDocumentExpired(Object document);

  /// Admin text key island.documentInReview (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'New document in review'**
  String get islandDocumentInReview;

  /// Admin text key island.documentApproved (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Document approved'**
  String get islandDocumentApproved;

  /// Admin text key island.highDemand (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'High demand · {area}'**
  String islandHighDemand(Object area);

  /// Admin text key island.scheduledPaused (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Scheduled rides paused'**
  String get islandScheduledPaused;

  /// Admin text key island.savedTripOpen (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Saved trip open'**
  String get islandSavedTripOpen;

  /// Admin text key island.newerTripKept (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Newer trip kept'**
  String get islandNewerTripKept;

  /// Admin text key island.recordSetAside (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Trip record set aside'**
  String get islandRecordSetAside;

  /// Admin text key island.recoveryFailed (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Recovery failed'**
  String get islandRecoveryFailed;

  /// Admin text key island.tripNotClosed (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Trip not closed'**
  String get islandTripNotClosed;

  /// Admin text key island.closeSavedTrip (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Close saved trip'**
  String get islandCloseSavedTrip;

  /// Admin text key island.seeEarnings (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Tap to see earnings'**
  String get islandSeeEarnings;

  /// Admin text key island.destinationsUsed (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Today\'s destinations used'**
  String get islandDestinationsUsed;

  /// Admin text key island.destinationOff (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Destination mode is off here'**
  String get islandDestinationOff;

  /// Admin text key island.destinationEnded (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Destination mode ended'**
  String get islandDestinationEnded;

  /// No description provided for @mapUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Map unavailable. Check your connection, then reopen Movera.'**
  String get mapUnavailable;

  /// No description provided for @orbMatch.
  ///
  /// In en, this message translates to:
  /// **'MATCH'**
  String get orbMatch;

  /// No description provided for @orbWait.
  ///
  /// In en, this message translates to:
  /// **'WAIT'**
  String get orbWait;

  /// No description provided for @orbOff.
  ///
  /// In en, this message translates to:
  /// **'OFF'**
  String get orbOff;

  /// No description provided for @orbOn.
  ///
  /// In en, this message translates to:
  /// **'ON'**
  String get orbOn;

  /// No description provided for @orbNew.
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get orbNew;

  /// No description provided for @orbLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get orbLive;

  /// No description provided for @orbPaused.
  ///
  /// In en, this message translates to:
  /// **'PAUSED'**
  String get orbPaused;

  /// No description provided for @orbStarting.
  ///
  /// In en, this message translates to:
  /// **'STARTING'**
  String get orbStarting;

  /// No description provided for @orbGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get orbGo;

  /// No description provided for @orbGoOn.
  ///
  /// In en, this message translates to:
  /// **'ON'**
  String get orbGoOn;

  /// No description provided for @orbGoOff.
  ///
  /// In en, this message translates to:
  /// **'OFF'**
  String get orbGoOff;

  /// No description provided for @quickHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get quickHistory;

  /// No description provided for @navArrived.
  ///
  /// In en, this message translates to:
  /// **'ARRIVED'**
  String get navArrived;

  /// No description provided for @navNear.
  ///
  /// In en, this message translates to:
  /// **'NEAR'**
  String get navNear;

  /// No description provided for @navNow.
  ///
  /// In en, this message translates to:
  /// **'NOW'**
  String get navNow;

  /// No description provided for @navArrive.
  ///
  /// In en, this message translates to:
  /// **'Arrive'**
  String get navArrive;

  /// No description provided for @navHeadOut.
  ///
  /// In en, this message translates to:
  /// **'Head out'**
  String get navHeadOut;

  /// No description provided for @navKeepLeft.
  ///
  /// In en, this message translates to:
  /// **'Keep left'**
  String get navKeepLeft;

  /// No description provided for @navKeepRight.
  ///
  /// In en, this message translates to:
  /// **'Keep right'**
  String get navKeepRight;

  /// No description provided for @navTunnelAhead.
  ///
  /// In en, this message translates to:
  /// **'Tunnel ahead'**
  String get navTunnelAhead;

  /// No description provided for @navTollRoadAhead.
  ///
  /// In en, this message translates to:
  /// **'Toll road ahead'**
  String get navTollRoadAhead;

  /// No description provided for @navContinueStraight.
  ///
  /// In en, this message translates to:
  /// **'Continue straight'**
  String get navContinueStraight;

  /// No description provided for @navContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get navContinue;

  /// No description provided for @navRoundabout.
  ///
  /// In en, this message translates to:
  /// **'Roundabout'**
  String get navRoundabout;

  /// No description provided for @navRoundaboutExit.
  ///
  /// In en, this message translates to:
  /// **'Roundabout, exit {exit}'**
  String navRoundaboutExit(String exit);

  /// No description provided for @navRoundaboutUTurn.
  ///
  /// In en, this message translates to:
  /// **'Roundabout, U-turn'**
  String get navRoundaboutUTurn;

  /// No description provided for @navRoundaboutUTurnExit.
  ///
  /// In en, this message translates to:
  /// **'Roundabout, U-turn · exit {exit}'**
  String navRoundaboutUTurnExit(String exit);

  /// No description provided for @navSignedExit.
  ///
  /// In en, this message translates to:
  /// **'Exit {exit}'**
  String navSignedExit(String exit);

  /// No description provided for @navSignedExitTowards.
  ///
  /// In en, this message translates to:
  /// **'Exit {exit} · {place}'**
  String navSignedExitTowards(String exit, String place);

  /// No description provided for @navExitLeft.
  ///
  /// In en, this message translates to:
  /// **'Exit left'**
  String get navExitLeft;

  /// No description provided for @navExitRight.
  ///
  /// In en, this message translates to:
  /// **'Exit right'**
  String get navExitRight;

  /// No description provided for @navTakeExit.
  ///
  /// In en, this message translates to:
  /// **'Take the exit'**
  String get navTakeExit;

  /// No description provided for @navRampOnto.
  ///
  /// In en, this message translates to:
  /// **'Take the ramp onto'**
  String get navRampOnto;

  /// No description provided for @navRampLeft.
  ///
  /// In en, this message translates to:
  /// **'Take the ramp on the left'**
  String get navRampLeft;

  /// No description provided for @navRampRight.
  ///
  /// In en, this message translates to:
  /// **'Take the ramp on the right'**
  String get navRampRight;

  /// No description provided for @navRamp.
  ///
  /// In en, this message translates to:
  /// **'Take the ramp'**
  String get navRamp;

  /// No description provided for @navMergeLeft.
  ///
  /// In en, this message translates to:
  /// **'Merge left'**
  String get navMergeLeft;

  /// No description provided for @navMergeRight.
  ///
  /// In en, this message translates to:
  /// **'Merge right'**
  String get navMergeRight;

  /// No description provided for @navMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get navMerge;

  /// No description provided for @navForkLeft.
  ///
  /// In en, this message translates to:
  /// **'At the fork, go left'**
  String get navForkLeft;

  /// No description provided for @navForkRight.
  ///
  /// In en, this message translates to:
  /// **'At the fork, go right'**
  String get navForkRight;

  /// No description provided for @navContinueAtFork.
  ///
  /// In en, this message translates to:
  /// **'Continue at the fork'**
  String get navContinueAtFork;

  /// No description provided for @navTurnLeft.
  ///
  /// In en, this message translates to:
  /// **'Turn left'**
  String get navTurnLeft;

  /// No description provided for @navTurnRight.
  ///
  /// In en, this message translates to:
  /// **'Turn right'**
  String get navTurnRight;

  /// No description provided for @navEndOfRoad.
  ///
  /// In en, this message translates to:
  /// **'End of the road'**
  String get navEndOfRoad;

  /// No description provided for @navUTurn.
  ///
  /// In en, this message translates to:
  /// **'U-turn'**
  String get navUTurn;

  /// No description provided for @navSharpLeft.
  ///
  /// In en, this message translates to:
  /// **'Turn sharp left'**
  String get navSharpLeft;

  /// No description provided for @navSharpRight.
  ///
  /// In en, this message translates to:
  /// **'Turn sharp right'**
  String get navSharpRight;

  /// No description provided for @navSlightLeft.
  ///
  /// In en, this message translates to:
  /// **'Turn slight left'**
  String get navSlightLeft;

  /// No description provided for @navSlightRight.
  ///
  /// In en, this message translates to:
  /// **'Turn slight right'**
  String get navSlightRight;

  /// No description provided for @navDistanceNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get navDistanceNow;

  /// No description provided for @navMeters.
  ///
  /// In en, this message translates to:
  /// **'{meters} m'**
  String navMeters(String meters);

  /// No description provided for @navKilometers.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String navKilometers(String km);

  /// No description provided for @navDecimalMark.
  ///
  /// In en, this message translates to:
  /// **'.'**
  String get navDecimalMark;

  /// No description provided for @navInDistance.
  ///
  /// In en, this message translates to:
  /// **'in {distance}'**
  String navInDistance(String distance);

  /// No description provided for @navActionIn.
  ///
  /// In en, this message translates to:
  /// **'{action} in {distance}'**
  String navActionIn(String action, String distance);

  /// No description provided for @navActionNow.
  ///
  /// In en, this message translates to:
  /// **'{action} now'**
  String navActionNow(String action);

  /// No description provided for @navActionFor.
  ///
  /// In en, this message translates to:
  /// **'{action} {distance}'**
  String navActionFor(String action, String distance);

  /// No description provided for @navOnto.
  ///
  /// In en, this message translates to:
  /// **'{action} onto {road}'**
  String navOnto(String action, String road);

  /// No description provided for @navArriveAtDestination.
  ///
  /// In en, this message translates to:
  /// **'Arrive at destination'**
  String get navArriveAtDestination;

  /// No description provided for @navHeadOutOn.
  ///
  /// In en, this message translates to:
  /// **'Head out on {road}'**
  String navHeadOutOn(String road);

  /// No description provided for @navContinueOn.
  ///
  /// In en, this message translates to:
  /// **'Continue on {road}'**
  String navContinueOn(String road);

  /// No description provided for @navRoundaboutContinue.
  ///
  /// In en, this message translates to:
  /// **'At the roundabout, continue'**
  String get navRoundaboutContinue;

  /// No description provided for @navRoundaboutTakeExit.
  ///
  /// In en, this message translates to:
  /// **'At roundabout, take exit {exit}'**
  String navRoundaboutTakeExit(String exit);

  /// No description provided for @navExitOnLeft.
  ///
  /// In en, this message translates to:
  /// **'Take the exit on the left'**
  String get navExitOnLeft;

  /// No description provided for @navExitOnRight.
  ///
  /// In en, this message translates to:
  /// **'Take the exit on the right'**
  String get navExitOnRight;

  /// No description provided for @navEndTurnLeft.
  ///
  /// In en, this message translates to:
  /// **'Turn left at the end of the road'**
  String get navEndTurnLeft;

  /// No description provided for @navEndTurnRight.
  ///
  /// In en, this message translates to:
  /// **'Turn right at the end of the road'**
  String get navEndTurnRight;

  /// No description provided for @navAtEndOfRoad.
  ///
  /// In en, this message translates to:
  /// **'At the end of the road'**
  String get navAtEndOfRoad;

  /// No description provided for @navMakeUTurn.
  ///
  /// In en, this message translates to:
  /// **'Make a U-turn'**
  String get navMakeUTurn;

  /// No description provided for @navUseLeftLanes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use the left lane} other{Use the {count} left lanes}}'**
  String navUseLeftLanes(int count);

  /// No description provided for @navUseRightLanes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use the right lane} other{Use the {count} right lanes}}'**
  String navUseRightLanes(int count);

  /// No description provided for @navUseMiddleLanes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use the middle lane} other{Use the {count} middle lanes}}'**
  String navUseMiddleLanes(int count);

  /// No description provided for @navTowards.
  ///
  /// In en, this message translates to:
  /// **'towards {place}'**
  String navTowards(String place);

  /// No description provided for @navToDestination.
  ///
  /// In en, this message translates to:
  /// **'To destination'**
  String get navToDestination;

  /// No description provided for @navExitSemantics.
  ///
  /// In en, this message translates to:
  /// **'{cue}, exit {exit}'**
  String navExitSemantics(String cue, String exit);

  /// No description provided for @navPickupAhead.
  ///
  /// In en, this message translates to:
  /// **'Pickup ahead'**
  String get navPickupAhead;

  /// No description provided for @navDropOffAhead.
  ///
  /// In en, this message translates to:
  /// **'Drop-off ahead'**
  String get navDropOffAhead;

  /// No description provided for @navPointAhead.
  ///
  /// In en, this message translates to:
  /// **'{point} ahead'**
  String navPointAhead(String point);

  /// No description provided for @navToPickup.
  ///
  /// In en, this message translates to:
  /// **'Navigate to pickup'**
  String get navToPickup;

  /// No description provided for @navToPoint.
  ///
  /// In en, this message translates to:
  /// **'Navigate to {point}'**
  String navToPoint(String point);

  /// No description provided for @navDropOffLower.
  ///
  /// In en, this message translates to:
  /// **'drop-off'**
  String get navDropOffLower;

  /// No description provided for @navWaitingForRider.
  ///
  /// In en, this message translates to:
  /// **'Waiting for rider'**
  String get navWaitingForRider;

  /// No description provided for @navRouteUpdating.
  ///
  /// In en, this message translates to:
  /// **'Route updating…'**
  String get navRouteUpdating;

  /// No description provided for @navRouteRecalculating.
  ///
  /// In en, this message translates to:
  /// **'Recalculating route…'**
  String get navRouteRecalculating;

  /// No description provided for @navRouteUnavailableRetry.
  ///
  /// In en, this message translates to:
  /// **'Route unavailable — retry'**
  String get navRouteUnavailableRetry;

  /// No description provided for @navRouteUnavailableLocation.
  ///
  /// In en, this message translates to:
  /// **'Route unavailable — check location'**
  String get navRouteUnavailableLocation;

  /// No description provided for @destChooseOneAddress.
  ///
  /// In en, this message translates to:
  /// **'Choose one address'**
  String get destChooseOneAddress;

  /// No description provided for @destTripsInYourDirection.
  ///
  /// In en, this message translates to:
  /// **'Trips in your direction'**
  String get destTripsInYourDirection;

  /// No description provided for @destMoveraPrioritizes.
  ///
  /// In en, this message translates to:
  /// **'Movera will prioritize requests that keep you moving toward this address.'**
  String get destMoveraPrioritizes;

  /// No description provided for @destAddAddress.
  ///
  /// In en, this message translates to:
  /// **'Add destination address'**
  String get destAddAddress;

  /// No description provided for @destSuggestedAddresses.
  ///
  /// In en, this message translates to:
  /// **'Suggested addresses'**
  String get destSuggestedAddresses;

  /// No description provided for @destResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get destResults;

  /// No description provided for @destNoAddressFound.
  ///
  /// In en, this message translates to:
  /// **'No address found'**
  String get destNoAddressFound;

  /// No description provided for @destTryAnother.
  ///
  /// In en, this message translates to:
  /// **'Try another street, place, or area.'**
  String get destTryAnother;

  /// No description provided for @destFastestRoute.
  ///
  /// In en, this message translates to:
  /// **'Fastest route to your destination'**
  String get destFastestRoute;

  /// No description provided for @destOnlyTripsYourWay.
  ///
  /// In en, this message translates to:
  /// **'You get all trips; those heading your way are marked “On your way”.'**
  String destOnlyTripsYourWay(String place);

  /// No description provided for @destArriveBy.
  ///
  /// In en, this message translates to:
  /// **'Arrive by {time}'**
  String destArriveBy(String time);

  /// No description provided for @destConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm destination'**
  String get destConfirm;

  /// No description provided for @queueAirportPreview.
  ///
  /// In en, this message translates to:
  /// **'Airport queue preview'**
  String get queueAirportPreview;

  /// No description provided for @queueSample10Ahead.
  ///
  /// In en, this message translates to:
  /// **'Sample: 10 drivers ahead'**
  String get queueSample10Ahead;

  /// No description provided for @queueViewSampleDetails.
  ///
  /// In en, this message translates to:
  /// **'view sample details'**
  String get queueViewSampleDetails;

  /// No description provided for @queueClose.
  ///
  /// In en, this message translates to:
  /// **'Close queue position'**
  String get queueClose;

  /// No description provided for @queueMyPosition.
  ///
  /// In en, this message translates to:
  /// **'My Queue position'**
  String get queueMyPosition;

  /// No description provided for @queueMediumWait.
  ///
  /// In en, this message translates to:
  /// **'Medium Wait'**
  String get queueMediumWait;

  /// No description provided for @queueSampleRank.
  ///
  /// In en, this message translates to:
  /// **'Sample Rank'**
  String get queueSampleRank;

  /// No description provided for @queueUnavailablePreview.
  ///
  /// In en, this message translates to:
  /// **'Queue unavailable — preview'**
  String get queueUnavailablePreview;

  /// No description provided for @queueRanks.
  ///
  /// In en, this message translates to:
  /// **'Ranks'**
  String get queueRanks;

  /// No description provided for @mapCameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Map camera unavailable — tap recenter to retry'**
  String get mapCameraUnavailable;

  /// No description provided for @mapOfArea.
  ///
  /// In en, this message translates to:
  /// **'Map of {area}'**
  String mapOfArea(String area);

  /// How many places match the destination search.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 found} other{{count} found}}'**
  String destResultsFound(int count);

  /// Estimated wait in the queue position preview.
  ///
  /// In en, this message translates to:
  /// **'About 15–30 min wait'**
  String get queueEstimatedWait;

  /// Label above the sample count of drivers ahead in the queue.
  ///
  /// In en, this message translates to:
  /// **'Drivers ahead'**
  String get queueDriversAhead;

  /// Map: the name of the driver's own car marker.
  ///
  /// In en, this message translates to:
  /// **'Your car'**
  String get mapYourCar;

  /// No description provided for @destRecentAddresses.
  ///
  /// In en, this message translates to:
  /// **'Your recent destinations'**
  String get destRecentAddresses;

  /// No description provided for @destSearchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Address search is not available'**
  String get destSearchUnavailable;

  /// No description provided for @destSearchTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get destSearchTryAgain;

  /// No description provided for @destSearchStart.
  ///
  /// In en, this message translates to:
  /// **'Search for an address'**
  String get destSearchStart;

  /// No description provided for @destSearchStartBody.
  ///
  /// In en, this message translates to:
  /// **'Type a street, a place or a city. Your last 5 destinations show here.'**
  String get destSearchStartBody;

  /// On the Match bar, once the trip is won.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get offerMatched;

  /// On the Match bar of an offer that is gone.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get offerNotAvailable;

  /// How many offers the Radar list shows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 offer} other{{count} offers}}'**
  String radarOffersCount(int count);

  /// Island notice: the full-screen Radar list is locked while the car drives (Dispatch › Modes, offers.radarApp.fullLockWhileDriving).
  ///
  /// In en, this message translates to:
  /// **'Radar list locked while driving'**
  String get islandRadarListDriving;

  /// Island notice: admin switched the full-screen Radar list off (offers.radarApp.fullOn).
  ///
  /// In en, this message translates to:
  /// **'Radar list is off'**
  String get islandRadarListOff;

  /// Collect sheet, trip island and ride lines on a ride paid with Klarna, Revolut Pay or Link (the server says paymentMethod card + appPaymentMethod; contract v0.18.229 appPaymentMethods.driverTexts, word for word).
  ///
  /// In en, this message translates to:
  /// **'Paid in the app – collect nothing'**
  String get paidInAppCollectNothing;

  /// Collect sheet subtitle on a ride paid with Klarna, Revolut Pay or Link (contract v0.18.229 appPaymentMethods.driverTexts, word for word).
  ///
  /// In en, this message translates to:
  /// **'The rider paid in the app with Klarna, Revolut Pay or Link. Take no money from the rider.'**
  String get paidInAppCollectNothingSub;

  /// Pay Movera screen title and its pay button (contract v0.18.139 driverPayRequest; owner 2026-11-20 temporary monthly pay request).
  ///
  /// In en, this message translates to:
  /// **'Pay Movera'**
  String get payMoveraTitle;

  /// Pay Movera: label of the reference (driver id + month) the driver writes on the payment.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get payMoveraReference;

  /// Pay Movera: shown above the pay button; the link is opened as it is, the app adds no amount.
  ///
  /// In en, this message translates to:
  /// **'The payment page opens in your browser. Enter the amount and the reference there.'**
  String get payMoveraHowTo;

  /// Pay Movera: the payment is confirmed by hand by Movera (admin Driver paid Movera).
  ///
  /// In en, this message translates to:
  /// **'The amount goes down when Movera has confirmed your payment.'**
  String get payMoveraConfirmNote;

  /// Pay Movera: copy button of the amount / the reference.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get payMoveraCopy;

  /// Pay Movera: snackbar after a copy.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get payMoveraCopied;

  /// Pay Movera: label of the amount row with its copy button.
  ///
  /// In en, this message translates to:
  /// **'Amount to pay'**
  String get payMoveraAmountToPay;

  /// Pay Movera: the browser could not open the admin's payment link.
  ///
  /// In en, this message translates to:
  /// **'Could not open the payment page. Please try again.'**
  String get payMoveraLinkFailed;

  /// Pay Movera: GET /driver/pay-movera failed; never a made-up amount.
  ///
  /// In en, this message translates to:
  /// **'Could not load what you owe Movera. Try again later.'**
  String get payMoveraUnavailable;

  /// Pay Movera (DRAFT, Stripe): the button that pays what he owes now by card or Apple Pay; the amount is the server's.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount} by card'**
  String payMoveraPayByCard(String amount);

  /// Pay Movera (DRAFT, Stripe): the server's owed went down after the payment.
  ///
  /// In en, this message translates to:
  /// **'Paid. Thank you.'**
  String get payMoveraCardPaid;

  /// Pay Movera (DRAFT, Stripe): the sheet said paid, the server has not confirmed yet.
  ///
  /// In en, this message translates to:
  /// **'Payment received. We are checking it.'**
  String get payMoveraCardChecking;

  /// Pay Movera (DRAFT, Stripe): the payment failed or could not start.
  ///
  /// In en, this message translates to:
  /// **'The payment did not go through. Try again.'**
  String get payMoveraCardFailed;

  /// Pay Movera (DRAFT, Stripe): what he owes changed before the sheet opened; the screen reloads.
  ///
  /// In en, this message translates to:
  /// **'The amount changed. Check it and try again.'**
  String get payMoveraAmountChanged;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Title of the preferred areas picker opened by the house icon on Booked rides. Owner 2026-11-28: title "Favourite areas" (key kept, Rule 21).
  ///
  /// In en, this message translates to:
  /// **'Favourite areas'**
  String get schedPreferredAreasTitle;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Under the title.
  ///
  /// In en, this message translates to:
  /// **'Choose areas where you want booked rides'**
  String get schedPreferredAreasSubtitle;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Top right: unselect every area (save still needed).
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get schedPreferredAreasClear;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Search field hint: an area name or a full address.
  ///
  /// In en, this message translates to:
  /// **'Search an area or address'**
  String get schedPreferredAreasSearchHint;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Small grey line under the search field.
  ///
  /// In en, this message translates to:
  /// **'We save only the area, never the street or number.'**
  String get schedPreferredAreasAddressPrivacy;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Section header when the search is empty: his areas first, then his zone's areas A-Z.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get schedPreferredAreasSuggestions;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Section header of the area results.
  ///
  /// In en, this message translates to:
  /// **'Areas'**
  String get schedPreferredAreasAreasHeader;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Section header of the address results (existing address service).
  ///
  /// In en, this message translates to:
  /// **'Addresses'**
  String get schedPreferredAreasAddressesHeader;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): The search found no area and no address.
  ///
  /// In en, this message translates to:
  /// **'No area found'**
  String get schedPreferredAreasNoMatch;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Pinned black button, shown only when the selection changed.
  ///
  /// In en, this message translates to:
  /// **'Save ({count})'**
  String schedPreferredAreasSave(int count);

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Notice after a save.
  ///
  /// In en, this message translates to:
  /// **'Saved. Booked rides in your areas show first.'**
  String get schedPreferredAreasSaved;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Empty state title (mockup frame 4).
  ///
  /// In en, this message translates to:
  /// **'No areas chosen'**
  String get schedPreferredAreasEmptyTitle;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Empty state text.
  ///
  /// In en, this message translates to:
  /// **'You get booked rides from the whole zone'**
  String get schedPreferredAreasEmptyBody;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Empty state link: puts the cursor in the search field.
  ///
  /// In en, this message translates to:
  /// **'Choose areas'**
  String get schedPreferredAreasChoose;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Toast after an address was turned into its area.
  ///
  /// In en, this message translates to:
  /// **'{address} is in {area} - added'**
  String schedPreferredAreasAddressAdded(String address, String area);

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): /driver/areas/at answered no area.
  ///
  /// In en, this message translates to:
  /// **'This address is outside the areas of your zones. Choose an address in your zone.'**
  String get schedPreferredAreasNoAreaForAddress;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): The address service found no position.
  ///
  /// In en, this message translates to:
  /// **'Address not found. Try again.'**
  String get schedPreferredAreasAddressNotFound;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): The address's area was already selected.
  ///
  /// In en, this message translates to:
  /// **'{area} is already chosen'**
  String schedPreferredAreasAlreadyChosen(String area);

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Small label on a booked ride whose pickup is in one of his preferred areas (DriverReservation.inPreferredArea).
  ///
  /// In en, this message translates to:
  /// **'In your area'**
  String get schedInYourArea;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): Profile › Legal row: who made the area outlines.
  ///
  /// In en, this message translates to:
  /// **'Map data sources'**
  String get legalMapDataSources;

  /// v0.18.172 contract.json#preferredAreas (owner 2026-11-27/28; owner OK of the texts pending): contract.json#preferredAreas.attribution, word for word.
  ///
  /// In en, this message translates to:
  /// **'Map areas: Sweden © SCB (Statistics Sweden), CC0. France © IGN – ADMIN EXPRESS, Licence Ouverte 2.0.'**
  String get legalMapDataSourcesBody;

  /// v0.18.172 contract.json#preferredAreas (reviewer 2026-11-28; owner OK of the text pending): Save refused: too_many_areas (the zone's most, from the server).
  ///
  /// In en, this message translates to:
  /// **'You can choose at most {max} areas. Remove one and save again.'**
  String schedPreferredAreasTooMany(int max);

  /// v0.18.172 contract.json#preferredAreas (reviewer 2026-11-28; owner OK of the text pending): Save refused: area_not_found (an admin switched the area off); it leaves the selection, the driver saves the rest.
  ///
  /// In en, this message translates to:
  /// **'{areas} is no longer offered by Movera and was removed. Tap Save to keep the others.'**
  String schedPreferredAreasRemovedGone(String areas);

  /// v0.18.172 contract.json#preferredAreas (reviewer 2026-11-28; owner OK of the text pending): Save refused for another reason (not the network).
  ///
  /// In en, this message translates to:
  /// **'Could not save. Try again.'**
  String get schedPreferredAreasSaveFailed;

  /// v0.18.172 owner 2026-11-28 (two groups in Bokade resor): Header above the first open booked ride in his favourite areas (server order, inPreferredArea).
  ///
  /// In en, this message translates to:
  /// **'In your favourite areas'**
  String get schedGroupFavourites;

  /// v0.18.172 owner 2026-11-28 (two groups in Bokade resor): Header above the first open booked ride outside his favourite areas.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get schedGroupOthers;

  /// v0.18.172 owner 2026-11-28 (two groups in Bokade resor): Line at the top when he has favourite areas but none of the open rides is in them.
  ///
  /// In en, this message translates to:
  /// **'0 bookings in your favourite areas'**
  String get schedGroupNoneInFavourites;

  /// No description provided for @reservation.
  ///
  /// In en, this message translates to:
  /// **'Reservation'**
  String get reservation;

  /// No description provided for @leaveNowForPickupTimePickup.
  ///
  /// In en, this message translates to:
  /// **'Leave now for {pickupTime} pickup'**
  String leaveNowForPickupTimePickup(Object pickupTime);

  /// No description provided for @reservationTime.
  ///
  /// In en, this message translates to:
  /// **'Reservation · {time}'**
  String reservationTime(Object time);

  /// No description provided for @schedRidesHidden.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 ride hidden} other{{count} rides hidden}}'**
  String schedRidesHidden(int count);

  /// No description provided for @schedClashBody.
  ///
  /// In en, this message translates to:
  /// **'It clashes with your {time} pickup: not enough time to get there.'**
  String schedClashBody(String time);

  /// No description provided for @schedAvailableToday.
  ///
  /// In en, this message translates to:
  /// **'Available today'**
  String get schedAvailableToday;

  /// No description provided for @schedUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get schedUpcoming;

  /// No description provided for @schedPreviewNotBinding.
  ///
  /// In en, this message translates to:
  /// **'Preview — not binding. Decisions last until the app restarts.'**
  String get schedPreviewNotBinding;

  /// No description provided for @schedNoneYet.
  ///
  /// In en, this message translates to:
  /// **'No scheduled rides yet. Reservations from Movera will show up here.'**
  String get schedNoneYet;

  /// No description provided for @schedAcceptedPickupAt.
  ///
  /// In en, this message translates to:
  /// **'Accepted · pickup {time}'**
  String schedAcceptedPickupAt(String time);

  /// No description provided for @schedReservationCancelled.
  ///
  /// In en, this message translates to:
  /// **'Reservation cancelled'**
  String get schedReservationCancelled;

  /// No description provided for @schedToAirport.
  ///
  /// In en, this message translates to:
  /// **'To airport'**
  String get schedToAirport;

  /// No description provided for @schedFromAirport.
  ///
  /// In en, this message translates to:
  /// **'From airport'**
  String get schedFromAirport;

  /// No description provided for @schedPlanAhead.
  ///
  /// In en, this message translates to:
  /// **'Plan ahead and choose your next trip'**
  String get schedPlanAhead;

  /// No description provided for @schedRequestsTab.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get schedRequestsTab;

  /// No description provided for @schedAcceptedTab.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get schedAcceptedTab;

  /// No description provided for @schedSeedTime.
  ///
  /// In en, this message translates to:
  /// **'{day}, {time}'**
  String schedSeedTime(String day, String time);

  /// No description provided for @schedPickupTomorrowAt.
  ///
  /// In en, this message translates to:
  /// **'Pickup tomorrow at {time}'**
  String schedPickupTomorrowAt(String time);

  /// No description provided for @schedBackupNote.
  ///
  /// In en, this message translates to:
  /// **'Your {time} pickup was given to a backup driver.'**
  String schedBackupNote(String time);

  /// No description provided for @schedSampleReservation.
  ///
  /// In en, this message translates to:
  /// **'Sample reservation'**
  String get schedSampleReservation;

  /// No description provided for @schedReservationDetails.
  ///
  /// In en, this message translates to:
  /// **'Reservation details'**
  String get schedReservationDetails;

  /// No description provided for @schedIllustrativeRoute.
  ///
  /// In en, this message translates to:
  /// **'Illustrative route — sample data'**
  String get schedIllustrativeRoute;

  /// No description provided for @schedViewRoute.
  ///
  /// In en, this message translates to:
  /// **'View reservation route'**
  String get schedViewRoute;

  /// No description provided for @schedDemoAccepted.
  ///
  /// In en, this message translates to:
  /// **'Demo accepted'**
  String get schedDemoAccepted;

  /// No description provided for @schedAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get schedAvailable;

  /// No description provided for @schedBeforeThisRide.
  ///
  /// In en, this message translates to:
  /// **'Before this ride'**
  String get schedBeforeThisRide;

  /// No description provided for @schedBeReadyEarly.
  ///
  /// In en, this message translates to:
  /// **'Be ready early'**
  String get schedBeReadyEarly;

  /// No description provided for @schedGoOnlineMinBefore.
  ///
  /// In en, this message translates to:
  /// **'Go online {minutes} min before pickup so the app can guide you in time.'**
  String schedGoOnlineMinBefore(String minutes);

  /// No description provided for @schedTripsOnTheWay.
  ///
  /// In en, this message translates to:
  /// **'Trips on the way'**
  String get schedTripsOnTheWay;

  /// No description provided for @schedOnlyTripsToward.
  ///
  /// In en, this message translates to:
  /// **'Before pickup you only get trips that head toward it and leave time to get there.'**
  String get schedOnlyTripsToward;

  /// No description provided for @schedStillReceiveRides.
  ///
  /// In en, this message translates to:
  /// **'You can still receive suitable rides before the scheduled pickup.'**
  String get schedStillReceiveRides;

  /// No description provided for @schedPlansChanged.
  ///
  /// In en, this message translates to:
  /// **'Plans changed?'**
  String get schedPlansChanged;

  /// No description provided for @schedDriversNeverPay.
  ///
  /// In en, this message translates to:
  /// **'{line} Drivers never pay to cancel.'**
  String schedDriversNeverPay(String line);

  /// No description provided for @schedLocalPreviewCancel.
  ///
  /// In en, this message translates to:
  /// **'This is a local preview. Cancelling removes the sample reservation until the app restarts.'**
  String get schedLocalPreviewCancel;

  /// No description provided for @schedReservedForYou.
  ///
  /// In en, this message translates to:
  /// **'Reserved for you'**
  String get schedReservedForYou;

  /// No description provided for @schedKeepInAccepted.
  ///
  /// In en, this message translates to:
  /// **'We’ll keep this ride in your Accepted list. If you cancel, you’ll be asked for a reason before anything changes.'**
  String get schedKeepInAccepted;

  /// No description provided for @schedCancelReservation.
  ///
  /// In en, this message translates to:
  /// **'Cancel reservation'**
  String get schedCancelReservation;

  /// No description provided for @schedAcceptPrice.
  ///
  /// In en, this message translates to:
  /// **'Accept  •  {price}'**
  String schedAcceptPrice(String price);

  /// No description provided for @schedCancelThisReservation.
  ///
  /// In en, this message translates to:
  /// **'Cancel this reservation?'**
  String get schedCancelThisReservation;

  /// No description provided for @schedReasonDoesntCount.
  ///
  /// In en, this message translates to:
  /// **'This reason doesn’t count against you.'**
  String get schedReasonDoesntCount;

  /// No description provided for @schedRemovesSample.
  ///
  /// In en, this message translates to:
  /// **'This removes the sample reservation from this session. It does not cancel a real booking or change account access.'**
  String get schedRemovesSample;

  /// No description provided for @schedKeepReservation.
  ///
  /// In en, this message translates to:
  /// **'Keep reservation'**
  String get schedKeepReservation;

  /// No description provided for @schedFreeCancelHoursBefore.
  ///
  /// In en, this message translates to:
  /// **'Free cancel until {hours} h before pickup.'**
  String schedFreeCancelHoursBefore(String hours);

  /// No description provided for @schedLateCancelUnder.
  ///
  /// In en, this message translates to:
  /// **'Late cancel: under {hours} h to pickup.'**
  String schedLateCancelUnder(String hours);

  /// No description provided for @schedFreeCancelUntil.
  ///
  /// In en, this message translates to:
  /// **'Free cancel until {time}.'**
  String schedFreeCancelUntil(String time);

  /// No description provided for @schedRidesAreOff.
  ///
  /// In en, this message translates to:
  /// **'Scheduled rides are off'**
  String get schedRidesAreOff;

  /// No description provided for @schedRidesOffUntil.
  ///
  /// In en, this message translates to:
  /// **'Scheduled rides off until {date}'**
  String schedRidesOffUntil(String date);

  /// No description provided for @schedRidesPausedUntil.
  ///
  /// In en, this message translates to:
  /// **'Scheduled rides paused until {date}'**
  String schedRidesPausedUntil(String date);

  /// No description provided for @schedOffInYourArea.
  ///
  /// In en, this message translates to:
  /// **'Movera paused new scheduled rides in your area. Rides you already accepted still go ahead.'**
  String get schedOffInYourArea;

  /// No description provided for @schedTurnedOffByMovera.
  ///
  /// In en, this message translates to:
  /// **'Movera turned off Scheduled rides for your account. Contact support if you have questions.'**
  String get schedTurnedOffByMovera;

  /// No description provided for @schedLateCancelsInDays.
  ///
  /// In en, this message translates to:
  /// **'You had {count} late cancels in {days} days. Your accepted rides stay.'**
  String schedLateCancelsInDays(String count, String days);

  /// No description provided for @schedNeverPayLateCounts.
  ///
  /// In en, this message translates to:
  /// **'You never pay to cancel, but this late cancel counts.'**
  String get schedNeverPayLateCounts;

  /// No description provided for @schedNeverPayUnderHours.
  ///
  /// In en, this message translates to:
  /// **'You never pay to cancel. Under {hours} h to pickup a cancel is late and counts toward a pause.'**
  String schedNeverPayUnderHours(String hours);

  /// No description provided for @schedLateCancelPauses.
  ///
  /// In en, this message translates to:
  /// **'This is a late cancel ({count} in {days} days). Scheduled rides pause until {date}.'**
  String schedLateCancelPauses(String count, String days, String date);

  /// No description provided for @schedLateCancelCounts.
  ///
  /// In en, this message translates to:
  /// **'This is a late cancel and it counts. You never pay.'**
  String get schedLateCancelCounts;

  /// No description provided for @schedAcceptedBadge.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get schedAcceptedBadge;

  /// No description provided for @remTitle.
  ///
  /// In en, this message translates to:
  /// **'Important reminders ({count})'**
  String remTitle(Object count);

  /// No description provided for @remShow.
  ///
  /// In en, this message translates to:
  /// **'Show reminders'**
  String get remShow;

  /// No description provided for @remHide.
  ///
  /// In en, this message translates to:
  /// **'Hide reminders'**
  String get remHide;

  /// No description provided for @remBlocksOnlineLegend.
  ///
  /// In en, this message translates to:
  /// **'Red: you can\'t go online until it is fixed'**
  String get remBlocksOnlineLegend;

  /// No description provided for @remDocOfCar.
  ///
  /// In en, this message translates to:
  /// **'{document} · {car}'**
  String remDocOfCar(Object document, Object car);

  /// No description provided for @remDocumentNeeded.
  ///
  /// In en, this message translates to:
  /// **'{plural, select, yes{{document} are missing} other{{document} is missing}}'**
  String remDocumentNeeded(Object document, String plural);

  /// No description provided for @remDocumentRejected.
  ///
  /// In en, this message translates to:
  /// **'{plural, select, yes{{document} were rejected} other{{document} was rejected}}'**
  String remDocumentRejected(Object document, String plural);

  /// No description provided for @remDocumentExpired.
  ///
  /// In en, this message translates to:
  /// **'{plural, select, yes{{document} have expired} other{{document} has expired}}'**
  String remDocumentExpired(Object document, String plural);

  /// No description provided for @remDocumentExpiring.
  ///
  /// In en, this message translates to:
  /// **'{plural, select, yes{{document} expire {when}} other{{document} expires {when}}}'**
  String remDocumentExpiring(Object document, Object when, String plural);

  /// No description provided for @remDocumentInReview.
  ///
  /// In en, this message translates to:
  /// **'{document}: Movera is checking it'**
  String remDocumentInReview(Object document);

  /// No description provided for @remCantGoOnlineUntil.
  ///
  /// In en, this message translates to:
  /// **'You can\'t go online until Movera approves the new one.'**
  String get remCantGoOnlineUntil;

  /// No description provided for @remAccountNotActive.
  ///
  /// In en, this message translates to:
  /// **'Movera is checking your account'**
  String get remAccountNotActive;

  /// No description provided for @remAccountNotActiveDetail.
  ///
  /// In en, this message translates to:
  /// **'Everything is sent. You can go online when Movera activates your account.'**
  String get remAccountNotActiveDetail;

  /// No description provided for @remFleetNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Movera has not approved your fleet yet'**
  String get remFleetNotApproved;

  /// No description provided for @remFleetNoApprovedCar.
  ///
  /// In en, this message translates to:
  /// **'Your fleet has no approved car yet'**
  String get remFleetNoApprovedCar;

  /// No description provided for @remFleetNoApprovedCarOwner.
  ///
  /// In en, this message translates to:
  /// **'Add a car or finish its documents in My fleet. Drivers can go online once a car is approved.'**
  String get remFleetNoApprovedCarOwner;

  /// No description provided for @remFleetNoApprovedCarMember.
  ///
  /// In en, this message translates to:
  /// **'You can go online when your fleet owner has an approved car for you to choose.'**
  String get remFleetNoApprovedCarMember;

  /// No description provided for @remNoVehicle.
  ///
  /// In en, this message translates to:
  /// **'Choose a car from your fleet before you go online'**
  String get remNoVehicle;

  /// No description provided for @remUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get remUpload;

  /// No description provided for @remUploadNew.
  ///
  /// In en, this message translates to:
  /// **'Upload new'**
  String get remUploadNew;

  /// No description provided for @remOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get remOpen;

  /// No description provided for @remCantGoOnline.
  ///
  /// In en, this message translates to:
  /// **'You can\'t go online yet: {reason}'**
  String remCantGoOnline(Object reason);

  /// Contract v0.18.5 reminders.texts.no_fleet (G2-D5.6).
  ///
  /// In en, this message translates to:
  /// **'Join a fleet to drive – ask your fleet owner for the Movera code, his name and e-mail'**
  String get remNoFleet;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Join a fleet'**
  String get remActionJoinFleet;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Start my own company'**
  String get remActionStartCompany;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Choose a car from your fleet'**
  String get remNoVehicleNotActive;

  /// Contract v0.18.5 reminders.kinds.fleet_invitation (G2-D5.6).
  ///
  /// In en, this message translates to:
  /// **'{fleet} invited you'**
  String remFleetInvitation(String fleet);

  /// Contract v0.18.5 (G2-D5.6).
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get remActionAcceptInvitation;

  /// Contract v0.18.5 (G2-D5.6).
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get remActionDeclineInvitation;

  /// Contract v0.18.5 reminders.renewal (G2-D1).
  ///
  /// In en, this message translates to:
  /// **'Your new one is being checked'**
  String get remRenewalInReview;

  /// Contract v0.18.5 reminders.renewal (G2-D1).
  ///
  /// In en, this message translates to:
  /// **'Your new one was rejected'**
  String get remRenewalRejected;

  /// L-BOOKED-START-WHY: reservation_too_early on Start of a booked ride (words Fable 3).
  ///
  /// In en, this message translates to:
  /// **'It is too early to start this ride.'**
  String get schedStartTooEarly;

  /// L-BOOKED-START-WHY (words Fable 3): after schedStartTooEarly, the start time the server gave.
  ///
  /// In en, this message translates to:
  /// **'You can start from {time}.'**
  String schedStartFrom(String time);

  /// L-BOOKED-START-WHY: driver_on_trip on Start of a booked ride (words Fable 3).
  ///
  /// In en, this message translates to:
  /// **'Finish your current trip first.'**
  String get schedStartOnTrip;

  /// L-BOOKED-START-WHY: driver_not_available on Start of a booked ride (words Fable 3).
  ///
  /// In en, this message translates to:
  /// **'Go online to start the ride.'**
  String get schedStartOffline;

  /// L-BOOKED-IS-OFFER: reservation_in_dispatch on Accept of a booked ride (words Fable 3).
  ///
  /// In en, this message translates to:
  /// **'This ride is being sent to drivers now. It may come to you as an offer.'**
  String get schedTakeInDispatch;

  /// L-BOOKED-IS-OFFER: reservations_off on Accept of a booked ride (words Fable 3).
  ///
  /// In en, this message translates to:
  /// **'Booked rides are switched off in your area.'**
  String get schedTakeOff;

  /// Contract v0.18.17: the server refused a booked ride that clashes with one the driver holds.
  ///
  /// In en, this message translates to:
  /// **'This ride is too close to another booked ride you have.'**
  String get schedServerClash;

  /// No description provided for @schedKeepTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep it at the new time?'**
  String get schedKeepTitle;

  /// No description provided for @schedKeepBody.
  ///
  /// In en, this message translates to:
  /// **'The rider changed the {oldTime} ride to {newTime}.'**
  String schedKeepBody(String oldTime, String newTime);

  /// No description provided for @schedKeepYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, keep it'**
  String get schedKeepYes;

  /// No description provided for @schedKeepNo.
  ///
  /// In en, this message translates to:
  /// **'No, give it back'**
  String get schedKeepNo;

  /// No description provided for @schedHomeArea.
  ///
  /// In en, this message translates to:
  /// **'Set home area here'**
  String get schedHomeArea;

  /// No description provided for @schedHomeAreaSaved.
  ///
  /// In en, this message translates to:
  /// **'Home area saved. Booked rides near it can come to you.'**
  String get schedHomeAreaSaved;

  /// No description provided for @schedHomeAreaNoFix.
  ///
  /// In en, this message translates to:
  /// **'Turn on location first.'**
  String get schedHomeAreaNoFix;

  /// No description provided for @schedRideChanged.
  ///
  /// In en, this message translates to:
  /// **'This ride changed: pickup {time}, you get {price}. Check it and tap Accept again.'**
  String schedRideChanged(String time, String price);

  /// No description provided for @schedGiveBackFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t give the ride back. It is still yours. Try again.'**
  String get schedGiveBackFailed;

  /// No description provided for @schedKeptAt.
  ///
  /// In en, this message translates to:
  /// **'You kept the ride at {time}.'**
  String schedKeptAt(String time);

  /// No description provided for @schedGaveBack.
  ///
  /// In en, this message translates to:
  /// **'The ride went back to Booked rides.'**
  String get schedGaveBack;

  /// No description provided for @schedKeepNewPrice.
  ///
  /// In en, this message translates to:
  /// **'New price for you: {price}'**
  String schedKeepNewPrice(String price);

  /// No description provided for @schedLeaveIn.
  ///
  /// In en, this message translates to:
  /// **'Start in {minutes} min'**
  String schedLeaveIn(String minutes);

  /// No description provided for @schedLeaveNowTitle.
  ///
  /// In en, this message translates to:
  /// **'Start now towards the pickup'**
  String get schedLeaveNowTitle;

  /// No description provided for @schedLeaveArrive.
  ///
  /// In en, this message translates to:
  /// **'Arrive {early} min before {time}.'**
  String schedLeaveArrive(String early, String time);

  /// No description provided for @schedBookedBadge.
  ///
  /// In en, this message translates to:
  /// **'Booked ride · {time}'**
  String schedBookedBadge(String time);

  /// v0.18.32 leave-now popup with the rider's first name (contract bookedRideSeen.leaveNowName).
  ///
  /// In en, this message translates to:
  /// **'Time to drive to pickup · {name}'**
  String leaveNowTimeToDriveName(String name);

  /// G30 (contract v0.18.76 emailVerified, owner 2026-11-12): Home reminder email_not_verified, orange (due_soon); = contract reminders.texts.email_not_verified.
  ///
  /// In en, this message translates to:
  /// **'Your e-mail is not verified. Tap to verify it.'**
  String get remEmailNotVerified;

  /// G30 (contract v0.18.76 emailVerified, owner 2026-11-12) S2: Home reminder email_not_verified, red (blocks_online) "needed for approval"; = contract reminders.texts.email_not_verified_approval.
  ///
  /// In en, this message translates to:
  /// **'Your e-mail is not verified. It is needed for approval. Tap to verify it.'**
  String get remEmailNotVerifiedApproval;

  /// J11 (contract v0.18.84 debtModel.driverOwes.homeLine, owner Q-S5-1 + 2026-11-13 14:54): Home reminder owes_movera_over_limit, orange (due_soon), never blocks going online; also the Accept refusal driver_owes_movera; = contract reminders.texts.owes_movera_over_limit (debtModel.texts.owesMoveraLine).
  ///
  /// In en, this message translates to:
  /// **'You owe Movera {owed} (limit {limit}). You get no cash trips until you pay Movera.'**
  String remOwesMoveraOverLimit(String owed, String limit);

  /// Contract v0.18.159 fleet needs a car (owner 2026-11-24, mockup PROPOSAL-fleet-add-car-2026-11-24.html); texts approved by the owner.
  ///
  /// In en, this message translates to:
  /// **'Add your first car'**
  String get remFleetNoCar;

  /// Contract v0.18.159 fleet needs a car (owner 2026-11-24, mockup PROPOSAL-fleet-add-car-2026-11-24.html); texts approved by the owner.
  ///
  /// In en, this message translates to:
  /// **'Your fleet needs at least one car before Movera can approve it.'**
  String get remFleetNoCarDetail;

  /// Contract v0.18.159 fleet needs a car (owner 2026-11-24, mockup PROPOSAL-fleet-add-car-2026-11-24.html); texts approved by the owner.
  ///
  /// In en, this message translates to:
  /// **'We review it after your car and documents are in.'**
  String get remFleetNotApprovedDetail;

  /// Home reminder vehicle_photos_needed. Verbatim contract.json#driverOnboarding.reminders.texts.
  ///
  /// In en, this message translates to:
  /// **'Add 4 photos of your car'**
  String get remCarPhotos;

  /// Under it: the four photos the server asks for (vehicle_photo_front, _back, _side, _inside).
  ///
  /// In en, this message translates to:
  /// **'Front with plate, back with plate, side and inside.'**
  String get remCarPhotosWhich;

  /// After the four photos; not while the account waits for Movera.
  ///
  /// In en, this message translates to:
  /// **'You can\'t go online until Movera approves all 4.'**
  String get remCarPhotosBlocked;

  /// Home reminder vehicle_photos_needed when the server lists the photos still to do (DriverReminder.documentTypes) and not all four are missing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add 1 photo of your car} other{Add {count} photos of your car}}'**
  String remCarPhotosSome(int count);

  /// Under it: the photos still to do, remPhoto… with commas.
  ///
  /// In en, this message translates to:
  /// **'Still needed: {photos}.'**
  String remCarPhotosMissing(String photos);

  /// vehicle_photo_front, inside remCarPhotosMissing.
  ///
  /// In en, this message translates to:
  /// **'front with plate'**
  String get remPhotoFront;

  /// vehicle_photo_back, inside remCarPhotosMissing.
  ///
  /// In en, this message translates to:
  /// **'back with plate'**
  String get remPhotoBack;

  /// vehicle_photo_side, inside remCarPhotosMissing.
  ///
  /// In en, this message translates to:
  /// **'side'**
  String get remPhotoSide;

  /// vehicle_photo_inside, inside remCarPhotosMissing.
  ///
  /// In en, this message translates to:
  /// **'inside'**
  String get remPhotoInside;

  /// (W1-10) A booked ride whose pickup time has passed: the line under "Start now towards the pickup".
  ///
  /// In en, this message translates to:
  /// **'The pickup time was {time}.'**
  String schedPickupWas(String time);

  /// Ride completed (wdone7, order 12:39 UTC 24 Dec): the row title of the day the trip ended (server trip details endedAt).
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get rcDateLabel;

  /// Ride completed (wdone7): the row title of the time the trip ended (server trip details endedAt).
  ///
  /// In en, this message translates to:
  /// **'Ended at'**
  String get rcEndedAtLabel;

  /// Ride completed (wdone7): the row title of the trip's minutes (server trip details durationSeconds).
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get rcMinutesLabel;

  /// Ride completed (wdone7): the row title of the trip's distance (server trip details distanceMeters).
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get rcDistanceLabel;

  /// The ride sheet: where the driver drives
  ///
  /// In en, this message translates to:
  /// **'To {address}'**
  String rideSheetTo(String address);

  /// The ride sheet: stops left on the way
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No stops} one{1 stop} other{{count} stops}}'**
  String rideSheetStops(int count);

  /// The ride sheet: over the call and message buttons
  ///
  /// In en, this message translates to:
  /// **'Contact {name}'**
  String rideSheetContact(String name);

  /// The ride sheet: the red button before the rider is in the car
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get rideSheetCancel;

  /// The ride sheet: the red button with the rider in the car
  ///
  /// In en, this message translates to:
  /// **'End early'**
  String get rideSheetEndEarly;

  /// The ride sheet: at the drop-off, under the time
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get rideSheetArrived;

  /// Screen reader: a touch on the dark map
  ///
  /// In en, this message translates to:
  /// **'Lower the trip sheet'**
  String get rideSheetLower;

  /// After a short touch on Start trip
  ///
  /// In en, this message translates to:
  /// **'Hold to start trip'**
  String get rideHoldStart;

  /// After a short touch on Finish trip
  ///
  /// In en, this message translates to:
  /// **'Hold to finish trip'**
  String get rideHoldFinish;

  /// After a short touch on the button that leaves a stop
  ///
  /// In en, this message translates to:
  /// **'Hold to drive on'**
  String get rideHoldDriveOn;

  /// While the driver holds the button
  ///
  /// In en, this message translates to:
  /// **'Keep holding'**
  String get rideHoldKeep;

  /// The held button, once the trip has started
  ///
  /// In en, this message translates to:
  /// **'Trip started'**
  String get rideHoldStarted;

  /// The held button, once the trip is finished
  ///
  /// In en, this message translates to:
  /// **'Trip finished'**
  String get rideHoldFinished;

  /// The ride sheet: the driver turned the radar off
  ///
  /// In en, this message translates to:
  /// **'Radar is off'**
  String get rideRadarOff;

  /// Under "Radar is off"
  ///
  /// In en, this message translates to:
  /// **'No offers during this trip'**
  String get rideRadarOffNote;

  /// The ride sheet: the driver turned the radar on
  ///
  /// In en, this message translates to:
  /// **'Radar is on'**
  String get rideRadarOn;

  /// Under "Radar is on"
  ///
  /// In en, this message translates to:
  /// **'You get offers for the next trip'**
  String get rideRadarOnNote;

  /// Screen reader: the radar button of the ride sheet, a switch
  ///
  /// In en, this message translates to:
  /// **'Offers for the next trip'**
  String get rideRadarButton;

  /// The ride sheet: over the message card
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get rideMessage;

  /// The message card after the arrival at the pickup
  ///
  /// In en, this message translates to:
  /// **'Tell {name} you are here'**
  String rideMessageHere(String name);

  /// The message card, when there is no text that says that the driver is here
  ///
  /// In en, this message translates to:
  /// **'Write to {name}'**
  String rideMessageTo(String name);

  /// Under the title of the message card
  ///
  /// In en, this message translates to:
  /// **'One touch sends it'**
  String get rideMessageOneTouch;

  /// The message card: opens the chat
  ///
  /// In en, this message translates to:
  /// **'Write'**
  String get rideMessageWrite;

  /// The message card after an answer
  ///
  /// In en, this message translates to:
  /// **'Sent to {name}'**
  String rideMessageSentTo(String name);

  /// The message card: who wrote just now
  ///
  /// In en, this message translates to:
  /// **'{name} · now'**
  String rideMessageNow(String name);

  /// The message card: who wrote, and how many minutes ago
  ///
  /// In en, this message translates to:
  /// **'{name} · {minutes} min'**
  String rideMessageMinutes(String name, int minutes);

  /// Screen reader: the payment picture beside the distance
  ///
  /// In en, this message translates to:
  /// **'Paid in the app'**
  String get rideSheetPaidInApp;

  /// No description provided for @safetyToolkit.
  ///
  /// In en, this message translates to:
  /// **'Safety toolkit'**
  String get safetyToolkit;

  /// No description provided for @safetyAlertKeptOnPhoneDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo: alert kept on this phone only. No one at Movera was notified.'**
  String get safetyAlertKeptOnPhoneDemo;

  /// No description provided for @safetyAlertNotSentLive.
  ///
  /// In en, this message translates to:
  /// **'Not sent: Movera cannot receive ride-check alerts yet. In danger, call 112.'**
  String get safetyAlertNotSentLive;

  /// No description provided for @safety.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get safety;

  /// No description provided for @safetyContactEmergencyQ.
  ///
  /// In en, this message translates to:
  /// **'Contact emergency services?'**
  String get safetyContactEmergencyQ;

  /// No description provided for @safetyUse112Only.
  ///
  /// In en, this message translates to:
  /// **'Use 112 only when you or someone else needs immediate help.'**
  String get safetyUse112Only;

  /// No description provided for @safetySos.
  ///
  /// In en, this message translates to:
  /// **'SOS'**
  String get safetySos;

  /// No description provided for @safetySosHint.
  ///
  /// In en, this message translates to:
  /// **'Calls 112 and alerts Movera'**
  String get safetySosHint;

  /// No description provided for @safetySosQ.
  ///
  /// In en, this message translates to:
  /// **'Send SOS?'**
  String get safetySosQ;

  /// No description provided for @safetySosBody.
  ///
  /// In en, this message translates to:
  /// **'Movera\'s safety team is alerted with your position, and your phone opens 112.'**
  String get safetySosBody;

  /// No description provided for @safetySosSend.
  ///
  /// In en, this message translates to:
  /// **'Send SOS'**
  String get safetySosSend;

  /// No description provided for @safetySosSent.
  ///
  /// In en, this message translates to:
  /// **'SOS sent'**
  String get safetySosSent;

  /// No description provided for @safetySosSentNoDialer.
  ///
  /// In en, this message translates to:
  /// **'SOS sent. Could not open the dialer: dial 112 on your phone.'**
  String get safetySosSentNoDialer;

  /// No description provided for @safetySosNotSent.
  ///
  /// In en, this message translates to:
  /// **'SOS could not reach Movera. Call 112.'**
  String get safetySosNotSent;

  /// No description provided for @safetySosNoTrip.
  ///
  /// In en, this message translates to:
  /// **'SOS to Movera works during a trip. Call 112.'**
  String get safetySosNoTrip;

  /// No description provided for @safetyDialerOpened.
  ///
  /// In en, this message translates to:
  /// **'Emergency dialer opened — confirm the call on your device.'**
  String get safetyDialerOpened;

  /// No description provided for @safetyDialerAskedBrowser.
  ///
  /// In en, this message translates to:
  /// **'Your browser was asked to call 112. If no call starts, dial 112 on your phone.'**
  String get safetyDialerAskedBrowser;

  /// No description provided for @safetyAudioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio recording is unavailable in this demo.'**
  String get safetyAudioUnavailable;

  /// No description provided for @safetyTripSharingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Trip sharing is unavailable in this demo.'**
  String get safetyTripSharingUnavailable;

  /// No description provided for @safetyPreferences.
  ///
  /// In en, this message translates to:
  /// **'Safety preferences'**
  String get safetyPreferences;

  /// No description provided for @safetyRideCheckOnOthersPreview.
  ///
  /// In en, this message translates to:
  /// **'Ride check is on. The others are preview only.'**
  String get safetyRideCheckOnOthersPreview;

  /// No description provided for @safetyUnavailableWithoutVerification.
  ///
  /// In en, this message translates to:
  /// **'Unavailable without account verification'**
  String get safetyUnavailableWithoutVerification;

  /// No description provided for @safetyAutoTripSharing.
  ///
  /// In en, this message translates to:
  /// **'Automatic trip sharing'**
  String get safetyAutoTripSharing;

  /// No description provided for @safetyUnavailableWithoutSharing.
  ///
  /// In en, this message translates to:
  /// **'Unavailable without a sharing service'**
  String get safetyUnavailableWithoutSharing;

  /// No description provided for @safetyOnSetByMovera.
  ///
  /// In en, this message translates to:
  /// **'On · set by Movera for every trip'**
  String get safetyOnSetByMovera;

  /// No description provided for @safetyOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get safetyOn;

  /// No description provided for @safetyRideCheckExplained.
  ///
  /// In en, this message translates to:
  /// **'On for every trip. Asks \"Is everything OK?\" after a long stop, a drop-off far from the destination or a big detour.'**
  String get safetyRideCheckExplained;

  /// No description provided for @safetyTools.
  ///
  /// In en, this message translates to:
  /// **'Safety tools'**
  String get safetyTools;

  /// No description provided for @safetyQuickTools.
  ///
  /// In en, this message translates to:
  /// **'Quick tools designed to protect you during every ride.'**
  String get safetyQuickTools;

  /// No description provided for @safetyContact112.
  ///
  /// In en, this message translates to:
  /// **'Contact 112'**
  String get safetyContact112;

  /// No description provided for @safetyShareTripHint.
  ///
  /// In en, this message translates to:
  /// **'Show someone where you are'**
  String get safetyShareTripHint;

  /// No description provided for @safetyShareTrip.
  ///
  /// In en, this message translates to:
  /// **'Share trip'**
  String get safetyShareTrip;

  /// No description provided for @safetyRideCheckOnPreviewOnly.
  ///
  /// In en, this message translates to:
  /// **'Ride check on · the others are preview only'**
  String get safetyRideCheckOnPreviewOnly;

  /// No description provided for @rrMatchingTrip.
  ///
  /// In en, this message translates to:
  /// **'Matching trip'**
  String get rrMatchingTrip;

  /// No description provided for @rrConfirmingRealTime.
  ///
  /// In en, this message translates to:
  /// **'Confirming this request in real time…'**
  String get rrConfirmingRealTime;

  /// No description provided for @rrCouldNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Could not match trip. Try again.'**
  String get rrCouldNotMatch;

  /// No description provided for @rrConnectionInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Connection interrupted. You can retry this request.'**
  String get rrConnectionInterrupted;

  /// No description provided for @rrAssignedOpening.
  ///
  /// In en, this message translates to:
  /// **'You’re assigned to this request. Opening trip…'**
  String get rrAssignedOpening;

  /// No description provided for @rrAnotherMatchedFirst.
  ///
  /// In en, this message translates to:
  /// **'Another driver matched this trip first.'**
  String get rrAnotherMatchedFirst;

  /// No description provided for @rrNoLongerOnRadar.
  ///
  /// In en, this message translates to:
  /// **'This trip is no longer on Radar.'**
  String get rrNoLongerOnRadar;

  /// No description provided for @rrTripsTowardPickup.
  ///
  /// In en, this message translates to:
  /// **'Trips toward your {time} pickup'**
  String rrTripsTowardPickup(String time);

  /// No description provided for @rrLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get rrLive;

  /// No description provided for @rrFreshNew.
  ///
  /// In en, this message translates to:
  /// **'{count} new'**
  String rrFreshNew(int count);

  /// No description provided for @rrNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get rrNew;

  /// No description provided for @rrDestinationRoute.
  ///
  /// In en, this message translates to:
  /// **'Destination route'**
  String get rrDestinationRoute;

  /// No description provided for @rrTripsToward.
  ///
  /// In en, this message translates to:
  /// **'Destination: {place} · trips on your way are marked'**
  String rrTripsToward(String place);

  /// No description provided for @rrScanningNearby.
  ///
  /// In en, this message translates to:
  /// **'Scanning nearby'**
  String get rrScanningNearby;

  /// No description provided for @rrNewTripsAppear.
  ///
  /// In en, this message translates to:
  /// **'New trips will appear here when the radar finds requests around you.'**
  String get rrNewTripsAppear;

  /// Contract v0.18.5 safety.onlyDuringTrip (G14).
  ///
  /// In en, this message translates to:
  /// **'Call 112'**
  String get safetyCall112;

  /// No description provided for @safetyAudioComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Audio recording is coming soon.'**
  String get safetyAudioComingSoon;

  /// No description provided for @safetyTripSharingComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Trip sharing is coming soon.'**
  String get safetyTripSharingComingSoon;

  /// Contract v0.18.57 §79 emergencyNumbers.texts.callNumber.
  ///
  /// In en, this message translates to:
  /// **'Call {label} {number}'**
  String emergencyCallNumber(String label, String number);

  /// Contract v0.18.57 §79: label of the 112 fallback row.
  ///
  /// In en, this message translates to:
  /// **'Emergency number'**
  String get emergencyGeneralLabel;

  /// v0.18.101 §92 (BQ-V34): line under "SOS sent" when SosReceipt.contactsSms.status is queued or sent (contract texts.driver.sent).
  ///
  /// In en, this message translates to:
  /// **'Your emergency contacts got an SMS with your position.'**
  String get safetySosContactsSmsSent;

  /// v0.18.101 §92 (BQ-V34): line under "SOS sent" when contactsSms.status is not_connected (no SMS company yet; contract texts.driver.notConnected).
  ///
  /// In en, this message translates to:
  /// **'SMS to your emergency contacts is not connected yet.'**
  String get safetySosContactsSmsNotConnected;

  /// v0.18.101 §92 (BQ-V34): line under "SOS sent" when contactsSms.status is failed (contract texts.driver.failed).
  ///
  /// In en, this message translates to:
  /// **'The SMS to your emergency contacts could not be sent.'**
  String get safetySosContactsSmsFailed;

  /// v0.18.101 §92 (BQ-V34): emergency contacts screen when DriverAppConfig.sosContactsSms is on and connected (contract texts.driverContactsOn). Replaces "Trusted contacts stay on this device".
  ///
  /// In en, this message translates to:
  /// **'When you press SOS during a trip, they get an SMS with your position.'**
  String get emergencyContactsSosSmsOn;

  /// v0.18.101 §92 (BQ-V34): emergency contacts screen when DriverAppConfig.sosContactsSms is off or no SMS company is connected (contract texts.driverContactsOff).
  ///
  /// In en, this message translates to:
  /// **'SMS to emergency contacts on SOS is not on yet. Call them from this page.'**
  String get emergencyContactsSosSmsOff;

  /// Contract v0.18.175 (contract.json#pinPerZone.texts.driverTypeCodeFirst): the locked Start slide on the waiting sheet while the rider's PIN is not verified. WAITS FOR OWNER OK.
  ///
  /// In en, this message translates to:
  /// **'Enter the rider\'s code first'**
  String get pinTypeCodeFirst;

  /// Contract v0.18.175 (owner FINAL PIN UX 2026-11-29): tappable chip with a lock on the waiting sheet when the trip needs the rider's PIN. WAITS FOR OWNER OK.
  ///
  /// In en, this message translates to:
  /// **'PIN required'**
  String get pinRequiredChip;

  /// Safety preferences, PIN row, the zone asks for a PIN on every ride. Same words as contract.json#pinPerZone.texts.riderAreaNote (rider app pinAreaAlways).
  ///
  /// In en, this message translates to:
  /// **'This area always asks for a PIN.'**
  String get safetyPinAreaAlways;

  /// Safety preferences, PIN row, the zone does not ask for a PIN; a rider can (pinPerZone). PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Only when the rider asks for it'**
  String get safetyPinWhenRiderAsks;

  /// The Safety row on the ride while trip sharing is not built. Same words as the rider app's rideCardGetHelp. PROPOSED: shown to the owner before release.
  ///
  /// In en, this message translates to:
  /// **'Get help'**
  String get safetyToolkitGetHelp;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.title): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'Company details'**
  String get sellerTitle;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.whyNeeded): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'Your company is the seller of the rides. These details are used on the rider\'s invoice.'**
  String get sellerWhyNeeded;

  /// A 8 (contract.json#sellerDetails.texts.fromFleet): the Company details screen of a member of the fleet.
  ///
  /// In en, this message translates to:
  /// **'Your rides are sold by your fleet. These details come from your fleet.'**
  String get sellerFromFleet;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.address): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'Company address'**
  String get sellerAddress;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.vatRegistered): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'Is the company registered for VAT?'**
  String get sellerVatRegistered;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.yes): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get sellerYes;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.no): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get sellerNo;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.vatNumber): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'VAT number'**
  String get sellerVatNumber;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.askMovera): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'Contact Movera to change the company details.'**
  String get sellerAskMovera;

  /// v0.18.226 P1b (contract.json#sellerDetails.texts.vatRegisteredFrom): the fleet owner's Company details screen.
  ///
  /// In en, this message translates to:
  /// **'VAT registered from'**
  String get sellerVatRegisteredFrom;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): the small mark under the volume slider at 70%, the start value. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get soundRecommended;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): subtitle of Always play trip requests (owner Q6: app open). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Plays even when the phone is on silent, while the app is open.'**
  String get soundAlwaysPlaySubtitle;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): the row that shows the chosen voice and opens the list of 10 voices. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Trip voice'**
  String get soundVoiceRowTitle;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): switch: the turn voice plays 30% lower than the other voices. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Navigation 30% lower'**
  String get soundNavigationLower;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): subtitle of Navigation 30% lower. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'The turn voice is a little quieter.'**
  String get soundNavigationLowerSubtitle;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): switch: the voice says new request, rider cancelled, trip started and more. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Announce trip events'**
  String get soundTripEvents;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): subtitle of Announce trip events (owner Q4: the 8 events). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'New request, cancel, start, arrival and more.'**
  String get soundTripEventsSubtitle;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): switch: the voice says no internet, GPS lost, sound off, low battery. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Announce device issues'**
  String get soundDeviceIssues;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): subtitle of Announce device issues (owner Q5: the 4). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'No internet, no GPS, sound off, low battery.'**
  String get soundDeviceIssuesSubtitle;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): title of the page with the 10 voices. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Choose a voice'**
  String get soundChooseVoice;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): note under the 10 voices (owner Q2). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Made from your phone\'s own voice. Free.'**
  String get soundVoicesNote;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): screen reader name of the play button of one voice. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Play {voice}'**
  String soundPlayVoice(String voice);

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): subtitle of Flash for requests (owner Q8 final: soft white blink + torch). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'The screen blinks white and the phone light flashes when a request arrives.'**
  String get soundFlashSubtitle;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id clear, the start voice). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get voiceClear;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id calm). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get voiceCalm;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id warm). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Warm'**
  String get voiceWarm;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id fast). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get voiceFast;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id soft). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Soft'**
  String get voiceSoft;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id deep). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Deep'**
  String get voiceDeep;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id bright). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Bright'**
  String get voiceBright;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id slow). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get voiceSlow;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id low). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get voiceLow;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30): voice name (id strong). fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get voiceStrong;

  /// Sound & voice job, step 0 mockup (owner 2026-12-30 ~16:05): the low battery banner at the top of Home, first at 25 %, again at 15 %. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent}%, charge your phone'**
  String soundBatteryBanner(int percent);

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: the sample of Test voice and of each voice's play button. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Hello, this is your Movera trip voice.'**
  String get soundSaySample;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: a new request that rings. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'New trip request.'**
  String get soundSayNewRequest;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: rider cancelled. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'The rider cancelled the trip.'**
  String get soundSayRiderCancelled;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: rider on the way. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'The rider is on the way.'**
  String get soundSayRiderOnTheWay;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: waiting time started. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Waiting time has started.'**
  String get soundSayWaitingStarted;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: trip started. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Trip started.'**
  String get soundSayTripStarted;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: 1 minute to destination. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'One minute to the destination.'**
  String get soundSayOneMinute;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: arrived. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'You have arrived.'**
  String get soundSayArrived;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: trip event: route changed by the rider. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'The rider changed the route.'**
  String get soundSayRouteChanged;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: device issue: no internet. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'No internet connection.'**
  String get soundSayNoInternet;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: device issue: GPS lost. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'GPS signal lost.'**
  String get soundSayGpsLost;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: device issue: phone sound off or very low. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'The phone sound is off or very low. You may miss requests.'**
  String get soundSaySoundOff;

  /// Sound & voice job, logic (plan 5.6, owner Q4/Q5 2026-12-30): what the trip voice says: device issue: low battery, at 25 % then 15 %. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent} percent. Charge your phone.'**
  String soundSayBattery(int percent);

  /// Sound & voice job (owner V1 ~19:00 UTC 2026-12-30): under the Trip voice switch when the phone has no man's voice for the app language; the voice is then the phone's own, deeper. fr/sv: PROPOSAL for the owner's word check.
  ///
  /// In en, this message translates to:
  /// **'This phone has no man\'s voice for this language. To add one: Settings › Accessibility › Spoken Content › Voices (iPhone), or Settings › Text-to-speech (Android).'**
  String get soundNoManVoiceHint;

  /// Sound & voice job (owner V2 a ~19:15 UTC 2026-12-30): the distance as the trip voice SAYS it, the unit in full (the screen keeps "m"), e.g. "Turn right in 600 metres". fr approved by the owner; sv PROPOSAL.
  ///
  /// In en, this message translates to:
  /// **'{meters} metres'**
  String soundSayMeters(String meters);

  /// Sound & voice job (owner V2 a): a distance in kilometres as the trip voice says it (the screen keeps "km"). fr approved pattern; sv PROPOSAL.
  ///
  /// In en, this message translates to:
  /// **'{km} kilometres'**
  String soundSayKilometers(String km);

  /// Sound & voice job (owner V2 b ~19:15 UTC 2026-12-30): said before a rider message is read aloud, then the message. fr approved by the owner; sv PROPOSAL.
  ///
  /// In en, this message translates to:
  /// **'Message from the rider:'**
  String get soundSayMessageIntro;

  /// Banner under the online strip when the driver's last sent position nears the server's limit and the driver would soon be dropped from dispatch (stale standing fix, 2026-12-11).
  ///
  /// In en, this message translates to:
  /// **'Your position is old — open Movera'**
  String get staleFixBanner;

  /// Local notification title in the background when the driver's position is about to be dropped (stale standing fix).
  ///
  /// In en, this message translates to:
  /// **'Your position is old'**
  String get staleFixTitle;

  /// Local notification text in the background when the driver's position is about to be dropped (stale standing fix).
  ///
  /// In en, this message translates to:
  /// **'Open Movera so you keep getting trips.'**
  String get staleFixBody;

  /// Contract v0.18.108 (contract.json#autoArrive.stops.texts.driverStopPaused, job C9b): wait line at a middle stop while the server stopped the stop wait (stops[i].away); leave = terms.leaveMeters, arrive = terms.autoArriveMeters.
  ///
  /// In en, this message translates to:
  /// **'Waiting paused: you are more than {leave} m from the stop. Drive back within {arrive} m to continue.'**
  String waitingPausedAtStop(int leave, int arrive);

  /// Contract v0.18.108 (contract.json#autoArrive.stops.texts.driverStopBack, job C9b): button under the paused note at a middle stop (stops[i].away); the server counts the tap only within terms.leaveMeters.
  ///
  /// In en, this message translates to:
  /// **'I\'m back at the stop'**
  String get waitingBackAtStop;

  /// Contract v0.18.108 (contract.json#autoArrive.stops.texts.notAtStop, job C9b): the server refused the stop tap or the back tap with 409 not_at_stop.
  ///
  /// In en, this message translates to:
  /// **'You are not at the stop yet.'**
  String get liveTripNotAtStop;

  /// Owner 2026-11-21 14:40: short notice (5 s, goes by itself, no tap) when the server's trip price (TripProjection.fare) changes after the accept: before pickup, during the trip, or by waiting. Shows ONLY the new price; amount = the server's new fare, formatted.
  ///
  /// In en, this message translates to:
  /// **'New price: {amount}'**
  String tripNewPrice(String amount);

  /// No description provided for @call112.
  ///
  /// In en, this message translates to:
  /// **'Call 112'**
  String get call112;

  /// No description provided for @call112OnYourPhone.
  ///
  /// In en, this message translates to:
  /// **'Call 112 on your phone'**
  String get call112OnYourPhone;

  /// No description provided for @call112IfYouNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'\nCall 112 if you need help now.'**
  String get call112IfYouNeedHelp;

  /// No description provided for @call112Now.
  ///
  /// In en, this message translates to:
  /// **'Call 112 now'**
  String get call112Now;

  /// No description provided for @callRider.
  ///
  /// In en, this message translates to:
  /// **'Call rider'**
  String get callRider;

  /// No description provided for @supportApp.
  ///
  /// In en, this message translates to:
  /// **'SUPPORT & APP'**
  String get supportApp;

  /// No description provided for @support.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get support;

  /// No description provided for @callName.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String callName(Object name);

  /// No description provided for @supportCatTripRider.
  ///
  /// In en, this message translates to:
  /// **'Trip & rider'**
  String get supportCatTripRider;

  /// No description provided for @supportCatWallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet & payments'**
  String get supportCatWallet;

  /// No description provided for @supportCatAccount.
  ///
  /// In en, this message translates to:
  /// **'Account & documents'**
  String get supportCatAccount;

  /// No description provided for @supportCatTechnical.
  ///
  /// In en, this message translates to:
  /// **'Technical issue'**
  String get supportCatTechnical;

  /// No description provided for @supportLocalDraftBadge.
  ///
  /// In en, this message translates to:
  /// **'LOCAL DRAFT'**
  String get supportLocalDraftBadge;

  /// No description provided for @supportCouldNotRecover.
  ///
  /// In en, this message translates to:
  /// **'Could not recover local support. Retry.'**
  String get supportCouldNotRecover;

  /// No description provided for @supportCouldNotSaveConversation.
  ///
  /// In en, this message translates to:
  /// **'Could not save local conversation. Retry.'**
  String get supportCouldNotSaveConversation;

  /// No description provided for @supportCouldNotLoadDraft.
  ///
  /// In en, this message translates to:
  /// **'Could not load the local draft.'**
  String get supportCouldNotLoadDraft;

  /// No description provided for @supportCouldNotSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Could not save local draft.'**
  String get supportCouldNotSaveDraft;

  /// No description provided for @supportLocalTicketDraft.
  ///
  /// In en, this message translates to:
  /// **'Local ticket draft'**
  String get supportLocalTicketDraft;

  /// No description provided for @supportCouldNotSaveTicket.
  ///
  /// In en, this message translates to:
  /// **'Could not save local ticket. Retry.'**
  String get supportCouldNotSaveTicket;

  /// No description provided for @supportSavingDraft.
  ///
  /// In en, this message translates to:
  /// **'Saving local draft…'**
  String get supportSavingDraft;

  /// No description provided for @supportSaveDraftDemo.
  ///
  /// In en, this message translates to:
  /// **'Save draft in demo'**
  String get supportSaveDraftDemo;

  /// No description provided for @supportTicketSavedDraftNotCleared.
  ///
  /// In en, this message translates to:
  /// **'Ticket saved locally, but the composer draft could not be cleared.'**
  String get supportTicketSavedDraftNotCleared;

  /// No description provided for @supportDemo.
  ///
  /// In en, this message translates to:
  /// **'Support demo'**
  String get supportDemo;

  /// No description provided for @supportDraftLocalTicket.
  ///
  /// In en, this message translates to:
  /// **'Draft local ticket'**
  String get supportDraftLocalTicket;

  /// No description provided for @supportLocalPreview.
  ///
  /// In en, this message translates to:
  /// **'Local support preview'**
  String get supportLocalPreview;

  /// No description provided for @supportLocalDraftsNoService.
  ///
  /// In en, this message translates to:
  /// **'Local drafts on this device — no support service.'**
  String get supportLocalDraftsNoService;

  /// No description provided for @supportCouldNotLoadRetry.
  ///
  /// In en, this message translates to:
  /// **'Could not load local support — Retry'**
  String get supportCouldNotLoadRetry;

  /// No description provided for @supportRecoverPreserve.
  ///
  /// In en, this message translates to:
  /// **'Recover local support (preserve unreadable data)'**
  String get supportRecoverPreserve;

  /// No description provided for @supportYourConversations.
  ///
  /// In en, this message translates to:
  /// **'Your conversations'**
  String get supportYourConversations;

  /// No description provided for @supportLocalDraftSubject.
  ///
  /// In en, this message translates to:
  /// **'Local draft: {subject}'**
  String supportLocalDraftSubject(String subject);

  /// No description provided for @supportWriteLocalDraft.
  ///
  /// In en, this message translates to:
  /// **'Write a local draft'**
  String get supportWriteLocalDraft;

  /// No description provided for @supportSaveLocalReply.
  ///
  /// In en, this message translates to:
  /// **'Save local reply'**
  String get supportSaveLocalReply;

  /// No description provided for @chatClosedAfterTrip.
  ///
  /// In en, this message translates to:
  /// **'The chat is closed after the trip'**
  String get chatClosedAfterTrip;

  /// No description provided for @chatLocalDemo.
  ///
  /// In en, this message translates to:
  /// **'Local demo chat · messages are not sent to the rider.'**
  String get chatLocalDemo;

  /// No description provided for @chatSendMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Send message…'**
  String get chatSendMessageHint;

  /// No description provided for @chatSaveLocally.
  ///
  /// In en, this message translates to:
  /// **'Save message locally'**
  String get chatSaveLocally;

  /// No description provided for @chatLocalNotSent.
  ///
  /// In en, this message translates to:
  /// **'Local preview · not sent'**
  String get chatLocalNotSent;

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get chatSend;

  /// No description provided for @chatSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get chatSending;

  /// No description provided for @chatNotSentTapToRetry.
  ///
  /// In en, this message translates to:
  /// **'Not sent · Tap to retry'**
  String get chatNotSentTapToRetry;

  /// No description provided for @chatSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Movera could not send your message. Try again.'**
  String get chatSendFailed;

  /// No description provided for @chatHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Earlier messages could not be loaded.'**
  String get chatHistoryFailed;

  /// No description provided for @chatNewMessages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new message from the rider} other{{count} new messages from the rider}}'**
  String chatNewMessages(int count);

  /// No description provided for @noticeNewScheduledRide.
  ///
  /// In en, this message translates to:
  /// **'New scheduled ride'**
  String get noticeNewScheduledRide;

  /// No description provided for @noticeScheduledBody.
  ///
  /// In en, this message translates to:
  /// **'{day} {time} · {fare} · Tap to view'**
  String noticeScheduledBody(String day, String time, String fare);

  /// No description provided for @noticeSecondsToAccept.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s to accept'**
  String noticeSecondsToAccept(int seconds);

  /// No description provided for @noticeHighDemandIn.
  ///
  /// In en, this message translates to:
  /// **'High demand in {area}'**
  String noticeHighDemandIn(String area);

  /// No description provided for @noticeGoOnlineNow.
  ///
  /// In en, this message translates to:
  /// **'Go online now'**
  String get noticeGoOnlineNow;

  /// No description provided for @noticeDocExpires.
  ///
  /// In en, this message translates to:
  /// **'{title} expires {when}'**
  String noticeDocExpires(String title, String when);

  /// No description provided for @noticeUploadNewKeepDriving.
  ///
  /// In en, this message translates to:
  /// **'Upload a new one so you can keep driving.'**
  String get noticeUploadNewKeepDriving;

  /// No description provided for @noticeDocApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'{title} approved. You can go online.'**
  String noticeDocApprovedBody(String title);

  /// No description provided for @noticeCanGoOnlineAgain.
  ///
  /// In en, this message translates to:
  /// **'You can go online again.'**
  String get noticeCanGoOnlineAgain;

  /// No description provided for @noticeTooManyLateCancels.
  ///
  /// In en, this message translates to:
  /// **'Too many late cancels. Back on {date}.'**
  String noticeTooManyLateCancels(String date);

  /// No description provided for @noticeBonusProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Bonus progress'**
  String get noticeBonusProgressTitle;

  /// No description provided for @noticeBonusProgressBody.
  ///
  /// In en, this message translates to:
  /// **'{done} of {goal} trips this week. {left} more for {amount}.'**
  String noticeBonusProgressBody(
    String done,
    String goal,
    String left,
    String amount,
  );

  /// No description provided for @noticePayoutSentTitle.
  ///
  /// In en, this message translates to:
  /// **'Payout sent'**
  String get noticePayoutSentTitle;

  /// No description provided for @noticePayoutSentBody.
  ///
  /// In en, this message translates to:
  /// **'{amount} is on its way to your bank.'**
  String noticePayoutSentBody(String amount);

  /// No description provided for @supportTicketMovera.
  ///
  /// In en, this message translates to:
  /// **'Movera support'**
  String get supportTicketMovera;

  /// No description provided for @supportSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send. Try again.'**
  String get supportSendFailed;

  /// No description provided for @supportWriteToMovera.
  ///
  /// In en, this message translates to:
  /// **'Write to Movera'**
  String get supportWriteToMovera;

  /// Driver new design (wmenu5, Q101): the support card's title in the main menu and on Support.
  ///
  /// In en, this message translates to:
  /// **'Chat with Movera Support'**
  String get supportChatTitle;

  /// Driver new design (wmenu5, Q101): the support card's link in the main menu; it opens Support as before.
  ///
  /// In en, this message translates to:
  /// **'Start chat'**
  String get supportStartChat;

  /// No description provided for @supportNoTicketsYet.
  ///
  /// In en, this message translates to:
  /// **'No messages to Movera yet.'**
  String get supportNoTicketsYet;

  /// No description provided for @contentUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update the app'**
  String get contentUpdateTitle;

  /// No description provided for @contentUpdateBody.
  ///
  /// In en, this message translates to:
  /// **'This version of Movera Driver can no longer be used. Update it to keep driving.'**
  String get contentUpdateBody;

  /// No description provided for @contentUpdateStore.
  ///
  /// In en, this message translates to:
  /// **'Open the store'**
  String get contentUpdateStore;

  /// No description provided for @contentUpdateStoreFailed.
  ///
  /// In en, this message translates to:
  /// **'The store could not be opened.'**
  String get contentUpdateStoreFailed;

  /// No description provided for @contentUpdateRecommended.
  ///
  /// In en, this message translates to:
  /// **'A new version of the app is ready.'**
  String get contentUpdateRecommended;

  /// No description provided for @contentUpdateAfterTrip.
  ///
  /// In en, this message translates to:
  /// **'Update the app after this trip.'**
  String get contentUpdateAfterTrip;

  /// No description provided for @contentTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'New terms'**
  String get contentTermsTitle;

  /// No description provided for @contentTermsAccept.
  ///
  /// In en, this message translates to:
  /// **'I accept'**
  String get contentTermsAccept;

  /// No description provided for @contentTermsFailed.
  ///
  /// In en, this message translates to:
  /// **'Not saved. Check the connection and try again.'**
  String get contentTermsFailed;

  /// No description provided for @contentTermsBlockOnline.
  ///
  /// In en, this message translates to:
  /// **'Accept the new terms to go online.'**
  String get contentTermsBlockOnline;

  /// Demo notification: an evening event.
  ///
  /// In en, this message translates to:
  /// **'Stockholm evening demand'**
  String get noticeDemoEventTitle;

  /// Demo notification: the event's line.
  ///
  /// In en, this message translates to:
  /// **'18:00–22:30 · Central Stockholm. Be online before the main departure window.'**
  String get noticeDemoEventBody;

  /// Demo notification: the island text of the event.
  ///
  /// In en, this message translates to:
  /// **'Event tonight · City'**
  String get noticeDemoEventIsland;

  /// No description provided for @guideExampleLabel.
  ///
  /// In en, this message translates to:
  /// **'Example drawn by Movera'**
  String get guideExampleLabel;

  /// No description provided for @guideMustBeVisible.
  ///
  /// In en, this message translates to:
  /// **'Make sure this is visible'**
  String get guideMustBeVisible;

  /// No description provided for @guideTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tips for a good photo'**
  String get guideTipsTitle;

  /// No description provided for @guideUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get guideUpload;

  /// No description provided for @guidePickTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get guidePickTakePhoto;

  /// No description provided for @guidePickLibrary.
  ///
  /// In en, this message translates to:
  /// **'Photo library'**
  String get guidePickLibrary;

  /// No description provided for @guidePickFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get guidePickFile;

  /// No description provided for @guideCameraBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Movera can\'t use your camera'**
  String get guideCameraBlockedTitle;

  /// No description provided for @guideCameraBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Camera access is off for Movera. Turn it on in Settings, or choose a file you already have.'**
  String get guideCameraBlockedBody;

  /// No description provided for @guideOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get guideOpenSettings;

  /// No description provided for @guideUploadingSlow.
  ///
  /// In en, this message translates to:
  /// **'Uploading… this can take up to a minute.'**
  String get guideUploadingSlow;

  /// No description provided for @guideKeptPhoto.
  ///
  /// In en, this message translates to:
  /// **'The upload did not finish. Your photo is kept, so you can try again.'**
  String get guideKeptPhoto;

  /// No description provided for @guideTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get guideTryAgain;

  /// No description provided for @guideChooseAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another'**
  String get guideChooseAnother;

  /// No description provided for @guideExpiryNote.
  ///
  /// In en, this message translates to:
  /// **'This document has an end date. Movera types it when approving, and reminds you {days} days before.'**
  String guideExpiryNote(Object days);

  /// No description provided for @guideCurrentStatus.
  ///
  /// In en, this message translates to:
  /// **'Now: {status}'**
  String guideCurrentStatus(Object status);

  /// No description provided for @guideExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String guideExpiresOn(Object date);

  /// No description provided for @guideSelectedFile.
  ///
  /// In en, this message translates to:
  /// **'Selected: {name}'**
  String guideSelectedFile(Object name);

  /// No description provided for @guideLicenceBothSides.
  ///
  /// In en, this message translates to:
  /// **'Front and back of the licence'**
  String get guideLicenceBothSides;

  /// No description provided for @guideNameAndPhoto.
  ///
  /// In en, this message translates to:
  /// **'Your name and photo'**
  String get guideNameAndPhoto;

  /// No description provided for @guideValidUntil.
  ///
  /// In en, this message translates to:
  /// **'The valid-until date'**
  String get guideValidUntil;

  /// No description provided for @guideLicenceCategoryB.
  ///
  /// In en, this message translates to:
  /// **'Category B'**
  String get guideLicenceCategoryB;

  /// No description provided for @guideLicenceCategoryB3Years.
  ///
  /// In en, this message translates to:
  /// **'Category B, held for at least 3 years'**
  String get guideLicenceCategoryB3Years;

  /// No description provided for @guideIdWholeCard.
  ///
  /// In en, this message translates to:
  /// **'The whole card or the passport photo page'**
  String get guideIdWholeCard;

  /// No description provided for @guidePhotoFaceFront.
  ///
  /// In en, this message translates to:
  /// **'Your face from the front, eyes open'**
  String get guidePhotoFaceFront;

  /// No description provided for @guidePhotoPlainBackground.
  ///
  /// In en, this message translates to:
  /// **'A plain, light background'**
  String get guidePhotoPlainBackground;

  /// No description provided for @guidePhotoNoSunglasses.
  ///
  /// In en, this message translates to:
  /// **'No sunglasses, cap or other people'**
  String get guidePhotoNoSunglasses;

  /// No description provided for @guideCardBothSides.
  ///
  /// In en, this message translates to:
  /// **'Front and back of the card'**
  String get guideCardBothSides;

  /// No description provided for @guideCardNumber.
  ///
  /// In en, this message translates to:
  /// **'The card number'**
  String get guideCardNumber;

  /// No description provided for @guideSeRegistrationBolagsverket.
  ///
  /// In en, this message translates to:
  /// **'The registration certificate from Bolagsverket'**
  String get guideSeRegistrationBolagsverket;

  /// No description provided for @guideKbisRecent.
  ///
  /// In en, this message translates to:
  /// **'Kbis or SIRENE notice, less than 3 months old'**
  String get guideKbisRecent;

  /// No description provided for @guideCompanyNameAndNumber.
  ///
  /// In en, this message translates to:
  /// **'The company name and number'**
  String get guideCompanyNameAndNumber;

  /// No description provided for @guideAllPages.
  ///
  /// In en, this message translates to:
  /// **'Every page'**
  String get guideAllPages;

  /// No description provided for @guideSeTrafficPermit.
  ///
  /// In en, this message translates to:
  /// **'The taxi traffic permit from Transportstyrelsen'**
  String get guideSeTrafficPermit;

  /// No description provided for @guideSeFTax.
  ///
  /// In en, this message translates to:
  /// **'The F-skatt certificate from Skatteverket'**
  String get guideSeFTax;

  /// No description provided for @guideFrRib.
  ///
  /// In en, this message translates to:
  /// **'The company RIB with IBAN and BIC'**
  String get guideFrRib;

  /// No description provided for @guideSeBankAccount.
  ///
  /// In en, this message translates to:
  /// **'The account certificate with clearing and account number'**
  String get guideSeBankAccount;

  /// No description provided for @guideAccountHolderName.
  ///
  /// In en, this message translates to:
  /// **'The account holder\'s name'**
  String get guideAccountHolderName;

  /// No description provided for @guideFrVtcRegister.
  ///
  /// In en, this message translates to:
  /// **'The certificate of the VTC operators register'**
  String get guideFrVtcRegister;

  /// No description provided for @guideFrRcPro.
  ///
  /// In en, this message translates to:
  /// **'The RC Pro certificate for passenger transport'**
  String get guideFrRcPro;

  /// No description provided for @guideFrUrssafRecent.
  ///
  /// In en, this message translates to:
  /// **'The URSSAF certificate, less than 6 months old'**
  String get guideFrUrssafRecent;

  /// No description provided for @guideFrCarteGrise.
  ///
  /// In en, this message translates to:
  /// **'The carte grise, front side'**
  String get guideFrCarteGrise;

  /// No description provided for @guideSeRegistrationFront.
  ///
  /// In en, this message translates to:
  /// **'The registration certificate, part 1'**
  String get guideSeRegistrationFront;

  /// No description provided for @guidePlateVisible.
  ///
  /// In en, this message translates to:
  /// **'The plate number'**
  String get guidePlateVisible;

  /// No description provided for @guideOwnerName.
  ///
  /// In en, this message translates to:
  /// **'The owner\'s name'**
  String get guideOwnerName;

  /// No description provided for @guideFrPassengerInsurance.
  ///
  /// In en, this message translates to:
  /// **'The passenger transport insurance certificate'**
  String get guideFrPassengerInsurance;

  /// No description provided for @guideSeInsuranceLetter.
  ///
  /// In en, this message translates to:
  /// **'The insurance letter for taxi traffic'**
  String get guideSeInsuranceLetter;

  /// No description provided for @guideFrStickerOnCar.
  ///
  /// In en, this message translates to:
  /// **'The VTC sticker on the windscreen'**
  String get guideFrStickerOnCar;

  /// No description provided for @guideCarFront.
  ///
  /// In en, this message translates to:
  /// **'The whole front of the car'**
  String get guideCarFront;

  /// No description provided for @guideCarBack.
  ///
  /// In en, this message translates to:
  /// **'The whole back of the car'**
  String get guideCarBack;

  /// No description provided for @guideCarSide.
  ///
  /// In en, this message translates to:
  /// **'The whole side of the car, wheels included'**
  String get guideCarSide;

  /// No description provided for @guideCarInside.
  ///
  /// In en, this message translates to:
  /// **'The seats from the back door, clean'**
  String get guideCarInside;

  /// No description provided for @guidePlateReadable.
  ///
  /// In en, this message translates to:
  /// **'The plate can be read'**
  String get guidePlateReadable;

  /// No description provided for @guideWholeDocument.
  ///
  /// In en, this message translates to:
  /// **'The whole document, every corner'**
  String get guideWholeDocument;

  /// No description provided for @guideNameAndPhotoIfAny.
  ///
  /// In en, this message translates to:
  /// **'Your name (and photo, if it has one)'**
  String get guideNameAndPhotoIfAny;

  /// No description provided for @chatSupportSender.
  ///
  /// In en, this message translates to:
  /// **'Movera'**
  String get chatSupportSender;

  /// No description provided for @chatNewMessagesAny.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new message} other{{count} new messages}}'**
  String chatNewMessagesAny(int count);

  /// No description provided for @supportTopicRideDispute.
  ///
  /// In en, this message translates to:
  /// **'Problem with a ride'**
  String get supportTopicRideDispute;

  /// No description provided for @supportTopicHelp.
  ///
  /// In en, this message translates to:
  /// **'Help with the app'**
  String get supportTopicHelp;

  /// No description provided for @supportTopicLostItem.
  ///
  /// In en, this message translates to:
  /// **'Lost item'**
  String get supportTopicLostItem;

  /// No description provided for @supportTopicPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment or pay'**
  String get supportTopicPayment;

  /// No description provided for @supportTopicAccount.
  ///
  /// In en, this message translates to:
  /// **'Account and documents'**
  String get supportTopicAccount;

  /// No description provided for @supportTopicSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get supportTopicSafety;

  /// No description provided for @supportTopicOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get supportTopicOther;

  /// Job 19: the chosen support topic was switched off (400 topic_off); what the driver wrote stays in the form.
  ///
  /// In en, this message translates to:
  /// **'This topic is closed. Please choose another one. Your message is still here.'**
  String get supportTopicClosed;

  /// No description provided for @supportMovera.
  ///
  /// In en, this message translates to:
  /// **'Movera Support'**
  String get supportMovera;

  /// No description provided for @supportAgentLine.
  ///
  /// In en, this message translates to:
  /// **'{name} · Movera Support'**
  String supportAgentLine(String name);

  /// No description provided for @supportReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get supportReplyHint;

  /// No description provided for @supportReplySend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get supportReplySend;

  /// No description provided for @supportTicketClosedNote.
  ///
  /// In en, this message translates to:
  /// **'This conversation is solved. Open a new ticket if you need more help.'**
  String get supportTicketClosedNote;

  /// Job 14 (L-SUPPORT-RATING-DRIVER): end of a solved ticket; names the real button (supportWriteToMovera) instead of a "new ticket" button that does not exist.
  ///
  /// In en, this message translates to:
  /// **'This conversation is closed. For more help, tap \"{button}\" on the Support page.'**
  String supportTicketClosedWhere(String button);

  /// No description provided for @supportReplyFailed.
  ///
  /// In en, this message translates to:
  /// **'The message was not sent. Try again.'**
  String get supportReplyFailed;

  /// Support page: the status of a finished ticket, the rider app's word (owner 2026-12-22).
  ///
  /// In en, this message translates to:
  /// **'Solved'**
  String get supportStatusSolved;

  /// No description provided for @supportNewTicket.
  ///
  /// In en, this message translates to:
  /// **'New ticket'**
  String get supportNewTicket;

  /// No description provided for @supportCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Leave a comment (optional)'**
  String get supportCommentHint;

  /// No description provided for @supportCommentSend.
  ///
  /// In en, this message translates to:
  /// **'Send comment'**
  String get supportCommentSend;

  /// No description provided for @supportCommentThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your comment.'**
  String get supportCommentThanks;

  /// Job 19 (contract v0.18.231): above the five stars of a finished support conversation.
  ///
  /// In en, this message translates to:
  /// **'How was our support?'**
  String get supportRatingTitle;

  /// Job 19: after the stars of a finished support conversation were sent.
  ///
  /// In en, this message translates to:
  /// **'Thank you for your rating.'**
  String get supportRatingThanks;

  /// Job A7 (contract v0.18.91 finish.refund.driverNotice): bell title when a refund was taken from the driver and the row has no text.
  ///
  /// In en, this message translates to:
  /// **'Deduction from your payout'**
  String get noticeRefundTakenTitle;

  /// Job A7: bell body fallback for driver_refund_taken.
  ///
  /// In en, this message translates to:
  /// **'Money was taken from your next payout because the rider got money back for a trip.'**
  String get noticeRefundTakenBody;

  /// (Q103, ANSWERS 03:30) Driver new design P2, support trip picker (wtrip5, calendar wtrip3). the page title.
  ///
  /// In en, this message translates to:
  /// **'Choose trip'**
  String get tripPickerTitle;

  /// (Q103, ANSWERS 03:30) Driver new design P2, support trip picker (wtrip5, calendar wtrip3). the button on each trip row.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get tripPickerChoose;

  /// (Q103, ANSWERS 03:30) Driver new design P2, support trip picker (wtrip5, calendar wtrip3). calendar mode.
  ///
  /// In en, this message translates to:
  /// **'One day'**
  String get tripPickerOneDay;

  /// (Q103, ANSWERS 03:30) Driver new design P2, support trip picker (wtrip5, calendar wtrip3). calendar mode.
  ///
  /// In en, this message translates to:
  /// **'Several days'**
  String get tripPickerSeveralDays;

  /// (Q103, ANSWERS 03:30) Driver new design P2, support trip picker (wtrip5, calendar wtrip3). calendar mode.
  ///
  /// In en, this message translates to:
  /// **'Whole week'**
  String get tripPickerWholeWeek;

  /// (Q103, ANSWERS 03:30) Driver new design P2, support trip picker (wtrip5, calendar wtrip3). the calendar's button.
  ///
  /// In en, this message translates to:
  /// **'Show {count, plural, =1{1 trip} other{{count} trips}}'**
  String tripPickerShow(int count);

  /// (Q103, ANSWERS 03:30) Driver new design P2, support trip picker (wtrip5, calendar wtrip3). the chosen days and how many trips they hold.
  ///
  /// In en, this message translates to:
  /// **'{range} · {count, plural, =1{1 trip} other{{count} trips}}'**
  String tripPickerRange(String range, int count);

  /// (driver-support-2) Trip picker filter: only trips that were completed.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get tripPickerFinished;

  /// (driver-support-2) Trip picker filter: only trips that were cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get tripPickerCancelled;

  /// (driver-support-2) Trip picker: no trip for the chosen days and filter.
  ///
  /// In en, this message translates to:
  /// **'No trips here.'**
  String get tripPickerNone;

  /// (driver-support-2) wnot2: Notifications, a support conversation whose last words are the driver's own.
  ///
  /// In en, this message translates to:
  /// **'You: {text}'**
  String notifYouWrote(String text);

  /// (driver-support-2) wnot2: Notifications, a support conversation whose last words are support's.
  ///
  /// In en, this message translates to:
  /// **'Movera Support: {text}'**
  String notifSupportWrote(String text);

  /// (driver-support-2) Choose trip, topic Safety: the quiet line under the list (a trip that is going on is not in it).
  ///
  /// In en, this message translates to:
  /// **'Write without a trip'**
  String get supportWriteWithoutTrip;

  /// (driver-support-2) Support, 404 trip_not_found and the message could not be sent without the trip either.
  ///
  /// In en, this message translates to:
  /// **'This trip is no longer yours. Your message goes to Movera without it. Try again.'**
  String get supportTripNotYours;

  /// Owner 2026-12-25 (driver-support-3.mp4). Write to Movera: Movera's first bubble; the choices stand under it. The rider app's words.
  ///
  /// In en, this message translates to:
  /// **'Hi, welcome to Movera support.\nWhat is it about?'**
  String get supportWelcome;

  /// Owner 2026-12-25 (driver-support-3.mp4). Write to Movera: Movera's bubble after his choice. The rider app's words.
  ///
  /// In en, this message translates to:
  /// **'Thank you. Tell us what happened and we will help you.'**
  String get supportTellUs;

  /// PROPOSAL, waits for the owner (support AI, contract 0.18.323): the answer under a question of the AI chat; contract words.yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get supportYes;

  /// PROPOSAL, waits for the owner (support AI, contract 0.18.323): the answer under a question of the AI chat; contract words.no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get supportNo;

  /// PROPOSAL, waits for the owner (support AI, contract 0.18.323): the AI's name before its first message; contract words.name, the same in every language.
  ///
  /// In en, this message translates to:
  /// **'Movera AI assistant'**
  String get supportAiName;

  /// PROPOSAL, waits for the owner (support AI, contract 0.18.323): under the AI's name in the top bar.
  ///
  /// In en, this message translates to:
  /// **'AI support agent'**
  String get supportAiAgent;

  /// PROPOSAL, waits for the owner (support AI, contract 0.18.323): under the AI's name in the top bar while it writes.
  ///
  /// In en, this message translates to:
  /// **'is writing…'**
  String get supportAiWriting;

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): the full fare keyed in the taximeter as a fixed price (the server's taximeter.fixedPrice). Verbatim contract moveraCredit.taximeter.texts.taximeterFixed.
  ///
  /// In en, this message translates to:
  /// **'Taximeter: {fare} (fixed price)'**
  String taximeterFixed(String fare);

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): what the rider pays in the car (the server's taximeter.collectFromRider). Verbatim contract texts.collectFromRider.
  ///
  /// In en, this message translates to:
  /// **'Collect from the rider: {cash}'**
  String taximeterCollect(String cash);

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): the Movera part, "faktura/kredit Movera" (the server's taximeter.moveraPart). Verbatim contract texts.moveraPart.
  ///
  /// In en, this message translates to:
  /// **'Invoice/credit Movera: {credit}'**
  String taximeterMoveraPart(String credit);

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): the taximeter's discount button is never used. Verbatim contract texts.neverDiscountButton.
  ///
  /// In en, this message translates to:
  /// **'Never use the taximeter\'s discount button.'**
  String get taximeterNeverDiscount;

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): a route change made a new fare: the driver keys the new fixed price before completion. Verbatim contract texts.rekey.
  ///
  /// In en, this message translates to:
  /// **'The price has changed. New fixed price in the taximeter: {fare}.'**
  String taximeterRekey(String fare);

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): shown while taximeter.final is false (before boarding). Verbatim contract texts.lockedAtStart.
  ///
  /// In en, this message translates to:
  /// **'The amount is locked when the trip starts.'**
  String get taximeterLockedAtStart;

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): heading of the weekly payout's list of Movera parts (Payout.moveraParts). Verbatim contract moveraCredit.payoutParts.texts.title.
  ///
  /// In en, this message translates to:
  /// **'Invoice/credit Movera per trip'**
  String get payoutMoveraPartsTitle;

  /// Contract v0.18.209 moveraCredit.taximeter (owner 2026-12-11, full fare as a fixed price): label of the receipt number (CC-YYYY-NNNNNN) on the trip end and the payout list. Verbatim contract moveraCredit.receiptNumber.texts.label.
  ///
  /// In en, this message translates to:
  /// **'Receipt number'**
  String get receiptNumberLabel;

  /// Contract v0.18.209 moveraCredit.taximeter (Fable review): shown instead of the Movera line when the Movera part is 0 (weekly cap used up, discount removed at boarding): the driver collects the full fare. Verbatim contract texts.noMoveraPart.
  ///
  /// In en, this message translates to:
  /// **'No Movera part on this trip.'**
  String get taximeterNoMoveraPart;

  /// Contract v0.18.209 moveraCredit.taximeter.earlierFee (second Fable review S1): an earlier trip's unpaid fee, collected in cash outside the taximeter (the server's taximeter.earlierFee). Verbatim contract texts.earlierFee.
  ///
  /// In en, this message translates to:
  /// **'Earlier unpaid fee (outside the taximeter): {fee}'**
  String taximeterEarlierFee(String fee);

  /// Contract v0.18.209 moveraCredit.taximeter.texts.rekeyDone (supervisor final round): the button under the re-key line; the driver confirms he keyed the new fixed price and the line goes away. Verbatim contract text.
  ///
  /// In en, this message translates to:
  /// **'New price keyed in'**
  String get taximeterRekeyDone;

  /// No description provided for @tripMinutesMinTrip.
  ///
  /// In en, this message translates to:
  /// **'{tripMinutes} min trip'**
  String tripMinutesMinTrip(Object tripMinutes);

  /// No description provided for @pickupWhenLabel.
  ///
  /// In en, this message translates to:
  /// **'Pickup {whenLabel}'**
  String pickupWhenLabel(Object whenLabel);

  /// No description provided for @exclusive.
  ///
  /// In en, this message translates to:
  /// **'Exclusive'**
  String get exclusive;

  /// No description provided for @pickupMinutesMin.
  ///
  /// In en, this message translates to:
  /// **' · Pickup {minutes} min'**
  String pickupMinutesMin(Object minutes);

  /// No description provided for @ridePreferences.
  ///
  /// In en, this message translates to:
  /// **'Ride preferences'**
  String get ridePreferences;

  /// No description provided for @exclusiveForYou.
  ///
  /// In en, this message translates to:
  /// **'Exclusive for you'**
  String get exclusiveForYou;

  /// No description provided for @pickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get pickup;

  /// No description provided for @stopNumber.
  ///
  /// In en, this message translates to:
  /// **'Stop {number}'**
  String stopNumber(Object number);

  /// No description provided for @tripMinutesMinDistance.
  ///
  /// In en, this message translates to:
  /// **'{tripMinutes} min · {distance}'**
  String tripMinutesMinDistance(Object tripMinutes, Object distance);

  /// No description provided for @rideHistory.
  ///
  /// In en, this message translates to:
  /// **'Ride history'**
  String get rideHistory;

  /// No description provided for @pickupAtPickupTimeInLeft.
  ///
  /// In en, this message translates to:
  /// **'Pickup at {pickupTime} in {left}: {pickupAddress}.'**
  String pickupAtPickupTimeInLeft(
    Object pickupTime,
    Object left,
    Object pickupAddress,
  );

  /// No description provided for @pickupTimePickupInLeft.
  ///
  /// In en, this message translates to:
  /// **'{pickupTime} pickup in {left}'**
  String pickupTimePickupInLeft(Object pickupTime, Object left);

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @hold.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get hold;

  /// Radar face title with the Home sheet open: a tap goes offline (owner 2026-11-26, no Hold wording).
  ///
  /// In en, this message translates to:
  /// **'Tap'**
  String get radarTap;

  /// Screen reader label of the radar with the Home sheet open.
  ///
  /// In en, this message translates to:
  /// **'Tap to go offline'**
  String get tapToGoOffline;

  /// No description provided for @cashRides.
  ///
  /// In en, this message translates to:
  /// **'Cash rides'**
  String get cashRides;

  /// No description provided for @exclusiveReservation.
  ///
  /// In en, this message translates to:
  /// **'Exclusive reservation'**
  String get exclusiveReservation;

  /// No description provided for @exclusiveOffer.
  ///
  /// In en, this message translates to:
  /// **'Exclusive offer'**
  String get exclusiveOffer;

  /// No description provided for @rider.
  ///
  /// In en, this message translates to:
  /// **'Rider'**
  String get rider;

  /// No description provided for @cash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// No description provided for @tripStorageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Trip storage on this device could not be opened, so no saved trip can be restored now. You can still go online.'**
  String get tripStorageUnavailable;

  /// No description provided for @tripSavedOnThisDeviceIs.
  ///
  /// In en, this message translates to:
  /// **'The trip saved on this device is damaged or from another app version. Close it to continue. A copy is kept on this device for support.'**
  String get tripSavedOnThisDeviceIs;

  /// No description provided for @riderDataUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Rider data unavailable'**
  String get riderDataUnavailable;

  /// No description provided for @tripFound.
  ///
  /// In en, this message translates to:
  /// **'Trip found'**
  String get tripFound;

  /// No description provided for @nextTripSecured.
  ///
  /// In en, this message translates to:
  /// **'Next trip secured'**
  String get nextTripSecured;

  /// No description provided for @riderNameIsOnWay.
  ///
  /// In en, this message translates to:
  /// **'{riderName} is on the way'**
  String riderNameIsOnWay(Object riderName);

  /// No description provided for @tripUpdatesCouldNotBeRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Trip updates could not be refreshed.'**
  String get tripUpdatesCouldNotBeRefreshed;

  /// No description provided for @tripUpdateCouldNotBeSaved.
  ///
  /// In en, this message translates to:
  /// **'Trip update could not be saved. Retrying automatically.'**
  String get tripUpdateCouldNotBeSaved;

  /// No description provided for @tripProgressCouldNotBeSaved.
  ///
  /// In en, this message translates to:
  /// **'Trip progress could not be saved. Keep this screen open and retry.'**
  String get tripProgressCouldNotBeSaved;

  /// No description provided for @stopLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Stop location unavailable'**
  String get stopLocationUnavailable;

  /// No description provided for @tripEndedEarlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip ended early · {title}'**
  String tripEndedEarlyTitle(Object title);

  /// No description provided for @tripCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip cancelled · {title}'**
  String tripCancelledTitle(Object title);

  /// No description provided for @tripRouteAndOptions.
  ///
  /// In en, this message translates to:
  /// **'Trip route and options'**
  String get tripRouteAndOptions;

  /// No description provided for @cashCollectInCar.
  ///
  /// In en, this message translates to:
  /// **'Cash: collect in the car'**
  String get cashCollectInCar;

  /// No description provided for @rideCheckDemo.
  ///
  /// In en, this message translates to:
  /// **'Ride check demo'**
  String get rideCheckDemo;

  /// No description provided for @tripUpdatesDisconnectedReconnectingIsRequired.
  ///
  /// In en, this message translates to:
  /// **'Trip updates disconnected. Reconnecting is required.'**
  String get tripUpdatesDisconnectedReconnectingIsRequired;

  /// No description provided for @waitingForRiderName.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {riderName}'**
  String waitingForRiderName(Object riderName);

  /// No description provided for @waitingAtStopNumber.
  ///
  /// In en, this message translates to:
  /// **'Waiting at stop {number}'**
  String waitingAtStopNumber(Object number);

  /// No description provided for @nextStop.
  ///
  /// In en, this message translates to:
  /// **'Next stop'**
  String get nextStop;

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get waiting;

  /// No description provided for @tripStarted.
  ///
  /// In en, this message translates to:
  /// **'Trip started'**
  String get tripStarted;

  /// No description provided for @tripCompleted.
  ///
  /// In en, this message translates to:
  /// **'Trip completed'**
  String get tripCompleted;

  /// No description provided for @holdForRiderName.
  ///
  /// In en, this message translates to:
  /// **'Hold for {riderName}'**
  String holdForRiderName(Object riderName);

  /// No description provided for @stop1OfStopAddressesLength.
  ///
  /// In en, this message translates to:
  /// **'Stop 1 of {stopAddressesLength}'**
  String stop1OfStopAddressesLength(Object stopAddressesLength);

  /// No description provided for @rideCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Ride check. {title}'**
  String rideCheckTitle(Object title);

  /// No description provided for @rideCheck.
  ///
  /// In en, this message translates to:
  /// **'Ride check'**
  String get rideCheck;

  /// No description provided for @rideCheckShort.
  ///
  /// In en, this message translates to:
  /// **'Ride check · {short}'**
  String rideCheckShort(Object short);

  /// No description provided for @rideCheck112.
  ///
  /// In en, this message translates to:
  /// **'Ride check · 112'**
  String get rideCheck112;

  /// No description provided for @rideCheckSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get rideCheckSent;

  /// No description provided for @tripDriverAndRiderDetailsWere.
  ///
  /// In en, this message translates to:
  /// **'\nTrip, driver and rider details were sent.'**
  String get tripDriverAndRiderDetailsWere;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @tripCancelledByMovera.
  ///
  /// In en, this message translates to:
  /// **'Trip cancelled by Movera'**
  String get tripCancelledByMovera;

  /// No description provided for @tripCancelled.
  ///
  /// In en, this message translates to:
  /// **'Trip cancelled'**
  String get tripCancelled;

  /// No description provided for @riderCancelled.
  ///
  /// In en, this message translates to:
  /// **'Rider cancelled'**
  String get riderCancelled;

  /// No description provided for @riderCancelledThisTrip.
  ///
  /// In en, this message translates to:
  /// **'The rider cancelled this trip.'**
  String get riderCancelledThisTrip;

  /// No description provided for @riderNoShowRecorded.
  ///
  /// In en, this message translates to:
  /// **'Rider no-show recorded'**
  String get riderNoShowRecorded;

  /// No description provided for @tripExpired.
  ///
  /// In en, this message translates to:
  /// **'Trip expired'**
  String get tripExpired;

  /// No description provided for @tripCouldNotContinue.
  ///
  /// In en, this message translates to:
  /// **'Trip could not continue'**
  String get tripCouldNotContinue;

  /// No description provided for @tripWasClosedBecauseOfSystem.
  ///
  /// In en, this message translates to:
  /// **'The trip was closed because of a system problem. Contact support if the rider is still with you.'**
  String get tripWasClosedBecauseOfSystem;

  /// No description provided for @tripRemovedByMovera.
  ///
  /// In en, this message translates to:
  /// **'Trip removed by Movera'**
  String get tripRemovedByMovera;

  /// No description provided for @tripEnded.
  ///
  /// In en, this message translates to:
  /// **'Trip ended'**
  String get tripEnded;

  /// No description provided for @holdToStopNextTrips.
  ///
  /// In en, this message translates to:
  /// **'Hold to stop next trips'**
  String get holdToStopNextTrips;

  /// No description provided for @holdToStartNextTrips.
  ///
  /// In en, this message translates to:
  /// **'Hold to start next trips'**
  String get holdToStartNextTrips;

  /// No description provided for @stopRadar.
  ///
  /// In en, this message translates to:
  /// **'Stop radar'**
  String get stopRadar;

  /// No description provided for @startRadar.
  ///
  /// In en, this message translates to:
  /// **'Start radar'**
  String get startRadar;

  /// No description provided for @waitingForFirst.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {first}'**
  String waitingForFirst(Object first);

  /// No description provided for @exclusiveSecondsS.
  ///
  /// In en, this message translates to:
  /// **'Exclusive · {seconds}s'**
  String exclusiveSecondsS(Object seconds);

  /// No description provided for @pickupMinutesMinAway.
  ///
  /// In en, this message translates to:
  /// **'{pickupMinutes} min away'**
  String pickupMinutesMinAway(Object pickupMinutes);

  /// No description provided for @riderDetailsFromBookingWillAppear.
  ///
  /// In en, this message translates to:
  /// **'Rider details from the booking will appear here when the backend profile is connected.'**
  String get riderDetailsFromBookingWillAppear;

  /// No description provided for @nextTripWaybill.
  ///
  /// In en, this message translates to:
  /// **'Next trip waybill'**
  String get nextTripWaybill;

  /// No description provided for @nextTripsOnYourWay.
  ///
  /// In en, this message translates to:
  /// **'Next trips on your way'**
  String get nextTripsOnYourWay;

  /// No description provided for @stopSafelyFirstReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Stop safely first · reason required'**
  String get stopSafelyFirstReasonRequired;

  /// No description provided for @stopInSafePlaceFirst.
  ///
  /// In en, this message translates to:
  /// **'Stop in a safe place first.'**
  String get stopInSafePlaceFirst;

  /// No description provided for @riderEndedTrip.
  ///
  /// In en, this message translates to:
  /// **'Rider ended the trip'**
  String get riderEndedTrip;

  /// No description provided for @riderNameCancelledWhileTripWas.
  ///
  /// In en, this message translates to:
  /// **'{riderName} cancelled while the trip was active. Stop in a safe place before leaving this screen.'**
  String riderNameCancelledWhileTripWas(Object riderName);

  /// No description provided for @riderNameCancelledThisRequestCurrent.
  ///
  /// In en, this message translates to:
  /// **'{riderName} cancelled this request. The current pickup is no longer active.'**
  String riderNameCancelledThisRequestCurrent(Object riderName);

  /// No description provided for @pickupCancelledByRider.
  ///
  /// In en, this message translates to:
  /// **'Pickup cancelled by rider'**
  String get pickupCancelledByRider;

  /// No description provided for @tripUpdate.
  ///
  /// In en, this message translates to:
  /// **'TRIP UPDATE'**
  String get tripUpdate;

  /// No description provided for @waitingInProgress.
  ///
  /// In en, this message translates to:
  /// **'Waiting in progress'**
  String get waitingInProgress;

  /// No description provided for @cashFromRider.
  ///
  /// In en, this message translates to:
  /// **'Cash from rider'**
  String get cashFromRider;

  /// No description provided for @collectRideLine.
  ///
  /// In en, this message translates to:
  /// **'Ride'**
  String get collectRideLine;

  /// No description provided for @collectEarlierFeeLine.
  ///
  /// In en, this message translates to:
  /// **'Earlier fee (to Movera)'**
  String get collectEarlierFeeLine;

  /// No description provided for @riderPaidMoreThanYourFare.
  ///
  /// In en, this message translates to:
  /// **'The rider paid more than your fare (promotion). It is settled in your next payout.'**
  String get riderPaidMoreThanYourFare;

  /// No description provided for @riderPaidLessThanYourFare.
  ///
  /// In en, this message translates to:
  /// **'The rider paid less than your fare (promotion). Movera adds it to your next payout.'**
  String get riderPaidLessThanYourFare;

  /// No description provided for @pickupArrived.
  ///
  /// In en, this message translates to:
  /// **'Pickup · arrived'**
  String get pickupArrived;

  /// No description provided for @pickupPickedUp.
  ///
  /// In en, this message translates to:
  /// **'Pickup · picked up'**
  String get pickupPickedUp;

  /// No description provided for @stopNumberDone.
  ///
  /// In en, this message translates to:
  /// **'Stop {number} · done'**
  String stopNumberDone(Object number);

  /// No description provided for @pickupPickupMinutesMin.
  ///
  /// In en, this message translates to:
  /// **'Pickup · {pickupMinutes} min'**
  String pickupPickupMinutesMin(Object pickupMinutes);

  /// No description provided for @nextTripOptions.
  ///
  /// In en, this message translates to:
  /// **'Next trip options'**
  String get nextTripOptions;

  /// No description provided for @nextTripCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Next trip cancelled · {title}'**
  String nextTripCancelledTitle(Object title);

  /// No description provided for @stopWait.
  ///
  /// In en, this message translates to:
  /// **'Stop wait'**
  String get stopWait;

  /// No description provided for @pickupWait.
  ///
  /// In en, this message translates to:
  /// **'Pickup wait'**
  String get pickupWait;

  /// No description provided for @riderDidnTShow.
  ///
  /// In en, this message translates to:
  /// **'Rider didn’t show'**
  String get riderDidnTShow;

  /// No description provided for @waitingFeePerMinuteFormattedMin.
  ///
  /// In en, this message translates to:
  /// **'waiting fee · {perMinuteFormatted} / min'**
  String waitingFeePerMinuteFormattedMin(Object perMinuteFormatted);

  /// No description provided for @riderIsStillNotHereNo.
  ///
  /// In en, this message translates to:
  /// **'The rider is still not here. The no-show amount is now available.'**
  String get riderIsStillNotHereNo;

  /// No description provided for @tripDetails.
  ///
  /// In en, this message translates to:
  /// **'Trip details'**
  String get tripDetails;

  /// No description provided for @rideCompleted.
  ///
  /// In en, this message translates to:
  /// **'Ride completed'**
  String get rideCompleted;

  /// No description provided for @tripId.
  ///
  /// In en, this message translates to:
  /// **'Trip ID'**
  String get tripId;

  /// No description provided for @trip.
  ///
  /// In en, this message translates to:
  /// **'Trip #'**
  String get trip;

  /// No description provided for @riderPays.
  ///
  /// In en, this message translates to:
  /// **'Rider pays'**
  String get riderPays;

  /// No description provided for @pickupFrom.
  ///
  /// In en, this message translates to:
  /// **'Pickup from'**
  String get pickupFrom;

  /// No description provided for @rideCost.
  ///
  /// In en, this message translates to:
  /// **'Ride Cost'**
  String get rideCost;

  /// No description provided for @tip.
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get tip;

  /// No description provided for @rideType.
  ///
  /// In en, this message translates to:
  /// **'Ride Type'**
  String get rideType;

  /// No description provided for @cashCollected.
  ///
  /// In en, this message translates to:
  /// **'Cash collected'**
  String get cashCollected;

  /// No description provided for @cashMatchedYourFare.
  ///
  /// In en, this message translates to:
  /// **'Cash matched your fare'**
  String get cashMatchedYourFare;

  /// No description provided for @cashMatchedYourEarnings.
  ///
  /// In en, this message translates to:
  /// **'Cash matched your earnings: nothing to settle'**
  String get cashMatchedYourEarnings;

  /// No description provided for @rideCompletedOn.
  ///
  /// In en, this message translates to:
  /// **'Ride completed on'**
  String get rideCompletedOn;

  /// No description provided for @riderDidNotArrive.
  ///
  /// In en, this message translates to:
  /// **'Rider did not arrive'**
  String get riderDidNotArrive;

  /// No description provided for @tripFailed.
  ///
  /// In en, this message translates to:
  /// **'Trip failed'**
  String get tripFailed;

  /// No description provided for @cashTripsYourFareMinusCash.
  ///
  /// In en, this message translates to:
  /// **'Cash trips: your fare minus the cash you collected.'**
  String get cashTripsYourFareMinusCash;

  /// No description provided for @cashFareFeeLine.
  ///
  /// In en, this message translates to:
  /// **'Fare {fare} · Fee {fee} · Cash {cash}'**
  String cashFareFeeLine(String fare, String fee, String cash);

  /// No description provided for @rideAlertsDemandAndAccount.
  ///
  /// In en, this message translates to:
  /// **'Ride alerts, demand and account'**
  String get rideAlertsDemandAndAccount;

  /// No description provided for @pinVerification.
  ///
  /// In en, this message translates to:
  /// **'PIN verification'**
  String get pinVerification;

  /// No description provided for @waitingAtStop.
  ///
  /// In en, this message translates to:
  /// **'Waiting at stop'**
  String get waitingAtStop;

  /// No description provided for @waitingTime.
  ///
  /// In en, this message translates to:
  /// **'Waiting time'**
  String get waitingTime;

  /// No description provided for @nextTripSecuredNextTripFare.
  ///
  /// In en, this message translates to:
  /// **'Next trip secured · {nextTripFare}'**
  String nextTripSecuredNextTripFare(Object nextTripFare);

  /// No description provided for @pickupOverKmKm.
  ///
  /// In en, this message translates to:
  /// **'Pickup over {km} km'**
  String pickupOverKmKm(Object km);

  /// Admin text key offer.yourShare (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Your share'**
  String get offerYourShare;

  /// Admin text key offer.fare (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Fare'**
  String get offerFare;

  /// Admin text key offer.pickup (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get offerPickup;

  /// Admin text key offer.dropoff (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Drop-off'**
  String get offerDropoff;

  /// Admin text key offer.pickupNearby (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Pickup nearby'**
  String get offerPickupNearby;

  /// Admin text key offer.kmAway (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'{km} km away'**
  String offerKmAway(Object km);

  /// Admin text key offer.tripLength (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'{minutes} min trip · {km} km'**
  String offerTripLength(Object minutes, Object km);

  /// Admin text key offer.match (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Match'**
  String get offerMatch;

  /// Admin text key offer.matching (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Matching…'**
  String get offerMatching;

  /// Admin text key offer.accept (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get offerAccept;

  /// Admin text key offer.onYourWay (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'On your way'**
  String get offerOnYourWay;

  /// Admin text key offer.hide (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Hide offer'**
  String get offerHide;

  /// Admin text key offer.reservationRequest (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Reservation request'**
  String get offerReservationRequest;

  /// Admin text key offer.yourNextRide (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Your next ride'**
  String get offerYourNextRide;

  /// Admin text key offer.viewRoute (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'View route'**
  String get offerViewRoute;

  /// Admin text key offer.newReservation (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'New reservation'**
  String get offerNewReservation;

  /// Admin text key offer.viewDetails (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get offerViewDetails;

  /// Admin text key trip.arrived (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'I\'ve arrived'**
  String get tripArrived;

  /// Admin text key trip.start (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Start trip'**
  String get tripStart;

  /// Admin text key trip.startFirstStop (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Start first stop'**
  String get tripStartFirstStop;

  /// Admin text key trip.arriveAtStop (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Arrive at the stop'**
  String get tripArriveAtStop;

  /// Admin text key trip.complete (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Complete trip'**
  String get tripComplete;

  /// Admin text key trip.goToStop (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Go to {stop} stop'**
  String tripGoToStop(Object stop);

  /// Admin text key trip.goToDropoff (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Go to drop-off'**
  String get tripGoToDropoff;

  /// No description provided for @cashPriceChanged.
  ///
  /// In en, this message translates to:
  /// **'The price changed – collect the new amount'**
  String get cashPriceChanged;

  /// Collect-cash sheet: the line with the recalculation icon under the early-end note when the server priced the distance driven (owner-approved 2026-11-27).
  ///
  /// In en, this message translates to:
  /// **'Price recalculated'**
  String get cashPriceRecalculated;

  /// No description provided for @cashPriceRecalculatedEarlyEnd.
  ///
  /// In en, this message translates to:
  /// **'Ending before the destination – price recalculated'**
  String get cashPriceRecalculatedEarlyEnd;

  /// Admin text key trip.collectCash (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Collect cash'**
  String get tripCollectCash;

  /// Admin text key trip.completeRide (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Complete ride'**
  String get tripCompleteRide;

  /// Admin text key trip.finishRide (Content › Driver app texts).
  ///
  /// In en, this message translates to:
  /// **'Finish ride'**
  String get tripFinishRide;

  /// No description provided for @exclusiveReasonBestMatch.
  ///
  /// In en, this message translates to:
  /// **'Best match'**
  String get exclusiveReasonBestMatch;

  /// No description provided for @exclusiveReasonFavourite.
  ///
  /// In en, this message translates to:
  /// **'Rider\'s favourite'**
  String get exclusiveReasonFavourite;

  /// No description provided for @exclusiveReasonFinishingNearby.
  ///
  /// In en, this message translates to:
  /// **'Finishing nearby'**
  String get exclusiveReasonFinishingNearby;

  /// No description provided for @exclusiveReasonAirportQueue.
  ///
  /// In en, this message translates to:
  /// **'Airport queue'**
  String get exclusiveReasonAirportQueue;

  /// No description provided for @exclusiveReasonPickupSoon.
  ///
  /// In en, this message translates to:
  /// **'Pickup soon'**
  String get exclusiveReasonPickupSoon;

  /// No description provided for @exclusiveReasonNearby.
  ///
  /// In en, this message translates to:
  /// **'Only for you · nearby'**
  String get exclusiveReasonNearby;

  /// No description provided for @waitingRulePickupFarAway.
  ///
  /// In en, this message translates to:
  /// **'Pickup far away'**
  String get waitingRulePickupFarAway;

  /// No description provided for @waitingRuleScheduledRide.
  ///
  /// In en, this message translates to:
  /// **'Scheduled ride'**
  String get waitingRuleScheduledRide;

  /// No description provided for @waitingRuleAirportPickup.
  ///
  /// In en, this message translates to:
  /// **'Airport pickup'**
  String get waitingRuleAirportPickup;

  /// No description provided for @waitingRuleEventPickup.
  ///
  /// In en, this message translates to:
  /// **'Event pickup'**
  String get waitingRuleEventPickup;

  /// No description provided for @riderBags.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Rider has 1 bag} other{Rider has {count} bags}}'**
  String riderBags(int count);

  /// Fills {stop} in "Go to {stop} stop".
  ///
  /// In en, this message translates to:
  /// **'first'**
  String get stopOrdinal1;

  /// Fills {stop} in "Go to {stop} stop".
  ///
  /// In en, this message translates to:
  /// **'second'**
  String get stopOrdinal2;

  /// Fills {stop} in "Go to {stop} stop".
  ///
  /// In en, this message translates to:
  /// **'third'**
  String get stopOrdinal3;

  /// Fills {stop} in "Go to {stop} stop".
  ///
  /// In en, this message translates to:
  /// **'fourth'**
  String get stopOrdinal4;

  /// Fills {stop} in "Go to {stop} stop".
  ///
  /// In en, this message translates to:
  /// **'fifth'**
  String get stopOrdinal5;

  /// Fills {stop} in "Go to {stop} stop" from the sixth stop on.
  ///
  /// In en, this message translates to:
  /// **'{number}th'**
  String stopOrdinalN(Object number);

  /// No description provided for @holdToGoOffline.
  ///
  /// In en, this message translates to:
  /// **'Hold to go offline'**
  String get holdToGoOffline;

  /// No description provided for @tripOptions.
  ///
  /// In en, this message translates to:
  /// **'Trip options'**
  String get tripOptions;

  /// No description provided for @acceptTermsAndPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Accept terms and privacy policy'**
  String get acceptTermsAndPrivacy;

  /// No description provided for @rideTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Ride type'**
  String get rideTypeLabel;

  /// No description provided for @trip2.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get trip2;

  /// No description provided for @promoWeekdayPeak.
  ///
  /// In en, this message translates to:
  /// **'Weekday peak'**
  String get promoWeekdayPeak;

  /// No description provided for @promoWeekdayPeakDetail.
  ///
  /// In en, this message translates to:
  /// **'Complete 8 trips between 07:00 and 09:00.'**
  String get promoWeekdayPeakDetail;

  /// No description provided for @promoWeekdayPeakWindow.
  ///
  /// In en, this message translates to:
  /// **'Mon–Fri · this week'**
  String get promoWeekdayPeakWindow;

  /// No description provided for @promoAirportRuns.
  ///
  /// In en, this message translates to:
  /// **'Airport runs'**
  String get promoAirportRuns;

  /// No description provided for @promoAirportRunsDetail.
  ///
  /// In en, this message translates to:
  /// **'Two airport trips in the same day.'**
  String get promoAirportRunsDetail;

  /// No description provided for @promoUntilSunday.
  ///
  /// In en, this message translates to:
  /// **'Until Sunday'**
  String get promoUntilSunday;

  /// No description provided for @promoEveningHours.
  ///
  /// In en, this message translates to:
  /// **'Evening hours'**
  String get promoEveningHours;

  /// No description provided for @promoEveningHoursDetail.
  ///
  /// In en, this message translates to:
  /// **'Stay online for 3 hours after 18:00.'**
  String get promoEveningHoursDetail;

  /// No description provided for @promoTonight.
  ///
  /// In en, this message translates to:
  /// **'Tonight'**
  String get promoTonight;

  /// No description provided for @promoDemoCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Demo code {code} copied'**
  String promoDemoCodeCopied(String code);

  /// No description provided for @promoCouldNotCopy.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the code. Please try again.'**
  String get promoCouldNotCopy;

  /// No description provided for @promoPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Promotions preview'**
  String get promoPreviewTitle;

  /// No description provided for @promoSavedTab.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get promoSavedTab;

  /// No description provided for @promoNothingSaved.
  ///
  /// In en, this message translates to:
  /// **'Nothing saved yet'**
  String get promoNothingSaved;

  /// No description provided for @promoSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get promoSave;

  /// No description provided for @promoSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get promoSaved;

  /// No description provided for @rideCheckSosSentWithPosition.
  ///
  /// In en, this message translates to:
  /// **'\nSOS sent with your position.'**
  String get rideCheckSosSentWithPosition;

  /// No description provided for @pinVerifyAll.
  ///
  /// In en, this message translates to:
  /// **'Verify all trips'**
  String get pinVerifyAll;

  /// No description provided for @pinAskEveryPickup.
  ///
  /// In en, this message translates to:
  /// **'Ask for the rider PIN on every pickup.'**
  String get pinAskEveryPickup;

  /// No description provided for @pinVerifySession.
  ///
  /// In en, this message translates to:
  /// **'Verify this session'**
  String get pinVerifySession;

  /// No description provided for @pinAskUntilOffline.
  ///
  /// In en, this message translates to:
  /// **'Ask until you go offline.'**
  String get pinAskUntilOffline;

  /// No description provided for @pinDontVerify.
  ///
  /// In en, this message translates to:
  /// **'Don’t verify'**
  String get pinDontVerify;

  /// No description provided for @pinSkipOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Skip the PIN on this device.'**
  String get pinSkipOnDevice;

  /// No description provided for @pinPreviewNotSaved.
  ///
  /// In en, this message translates to:
  /// **'PIN verification preview - this preference is not saved or enforced in the demo.'**
  String get pinPreviewNotSaved;

  /// No description provided for @pinNotConnected.
  ///
  /// In en, this message translates to:
  /// **'PIN verification is not connected in this demo.'**
  String get pinNotConnected;

  /// No description provided for @acceptRateTitle.
  ///
  /// In en, this message translates to:
  /// **'Acceptance Rate'**
  String get acceptRateTitle;

  /// No description provided for @exclusiveOffers.
  ///
  /// In en, this message translates to:
  /// **'Exclusive offers'**
  String get exclusiveOffers;

  /// No description provided for @acceptRateOnlyExclusive.
  ///
  /// In en, this message translates to:
  /// **'Only Exclusive offers count'**
  String get acceptRateOnlyExclusive;

  /// No description provided for @acceptRateExclusiveBody.
  ///
  /// In en, this message translates to:
  /// **'Exclusive offers and other offers sent only to you count. Radar trips never count.'**
  String get acceptRateExclusiveBody;

  /// No description provided for @acceptRateHowCalculated.
  ///
  /// In en, this message translates to:
  /// **'How your acceptance rate is calculated'**
  String get acceptRateHowCalculated;

  /// No description provided for @acceptRateHowBody.
  ///
  /// In en, this message translates to:
  /// **'Your acceptance rate is the Exclusive offers you accept compared with all the Exclusive offers you receive. Radar trips never count. We use your last 100 Exclusive offers.'**
  String get acceptRateHowBody;

  /// No description provided for @acceptRateWhyMatters.
  ///
  /// In en, this message translates to:
  /// **'Why acceptance rate matters'**
  String get acceptRateWhyMatters;

  /// No description provided for @acceptRateWhyBody.
  ///
  /// In en, this message translates to:
  /// **'A low acceptance rate reduces your chances of receiving ride requests and may affect your standing on the platform. Maintaining a high acceptance rate helps you get more trips and ensures a reliable experience for riders.'**
  String get acceptRateWhyBody;

  /// No description provided for @rcTriggerDroppedFar.
  ///
  /// In en, this message translates to:
  /// **'Finished far from drop-off'**
  String get rcTriggerDroppedFar;

  /// No description provided for @rcTriggerLongStop.
  ///
  /// In en, this message translates to:
  /// **'Long stop'**
  String get rcTriggerLongStop;

  /// No description provided for @rcTriggerOffRoute.
  ///
  /// In en, this message translates to:
  /// **'Off the route'**
  String get rcTriggerOffRoute;

  /// No description provided for @rcTriggerPossibleCrash.
  ///
  /// In en, this message translates to:
  /// **'Possible crash'**
  String get rcTriggerPossibleCrash;

  /// No description provided for @rcTopicAccident.
  ///
  /// In en, this message translates to:
  /// **'Accident or collision'**
  String get rcTopicAccident;

  /// No description provided for @rcTopicHurt.
  ///
  /// In en, this message translates to:
  /// **'Someone is hurt or feels ill'**
  String get rcTopicHurt;

  /// No description provided for @rcTopicUnsafe.
  ///
  /// In en, this message translates to:
  /// **'I feel unsafe'**
  String get rcTopicUnsafe;

  /// No description provided for @rcTopicCarProblem.
  ///
  /// In en, this message translates to:
  /// **'Car problem'**
  String get rcTopicCarProblem;

  /// No description provided for @rcTopicRiderAskedStop.
  ///
  /// In en, this message translates to:
  /// **'The rider asked for a stop'**
  String get rcTopicRiderAskedStop;

  /// No description provided for @rcTopicTraffic.
  ///
  /// In en, this message translates to:
  /// **'Traffic or road works'**
  String get rcTopicTraffic;

  /// No description provided for @rcTopicRiderStopHere.
  ///
  /// In en, this message translates to:
  /// **'The rider asked to stop here'**
  String get rcTopicRiderStopHere;

  /// No description provided for @rcTopicRiderChangedDestination.
  ///
  /// In en, this message translates to:
  /// **'The rider changed destination'**
  String get rcTopicRiderChangedDestination;

  /// No description provided for @rcTopicRoadClosed.
  ///
  /// In en, this message translates to:
  /// **'Road closed or no access'**
  String get rcTopicRoadClosed;

  /// No description provided for @rcTopicRiderOtherRoute.
  ///
  /// In en, this message translates to:
  /// **'The rider asked for another route'**
  String get rcTopicRiderOtherRoute;

  /// No description provided for @rcShortAccident.
  ///
  /// In en, this message translates to:
  /// **'Accident'**
  String get rcShortAccident;

  /// No description provided for @rcShortHurt.
  ///
  /// In en, this message translates to:
  /// **'Someone hurt'**
  String get rcShortHurt;

  /// No description provided for @rcShortUnsafe.
  ///
  /// In en, this message translates to:
  /// **'Unsafe'**
  String get rcShortUnsafe;

  /// No description provided for @rcShortRiderStop.
  ///
  /// In en, this message translates to:
  /// **'Rider stop'**
  String get rcShortRiderStop;

  /// No description provided for @rcShortTraffic.
  ///
  /// In en, this message translates to:
  /// **'Traffic'**
  String get rcShortTraffic;

  /// No description provided for @rcShortNewDestination.
  ///
  /// In en, this message translates to:
  /// **'New destination'**
  String get rcShortNewDestination;

  /// No description provided for @rcShortRoadClosed.
  ///
  /// In en, this message translates to:
  /// **'Road closed'**
  String get rcShortRoadClosed;

  /// No description provided for @rcShortOtherRoute.
  ///
  /// In en, this message translates to:
  /// **'Other route'**
  String get rcShortOtherRoute;

  /// No description provided for @rcQuestionAnyoneHurt.
  ///
  /// In en, this message translates to:
  /// **'Is anyone hurt?'**
  String get rcQuestionAnyoneHurt;

  /// No description provided for @rcQuestionCarSafe.
  ///
  /// In en, this message translates to:
  /// **'Is the car in a safe place?'**
  String get rcQuestionCarSafe;

  /// No description provided for @rcQuestionOtherPersonOk.
  ///
  /// In en, this message translates to:
  /// **'Is the other person OK?'**
  String get rcQuestionOtherPersonOk;

  /// No description provided for @rcQuestionWhoNeedsHelp.
  ///
  /// In en, this message translates to:
  /// **'Who needs help?'**
  String get rcQuestionWhoNeedsHelp;

  /// No description provided for @rcQuestionInDanger.
  ///
  /// In en, this message translates to:
  /// **'Are you in danger right now?'**
  String get rcQuestionInDanger;

  /// No description provided for @rcQuestionCanContinue.
  ///
  /// In en, this message translates to:
  /// **'Can you continue the trip?'**
  String get rcQuestionCanContinue;

  /// No description provided for @rcAnswerYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get rcAnswerYes;

  /// No description provided for @rcAnswerNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get rcAnswerNo;

  /// No description provided for @rcAnswerNotSure.
  ///
  /// In en, this message translates to:
  /// **'Not sure'**
  String get rcAnswerNotSure;

  /// No description provided for @rcAnswerMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get rcAnswerMe;

  /// No description provided for @rcAnswerTheRider.
  ///
  /// In en, this message translates to:
  /// **'The rider'**
  String get rcAnswerTheRider;

  /// No description provided for @rcAnswerSomeoneElse.
  ///
  /// In en, this message translates to:
  /// **'Someone else'**
  String get rcAnswerSomeoneElse;

  /// No description provided for @rcLongerLead.
  ///
  /// In en, this message translates to:
  /// **'This trip is '**
  String get rcLongerLead;

  /// No description provided for @rcPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String rcPercent(int percent);

  /// No description provided for @rcLongerTrail.
  ///
  /// In en, this message translates to:
  /// **' longer than expected'**
  String get rcLongerTrail;

  /// No description provided for @rcStoppedLead.
  ///
  /// In en, this message translates to:
  /// **'Your car has stopped for '**
  String get rcStoppedLead;

  /// No description provided for @rcMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String rcMinutes(int minutes);

  /// No description provided for @rcEndedLead.
  ///
  /// In en, this message translates to:
  /// **'Your trip ended '**
  String get rcEndedLead;

  /// No description provided for @rcEndedFromTrail.
  ///
  /// In en, this message translates to:
  /// **' from {place}'**
  String rcEndedFromTrail(String place);

  /// No description provided for @rcOffRouteLead.
  ///
  /// In en, this message translates to:
  /// **'You are '**
  String get rcOffRouteLead;

  /// No description provided for @rcOffRouteTrail.
  ///
  /// In en, this message translates to:
  /// **' off the route'**
  String get rcOffRouteTrail;

  /// No description provided for @rcOffRouteToTrail.
  ///
  /// In en, this message translates to:
  /// **' off the route to {place}'**
  String rcOffRouteToTrail(String place);

  /// No description provided for @rcCrashLead.
  ///
  /// In en, this message translates to:
  /// **'A '**
  String get rcCrashLead;

  /// No description provided for @rcCrashBold.
  ///
  /// In en, this message translates to:
  /// **'very hard stop'**
  String get rcCrashBold;

  /// No description provided for @rcCrashTrail.
  ///
  /// In en, this message translates to:
  /// **' was detected'**
  String get rcCrashTrail;

  /// No description provided for @rcCrashTrailAt.
  ///
  /// In en, this message translates to:
  /// **' was detected · {place}'**
  String rcCrashTrailAt(String place);

  /// No description provided for @tipHighBoostNearby.
  ///
  /// In en, this message translates to:
  /// **'High boost nearby'**
  String get tipHighBoostNearby;

  /// No description provided for @tipExpectTrip.
  ///
  /// In en, this message translates to:
  /// **'Expect a trip in 2–5 min'**
  String get tipExpectTrip;

  /// No description provided for @tipPromotionRides.
  ///
  /// In en, this message translates to:
  /// **'Promotion · {rides} rides = {kr} kr'**
  String tipPromotionRides(String rides, String kr);

  /// No description provided for @tipBusyArea.
  ///
  /// In en, this message translates to:
  /// **'Busy area · trips expected soon'**
  String get tipBusyArea;

  /// No description provided for @tipAirportQueue.
  ///
  /// In en, this message translates to:
  /// **'Airport queue: {count} drivers'**
  String tipAirportQueue(String count);

  /// No description provided for @tipGoodStreak.
  ///
  /// In en, this message translates to:
  /// **'Good streak · {count} trips in a row'**
  String tipGoodStreak(String count);

  /// No description provided for @tipDemandRising.
  ///
  /// In en, this message translates to:
  /// **'Demand rising near you'**
  String get tipDemandRising;

  /// No description provided for @tipPeakStart.
  ///
  /// In en, this message translates to:
  /// **'Peak hours start at {time}'**
  String tipPeakStart(String time);

  /// No description provided for @tipTopZone.
  ///
  /// In en, this message translates to:
  /// **'You\'re in a top zone right now'**
  String get tipTopZone;

  /// No description provided for @rcWhatHappened.
  ///
  /// In en, this message translates to:
  /// **'What happened'**
  String get rcWhatHappened;

  /// No description provided for @rcCalled112.
  ///
  /// In en, this message translates to:
  /// **'Called 112'**
  String get rcCalled112;

  /// No description provided for @rcDialer112.
  ///
  /// In en, this message translates to:
  /// **'112 dialer:'**
  String get rcDialer112;

  /// No description provided for @rcDialerOpened.
  ///
  /// In en, this message translates to:
  /// **'opened'**
  String get rcDialerOpened;

  /// No description provided for @rcDialerDidNotOpen.
  ///
  /// In en, this message translates to:
  /// **'did not open'**
  String get rcDialerDidNotOpen;

  /// No description provided for @cashYouOweMovera.
  ///
  /// In en, this message translates to:
  /// **'You owe Movera'**
  String get cashYouOweMovera;

  /// No description provided for @cashMoveraOwesYou.
  ///
  /// In en, this message translates to:
  /// **'Movera owes you'**
  String get cashMoveraOwesYou;

  /// No description provided for @cashSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get cashSettled;

  /// No description provided for @stopNext.
  ///
  /// In en, this message translates to:
  /// **'{stop} next'**
  String stopNext(String stop);

  /// No description provided for @pickupOnLeftSide.
  ///
  /// In en, this message translates to:
  /// **'Pickup on the left side'**
  String get pickupOnLeftSide;

  /// No description provided for @pickupOnRightSide.
  ///
  /// In en, this message translates to:
  /// **'Pickup on the right side'**
  String get pickupOnRightSide;

  /// No description provided for @holdBeingChecked.
  ///
  /// In en, this message translates to:
  /// **'Your account is being checked. Upload your documents; we tell you when you can drive.'**
  String get holdBeingChecked;

  /// No description provided for @holdWaitingFleetVehicle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your fleet’s vehicle details'**
  String get holdWaitingFleetVehicle;

  /// No description provided for @liveOnlineFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not go online. Try again.'**
  String get liveOnlineFailed;

  /// No description provided for @liveOfflineFailed.
  ///
  /// In en, this message translates to:
  /// **'Movera could not record that you went offline. Try again.'**
  String get liveOfflineFailed;

  /// No description provided for @liveOnlineNotActive.
  ///
  /// In en, this message translates to:
  /// **'Your account is not active yet, so you can\'t go online.'**
  String get liveOnlineNotActive;

  /// No description provided for @liveOnlineNoFleet.
  ///
  /// In en, this message translates to:
  /// **'Join a fleet before you go online.'**
  String get liveOnlineNoFleet;

  /// No description provided for @liveOnlineFleetNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Your fleet is not approved yet, so you can\'t go online.'**
  String get liveOnlineFleetNotApproved;

  /// No description provided for @liveOnlineNoVehicle.
  ///
  /// In en, this message translates to:
  /// **'Choose an approved car before you go online.'**
  String get liveOnlineNoVehicle;

  /// No description provided for @liveOnlineVehicleNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Your car is not approved yet, so you can\'t go online.'**
  String get liveOnlineVehicleNotApproved;

  /// No description provided for @liveOnlineVehicleInUse.
  ///
  /// In en, this message translates to:
  /// **'Another driver has this car now. Choose your car again.'**
  String get liveOnlineVehicleInUse;

  /// No description provided for @liveOnlineNoCategory.
  ///
  /// In en, this message translates to:
  /// **'No ride type is set for your car yet.'**
  String get liveOnlineNoCategory;

  /// Going online: POST /driver/availability 409 reason driving_limit_reached. time = the server's canDriveAt on the phone's clock.
  ///
  /// In en, this message translates to:
  /// **'You have reached the driving-time limit. Rest until {time}.'**
  String liveOnlineDrivingLimitUntil(String time);

  /// The same refusal when the server sent no time.
  ///
  /// In en, this message translates to:
  /// **'You have reached the driving-time limit. Rest offline before you drive again.'**
  String get liveOnlineDrivingLimit;

  /// No description provided for @liveOfflineOnTrip.
  ///
  /// In en, this message translates to:
  /// **'Finish your trip before you go offline.'**
  String get liveOfflineOnTrip;

  /// No description provided for @liveTripNotAtPickup.
  ///
  /// In en, this message translates to:
  /// **'Movera doesn\'t see you at the pickup yet. Drive closer and try again.'**
  String get liveTripNotAtPickup;

  /// No description provided for @liveTripNoShowTooEarly.
  ///
  /// In en, this message translates to:
  /// **'It\'s too early for a no-show. Wait a little longer.'**
  String get liveTripNoShowTooEarly;

  /// No description provided for @liveTripChanged.
  ///
  /// In en, this message translates to:
  /// **'This trip changed meanwhile. Check it and try again.'**
  String get liveTripChanged;

  /// No description provided for @liveTripFailed.
  ///
  /// In en, this message translates to:
  /// **'Movera could not record this step. Try again.'**
  String get liveTripFailed;

  /// No description provided for @rcTripTotal.
  ///
  /// In en, this message translates to:
  /// **'Trip total'**
  String get rcTripTotal;

  /// Ride completed: Movera's share, shown as a minus amount; Trip total minus it is what the driver gets.
  ///
  /// In en, this message translates to:
  /// **'Movera\'s fee'**
  String get rcMoveraCommission;

  /// Waybill row (G32): Movera's commission on the trip, the server's value; between what the rider pays and what the driver gets.
  ///
  /// In en, this message translates to:
  /// **'Movera\'s fee'**
  String get waybillMoveraCommission;

  /// No description provided for @rcYouGet.
  ///
  /// In en, this message translates to:
  /// **'You get'**
  String get rcYouGet;

  /// No description provided for @liveOnlineDocumentsExpired.
  ///
  /// In en, this message translates to:
  /// **'A document has expired: {documents}. Upload the new one to go online.'**
  String liveOnlineDocumentsExpired(Object documents);

  /// No description provided for @tipFlatDarkSurface.
  ///
  /// In en, this message translates to:
  /// **'Lay it flat on a dark table'**
  String get tipFlatDarkSurface;

  /// No description provided for @tipNoGlare.
  ///
  /// In en, this message translates to:
  /// **'No flash and no glare on it'**
  String get tipNoGlare;

  /// No description provided for @tipFourCorners.
  ///
  /// In en, this message translates to:
  /// **'All four corners in the photo'**
  String get tipFourCorners;

  /// No description provided for @tipPhotoHoldStill.
  ///
  /// In en, this message translates to:
  /// **'Hold still so the text is sharp'**
  String get tipPhotoHoldStill;

  /// No description provided for @tipPhotoDaylight.
  ///
  /// In en, this message translates to:
  /// **'Good daylight, no backlight'**
  String get tipPhotoDaylight;

  /// No description provided for @tipPhotoNoFilter.
  ///
  /// In en, this message translates to:
  /// **'No filters or edits'**
  String get tipPhotoNoFilter;

  /// No description provided for @tipCarWholeInFrame.
  ///
  /// In en, this message translates to:
  /// **'Step back so the whole car fits'**
  String get tipCarWholeInFrame;

  /// No description provided for @startCompanyTitle.
  ///
  /// In en, this message translates to:
  /// **'Start my own company'**
  String get startCompanyTitle;

  /// No description provided for @startCompanyIntro.
  ///
  /// In en, this message translates to:
  /// **'Your account becomes a company (fleet) account. The documents you already have are kept – you only add the company\'s and your cars\' documents. Movera then approves it like a new fleet.'**
  String get startCompanyIntro;

  /// No description provided for @startCompanyLeavesFleet.
  ///
  /// In en, this message translates to:
  /// **'You leave {fleet} and go offline. You can\'t go online until Movera approves your company.'**
  String startCompanyLeavesFleet(Object fleet);

  /// No description provided for @startCompanyConfirmQ.
  ///
  /// In en, this message translates to:
  /// **'Make your account a company account? Movera checks it before you can drive again.'**
  String get startCompanyConfirmQ;

  /// No description provided for @startCompanySend.
  ///
  /// In en, this message translates to:
  /// **'Send to Movera'**
  String get startCompanySend;

  /// No description provided for @startCompanySent.
  ///
  /// In en, this message translates to:
  /// **'Sent. Your company waits for Movera.'**
  String get startCompanySent;

  /// No description provided for @startCompanyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the company. Try again.'**
  String get startCompanyFailed;

  /// No description provided for @startCompanyAlreadyFleet.
  ///
  /// In en, this message translates to:
  /// **'Your account is already a company account.'**
  String get startCompanyAlreadyFleet;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Your account is being checked. We tell you when you can drive.'**
  String get holdAccountChecking;

  /// Contract v0.18.6 driverOffers.acceptCheck.texts.accepting (G4 decision 4).
  ///
  /// In en, this message translates to:
  /// **'Accepting…'**
  String get offerAccepting;

  /// Contract v0.18.6 driverOffers.acceptCheck.texts.gone (G4 decisions 4, 5).
  ///
  /// In en, this message translates to:
  /// **'Offer no longer available'**
  String get offerNoLongerAvailable;

  /// Contract v0.18.6 driverOffers.riderRating.texts.label (G4 decision 3).
  ///
  /// In en, this message translates to:
  /// **'Rider rating'**
  String get riderRatingLabel;

  /// G4 decision 3: the rider's rides when there is no rating to show.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 ride} other{{count} rides}}'**
  String riderRidesOnly(int count);

  /// Owner 2026-10-31 'new set offline message' (decisions/driver-g3.md): title of the offline card in the Home sheet.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get offlineCardTitle;

  /// Offline card reason: server job G3-R1 (contract driverHome.setOffline reason no_position, bell notice kind set_offline).
  ///
  /// In en, this message translates to:
  /// **'Your phone sent no position for {minutes} min'**
  String offlineReasonNoPosition(int minutes);

  /// Offline card reason: decision 3 (contract driverHome.setOffline reason app_restart).
  ///
  /// In en, this message translates to:
  /// **'The app was restarted while you were online'**
  String get offlineReasonAppRestart;

  /// Offline card reason: contract autoOffline (offers.autoOffline.missedExclusive, offer event driverOffline: true). Contract v0.18.120 (owner 2026-11-16): only Exclusive offers the driver let run out count, a decline never does; was 'You missed or declined {count} offers in a row'.
  ///
  /// In en, this message translates to:
  /// **'You let {count} Exclusive offers run out in a row'**
  String offlineReasonMissedOffers(int count);

  /// Offline card reason when the server does not say why.
  ///
  /// In en, this message translates to:
  /// **'Movera set you offline'**
  String get offlineReasonMovera;

  /// Offline card: runs the phone checks.
  ///
  /// In en, this message translates to:
  /// **'Check my phone'**
  String get offlineCheckPhone;

  /// Offline card: a check is running.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get offlineChecking;

  /// Offline card check line.
  ///
  /// In en, this message translates to:
  /// **'Location on and allowed'**
  String get offlineCheckLocation;

  /// Offline card check line.
  ///
  /// In en, this message translates to:
  /// **'Internet and Movera server'**
  String get offlineCheckInternet;

  /// Offline card check line.
  ///
  /// In en, this message translates to:
  /// **'Battery saver off'**
  String get offlineCheckBattery;

  /// Offline card check line.
  ///
  /// In en, this message translates to:
  /// **'Notifications allowed'**
  String get offlineCheckNotifications;

  /// Offline card: this phone or browser cannot tell.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be checked here'**
  String get offlineCheckUnknown;

  /// Offline card: blocked in the browser, which no button can open.
  ///
  /// In en, this message translates to:
  /// **'Allow it in the browser\'s site settings'**
  String get offlineCheckBrowser;

  /// Offline card fix action.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get offlineFixTurnOn;

  /// Offline card main button.
  ///
  /// In en, this message translates to:
  /// **'Go online'**
  String get offlineGoOnline;

  /// Contract v0.18.6 driverHome.setOffline.reasons.vehicle_blocked (owner 'Send the real reason'): the offline card's reason.
  ///
  /// In en, this message translates to:
  /// **'Your car cannot be used right now'**
  String get offlineReasonVehicleBlocked;

  /// Contract v0.18.6 driverHome.setOffline.reasons.fleet_removed (owner 'Send the real reason'): the offline card's reason.
  ///
  /// In en, this message translates to:
  /// **'You are no longer in a fleet'**
  String get offlineReasonFleetRemoved;

  /// Contract v0.18.6 driverHome.setOffline.reasons.account_status (owner 'Send the real reason'): the offline card's reason.
  ///
  /// In en, this message translates to:
  /// **'Your account is paused – contact Movera'**
  String get offlineReasonAccountStatus;

  /// G5 status item 3: the trip sheet button and Settings row that open the driver's trip settings (navigation app).
  ///
  /// In en, this message translates to:
  /// **'Trip settings'**
  String get tripSettings;

  /// Contract v0.18.7 pickupWaiting.pickupMove.texts.island (G5 status item 4): realtime kind pickup_moved.
  ///
  /// In en, this message translates to:
  /// **'Pickup moved'**
  String get pickupMovedIsland;

  /// Contract v0.18.7 pickupWaiting.runningTotal (G5 Q5): waiting.chargedSoFar while arrived.
  ///
  /// In en, this message translates to:
  /// **'Waiting charged so far: {amount}'**
  String waitingChargedSoFar(Object amount);

  /// No description provided for @liveDrivingLogsSoon.
  ///
  /// In en, this message translates to:
  /// **'Your online hours and rest times will show here once Movera counts them on the server. No example figures are shown.'**
  String get liveDrivingLogsSoon;

  /// No description provided for @livePromotionsSoon.
  ///
  /// In en, this message translates to:
  /// **'Campaigns are not connected to the app yet. Bonuses added to your trips show in your earnings.'**
  String get livePromotionsSoon;

  /// No description provided for @liveBankSoon.
  ///
  /// In en, this message translates to:
  /// **'Adding a payout account in the app is coming soon.'**
  String get liveBankSoon;

  /// No description provided for @livePinSoon.
  ///
  /// In en, this message translates to:
  /// **'Movera decides per area whether a PIN is asked at pickup. When it is, the app asks for the rider\'s code when you arrive.'**
  String get livePinSoon;

  /// No description provided for @liveAnalyticsSoon.
  ///
  /// In en, this message translates to:
  /// **'Your trip statistics will show here once Movera counts them on the server.'**
  String get liveAnalyticsSoon;

  /// Contract v0.18.14 driverHome.setOffline reason documents_expired: the offline card's reason.
  ///
  /// In en, this message translates to:
  /// **'A document has expired. Upload the new one to drive again.'**
  String get offlineReasonDocumentsExpired;

  /// Contract v0.18.14 positionMaxAge: arrive refused 409 position_stale even after a fresh fix.
  ///
  /// In en, this message translates to:
  /// **'Your position is too old – turn on location'**
  String get liveTripPositionStale;

  /// Fix job 5 (v0.18.33, owner Q7): the trip sheet card for the booked ride the driver holds next.
  ///
  /// In en, this message translates to:
  /// **'Next: booked ride at {time}'**
  String nextBookedRideAt(String time);

  /// Fix job 5: under the next booked ride card.
  ///
  /// In en, this message translates to:
  /// **'After this trip, drive to the pickup'**
  String get nextBookedRideHint;

  /// Fix job 5 (owner 2026-11-05): next trip card / popup after Complete.
  ///
  /// In en, this message translates to:
  /// **'Next: {rider} · after this trip'**
  String nextTripAfterThis(String rider);

  /// Fix job 5 (owner 2026-11-05): next trip card / popup after Complete.
  ///
  /// In en, this message translates to:
  /// **'Your next trip'**
  String get nextTripPopupTitle;

  /// Owner 2026-12-25: the start sheet over a ride (booked-ride-APPROVED.mp4, normal-ride-13.mp4).
  ///
  /// In en, this message translates to:
  /// **'{rider} is waiting'**
  String nextTripStartWaiting(String rider);

  /// Owner 2026-12-25: the start sheet over a ride (booked-ride-APPROVED.mp4, normal-ride-13.mp4).
  ///
  /// In en, this message translates to:
  /// **'{pickup}. Drive there now.'**
  String nextTripStartDrive(String pickup);

  /// Owner 2026-12-25: the start sheet over a ride (booked-ride-APPROVED.mp4, normal-ride-13.mp4).
  ///
  /// In en, this message translates to:
  /// **'Your booked ride · {time}'**
  String bookedStartSmall(String time);

  /// Owner 2026-12-25: the start sheet over a ride (booked-ride-APPROVED.mp4, normal-ride-13.mp4).
  ///
  /// In en, this message translates to:
  /// **'Time to drive to pickup'**
  String get bookedStartTitle;

  /// Owner 2026-12-25: the start sheet over a ride (booked-ride-APPROVED.mp4, normal-ride-13.mp4).
  ///
  /// In en, this message translates to:
  /// **'Cancel ride'**
  String get bookedStartCancel;

  /// Owner 2026-12-25: a reason on the start sheet of a booked ride (booked-ride-APPROVED.mp4).
  ///
  /// In en, this message translates to:
  /// **'I can\'t make it on time'**
  String get bookedStartLateReason;

  /// contract.json#bookedRide0_18_51.texts.beforePickup: label of the waiting timer while it counts down to a booked ride's pickup time.
  ///
  /// In en, this message translates to:
  /// **'Before the pickup time'**
  String get waitingBeforePickup;

  /// Contract v0.18.58 §80 (arrivedDistance.texts.driverFar): Collect cash sheet when the complete preview says earlyEnd; m = distanceToDropoffMeters formatted by formatEarlyEndDistance (owner 2026-11-25: km with one decimal, metres only under 100 m).
  ///
  /// In en, this message translates to:
  /// **'You are {m} from the destination – the trip ends early'**
  String arrivedFarWarning(String m);

  /// Contract v0.18.93 (contract.json#autoArrive.texts.driverPaused, job C9): wait bar while the server stopped the waiting clock (waiting.away); leave = terms.leaveMeters, arrive = terms.autoArriveMeters.
  ///
  /// In en, this message translates to:
  /// **'Waiting paused: you are more than {leave} m from the pickup. Drive back within {arrive} m to continue.'**
  String waitingPausedAway(int leave, int arrive);

  /// Contract v0.18.93 (contract.json#autoArrive.texts.noShowAway): the server refused the no-show with driver_away_from_pickup.
  ///
  /// In en, this message translates to:
  /// **'Drive back to the pickup before marking a no-show.'**
  String get noShowAwayFromPickup;

  /// Contract v0.18.93 round 2 (contract.json#autoArrive.texts.driverBack, supervisor M2): button under the paused note while the server stopped the waiting clock (waiting.away); the server counts the tap only within terms.leaveMeters.
  ///
  /// In en, this message translates to:
  /// **'I\'m back at the pickup'**
  String get waitingBackAtPickup;

  /// Ride check card: why it asks (contract onTrip.rideCheck.texts). Never a number.
  ///
  /// In en, this message translates to:
  /// **'The car has stopped for a long time.'**
  String get rcLineLongStop;

  /// Ride check card: why it asks (contract onTrip.rideCheck.texts). Never a number.
  ///
  /// In en, this message translates to:
  /// **'The car has left the route.'**
  String get rcLineOffRoute;

  /// Ride check card: why it asks (contract onTrip.rideCheck.texts). Never a number.
  ///
  /// In en, this message translates to:
  /// **'The ride ended far from the destination.'**
  String get rcLineDroppedFar;

  /// Ride check card: why it asks (contract onTrip.rideCheck.texts). Never a number.
  ///
  /// In en, this message translates to:
  /// **'The trip is taking longer than expected.'**
  String get rcLineLonger;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: the page could not be read (offline, server error).
  ///
  /// In en, this message translates to:
  /// **'The trip could not be loaded.'**
  String get tripDetailsCouldNotLoad;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: caption under the big amount and the bold summary row (the driver's earnings, tip excluded).
  ///
  /// In en, this message translates to:
  /// **'Your earnings'**
  String get tripDetailsYourEarnings;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: caption under the amount on a cancelled trip or a no-show.
  ///
  /// In en, this message translates to:
  /// **'Your earnings · cancellation fee'**
  String get tripDetailsYourEarningsCancelFee;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: band at the bottom of the map when the pickup never happened.
  ///
  /// In en, this message translates to:
  /// **'No ride'**
  String get tripDetailsNoRide;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: a route row; place = the street without number and the town (the exact address is hidden).
  ///
  /// In en, this message translates to:
  /// **'Near {place}'**
  String tripDetailsNear(String place);

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: grey line under the route rows.
  ///
  /// In en, this message translates to:
  /// **'The exact address is hidden for privacy'**
  String get tripDetailsPrivacyNote;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: the row that opens the money summary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get tripDetailsSummary;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details summary: what the passenger paid for the ride; method = the payment method name.
  ///
  /// In en, this message translates to:
  /// **'Passenger paid · {method}'**
  String tripDetailsPassengerPaid(String method);

  /// Trip details summary: as tripDetailsPassengerPaid, without the payment method (a cash ride where the rider's credit paid a part).
  ///
  /// In en, this message translates to:
  /// **'Passenger paid'**
  String get tripDetailsPassengerPaidOnly;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details summary: indented row, the base price; category = the ride category name.
  ///
  /// In en, this message translates to:
  /// **'Base price · {category}'**
  String tripDetailsBasePrice(String category);

  /// v0.18.226 P1c (owner 2026-12-16) Trip details summary: indented row, the extras of the price.
  ///
  /// In en, this message translates to:
  /// **'Extras'**
  String get tripDetailsExtras;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details summary: Movera's commission on the ride, shown with a minus.
  ///
  /// In en, this message translates to:
  /// **'Movera\'s fee'**
  String get tripDetailsMoveraFee;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details summary: the fee the rider was charged for a cancel or a no-show.
  ///
  /// In en, this message translates to:
  /// **'Cancellation fee'**
  String get tripDetailsCancelFee;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: row that opens a support message about this trip.
  ///
  /// In en, this message translates to:
  /// **'Get help with the trip'**
  String get tripDetailsGetHelp;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: underlined link that opens this trip's waybill.
  ///
  /// In en, this message translates to:
  /// **'Get waybill'**
  String get tripDetailsGetWaybill;

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: small grey line at the bottom.
  ///
  /// In en, this message translates to:
  /// **'Trip ID {id}'**
  String tripDetailsTripId(String id);

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: small grey line at the bottom; when = date and time the trip ended.
  ///
  /// In en, this message translates to:
  /// **'Ended {when}'**
  String tripDetailsEndedAt(String when);

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: small grey line at the bottom of a cancelled trip or no-show; when = date and time.
  ///
  /// In en, this message translates to:
  /// **'Cancelled {when}'**
  String tripDetailsCancelledAt(String when);

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: the trip's minutes in the map band.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String tripDetailsMinutes(int minutes);

  /// v0.18.226 P1c (owner 2026-12-16) Trip details: the driver's answer on the Ride check row.
  ///
  /// In en, this message translates to:
  /// **'Answer: {answer}'**
  String tripDetailsAnswer(String answer);

  /// No description provided for @docInsuranceLetter.
  ///
  /// In en, this message translates to:
  /// **'Insurance letter'**
  String get docInsuranceLetter;

  /// No description provided for @docTaxiDriverLicense.
  ///
  /// In en, this message translates to:
  /// **'Taxi driver license'**
  String get docTaxiDriverLicense;

  /// No description provided for @docTaxiLicenseShort.
  ///
  /// In en, this message translates to:
  /// **'Taxi license'**
  String get docTaxiLicenseShort;

  /// No description provided for @docRegistrationCertificate.
  ///
  /// In en, this message translates to:
  /// **'Registration certificate'**
  String get docRegistrationCertificate;

  /// No description provided for @docRegistrationShort.
  ///
  /// In en, this message translates to:
  /// **'Registration'**
  String get docRegistrationShort;

  /// No description provided for @docDriversLicense.
  ///
  /// In en, this message translates to:
  /// **'Driver\'s License'**
  String get docDriversLicense;

  /// No description provided for @docVehicleVerification.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Verification'**
  String get docVehicleVerification;

  /// No description provided for @docDriversId.
  ///
  /// In en, this message translates to:
  /// **'Driver\'s ID'**
  String get docDriversId;

  /// No description provided for @docExpiredCantGoOnline.
  ///
  /// In en, this message translates to:
  /// **'Expired · You can’t go online'**
  String get docExpiredCantGoOnline;

  /// No description provided for @docExpiresWhenDate.
  ///
  /// In en, this message translates to:
  /// **'Expires {when} · {date}'**
  String docExpiresWhenDate(String when, String date);

  /// No description provided for @docNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New {title}'**
  String docNewTitle(String title);

  /// No description provided for @docTakeClearPhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a clear photo of the whole document. Movera checks it before it counts.'**
  String get docTakeClearPhoto;

  /// No description provided for @docSendNew.
  ///
  /// In en, this message translates to:
  /// **'Send new document'**
  String get docSendNew;

  /// No description provided for @docDemoNoFileLeaves.
  ///
  /// In en, this message translates to:
  /// **'Demo: no file leaves the phone.'**
  String get docDemoNoFileLeaves;

  /// No description provided for @docSentForReview.
  ///
  /// In en, this message translates to:
  /// **'Sent for review'**
  String get docSentForReview;

  /// No description provided for @docTitleExpired.
  ///
  /// In en, this message translates to:
  /// **'{title} expired'**
  String docTitleExpired(String title);

  /// No description provided for @docNewInReviewGoOnlineWhenApproved.
  ///
  /// In en, this message translates to:
  /// **'Your new document is in review. You can go online when Movera approves it.'**
  String get docNewInReviewGoOnlineWhenApproved;

  /// No description provided for @docUploadNewGoOnlineWhenApproved.
  ///
  /// In en, this message translates to:
  /// **'Upload a new one. You can go online when Movera approves it.'**
  String get docUploadNewGoOnlineWhenApproved;

  /// No description provided for @docTermsAndConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms and Conditions'**
  String get docTermsAndConditions;

  /// Owner 2026-12-25 (virtual-session-waiting.png): the short name of the virtual information session.
  ///
  /// In en, this message translates to:
  /// **'Virtual session'**
  String get docVirtualSession;

  /// Owner 2026-12-25 (virtual-session-waiting.png): the virtual session until Movera approves it.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval'**
  String get docWaitingForApproval;

  /// No description provided for @docVirtualInfoSession.
  ///
  /// In en, this message translates to:
  /// **'Virtual information session'**
  String get docVirtualInfoSession;

  /// No description provided for @docDriversLicenseLower.
  ///
  /// In en, this message translates to:
  /// **'Driver’s license'**
  String get docDriversLicenseLower;

  /// No description provided for @docProfilePhoto.
  ///
  /// In en, this message translates to:
  /// **'Profile photo'**
  String get docProfilePhoto;

  /// No description provided for @docCompanyRegistration.
  ///
  /// In en, this message translates to:
  /// **'Company registration'**
  String get docCompanyRegistration;

  /// No description provided for @docCompanyRegistrationNote.
  ///
  /// In en, this message translates to:
  /// **'Bolagsverket or Skatteverket extract. Not needed with a Fleet Partner.'**
  String get docCompanyRegistrationNote;

  /// No description provided for @docTaxiTrafficPermit.
  ///
  /// In en, this message translates to:
  /// **'Taxi traffic permit'**
  String get docTaxiTrafficPermit;

  /// No description provided for @docTaxSettings.
  ///
  /// In en, this message translates to:
  /// **'Tax settings'**
  String get docTaxSettings;

  /// No description provided for @docBankStatement.
  ///
  /// In en, this message translates to:
  /// **'Bank statement'**
  String get docBankStatement;

  /// No description provided for @docFrontPage.
  ///
  /// In en, this message translates to:
  /// **'Front page'**
  String get docFrontPage;

  /// No description provided for @docStockholmTrips.
  ///
  /// In en, this message translates to:
  /// **'Stockholm · Trips'**
  String get docStockholmTrips;

  /// No description provided for @docEarnAnywhereSweden.
  ///
  /// In en, this message translates to:
  /// **'Earn anywhere in Sweden'**
  String get docEarnAnywhereSweden;

  /// No description provided for @docSampleListNotice.
  ///
  /// In en, this message translates to:
  /// **'Sample list · Sending these documents is not available in the app yet. Nothing here was uploaded or reviewed.'**
  String get docSampleListNotice;

  /// No description provided for @docApprovedOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{approved} of {total} approved'**
  String docApprovedOfTotal(int approved, int total);

  /// No description provided for @docLeftCount.
  ///
  /// In en, this message translates to:
  /// **'{count} left'**
  String docLeftCount(int count);

  /// No description provided for @docPreviewNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available yet — sample page. Sending this document is not part of the app yet. No document was uploaded or reviewed.'**
  String get docPreviewNotAvailable;

  /// No description provided for @vehCouldNotLoadDrafts.
  ///
  /// In en, this message translates to:
  /// **'Could not load local vehicle drafts — Retry'**
  String get vehCouldNotLoadDrafts;

  /// No description provided for @vehLocalDraftsNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Local vehicle drafts — not activated or verified'**
  String get vehLocalDraftsNotVerified;

  /// No description provided for @vehTripsOnly.
  ///
  /// In en, this message translates to:
  /// **'Trips only'**
  String get vehTripsOnly;

  /// No description provided for @vehManageVehicles.
  ///
  /// In en, this message translates to:
  /// **'Manage vehicles'**
  String get vehManageVehicles;

  /// No description provided for @vehExploreOpportunities.
  ///
  /// In en, this message translates to:
  /// **'Explore vehicle opportunities'**
  String get vehExploreOpportunities;

  /// No description provided for @vehConnectFleetPartner.
  ///
  /// In en, this message translates to:
  /// **'Connect with a fleet partner or browse rental or purchase offers if you need another vehicle.'**
  String get vehConnectFleetPartner;

  /// No description provided for @vehCouldNotSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Could not save local vehicle draft. Retry.'**
  String get vehCouldNotSaveDraft;

  /// No description provided for @vehRequirements.
  ///
  /// In en, this message translates to:
  /// **'Vehicle requirements'**
  String get vehRequirements;

  /// No description provided for @vehRequirementsBody.
  ///
  /// In en, this message translates to:
  /// **'To drive with Movera, you need a vehicle that is 1990 or newer, and not salvaged.'**
  String get vehRequirementsBody;

  /// No description provided for @vehEnterInformation.
  ///
  /// In en, this message translates to:
  /// **'Enter your vehicle information'**
  String get vehEnterInformation;

  /// No description provided for @vehPhotoCouldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Photo could not be saved locally. Retry.'**
  String get vehPhotoCouldNotSave;

  /// No description provided for @vehRemoveDraftQ.
  ///
  /// In en, this message translates to:
  /// **'Remove local vehicle draft?'**
  String get vehRemoveDraftQ;

  /// No description provided for @vehRemovesNameAndPhotos.
  ///
  /// In en, this message translates to:
  /// **'This removes {name} and its saved document photos from this device.'**
  String vehRemovesNameAndPhotos(String name);

  /// No description provided for @vehKeepVehicle.
  ///
  /// In en, this message translates to:
  /// **'Keep vehicle'**
  String get vehKeepVehicle;

  /// No description provided for @vehRemoveVehicle.
  ///
  /// In en, this message translates to:
  /// **'Remove vehicle'**
  String get vehRemoveVehicle;

  /// No description provided for @vehCouldNotRemoveDraft.
  ///
  /// In en, this message translates to:
  /// **'Could not remove local draft. Retry.'**
  String get vehCouldNotRemoveDraft;

  /// No description provided for @vehPhotosStayOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Document photos stay on this device. No upload or verification service is connected.'**
  String get vehPhotosStayOnDevice;

  /// No description provided for @vehCouldNotLoadDocuments.
  ///
  /// In en, this message translates to:
  /// **'Could not load local vehicle documents.'**
  String get vehCouldNotLoadDocuments;

  /// No description provided for @vehDraftNoLongerAvailable.
  ///
  /// In en, this message translates to:
  /// **'This local vehicle draft is no longer available.'**
  String get vehDraftNoLongerAvailable;

  /// No description provided for @vehRegistrationCertFront.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Registration Certificate (Front Page)'**
  String get vehRegistrationCertFront;

  /// No description provided for @vehSavedLocallyNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Saved locally — not verified'**
  String get vehSavedLocallyNotVerified;

  /// No description provided for @vehRecommendedNextStep.
  ///
  /// In en, this message translates to:
  /// **'Recommended next step'**
  String get vehRecommendedNextStep;

  /// No description provided for @vehTakePhotoRegistration.
  ///
  /// In en, this message translates to:
  /// **'Take a photo of your Vehicle Registration Certificate (Front Page)'**
  String get vehTakePhotoRegistration;

  /// No description provided for @vehDocBlueBlackWhite.
  ///
  /// In en, this message translates to:
  /// **'The document should be blue, black and white.'**
  String get vehDocBlueBlackWhite;

  /// No description provided for @vehAllFourCorners.
  ///
  /// In en, this message translates to:
  /// **'All four corners are visible.'**
  String get vehAllFourCorners;

  /// No description provided for @vehInsuranceLetter.
  ///
  /// In en, this message translates to:
  /// **'Insurance Letter'**
  String get vehInsuranceLetter;

  /// No description provided for @vehTakePhotoInsurance.
  ///
  /// In en, this message translates to:
  /// **'Take a photo of your Insurance Letter'**
  String get vehTakePhotoInsurance;

  /// No description provided for @vehInsuranceShowsTaxi.
  ///
  /// In en, this message translates to:
  /// **'The document shows the car’s registration number and that it is registered as a taxi.'**
  String get vehInsuranceShowsTaxi;

  /// No description provided for @vehInsuranceDatesVisible.
  ///
  /// In en, this message translates to:
  /// **'The start and end dates of the insurance are visible.'**
  String get vehInsuranceDatesVisible;

  /// No description provided for @vehSavedPhotoCannotDisplay.
  ///
  /// In en, this message translates to:
  /// **'Saved photo cannot be displayed. Retake this document photo.'**
  String get vehSavedPhotoCannotDisplay;

  /// No description provided for @vehPhotoTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Photo is too large to keep on this device. Retake it closer and with less detail.'**
  String get vehPhotoTooLarge;

  /// No description provided for @vehCameraNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Camera is not available in this preview.'**
  String get vehCameraNotAvailable;

  /// No description provided for @vehBeforeSavingCheck.
  ///
  /// In en, this message translates to:
  /// **'Before saving the local photo, check the following:'**
  String get vehBeforeSavingCheck;

  /// No description provided for @plateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Plate unavailable'**
  String get plateUnavailable;

  /// No description provided for @colorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colorRed;

  /// No description provided for @colorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorBlue;

  /// No description provided for @colorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colorGreen;

  /// No description provided for @colorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colorBlack;

  /// No description provided for @colorWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get colorWhite;

  /// No description provided for @colorGray.
  ///
  /// In en, this message translates to:
  /// **'Gray'**
  String get colorGray;

  /// No description provided for @colorSilver.
  ///
  /// In en, this message translates to:
  /// **'Silver'**
  String get colorSilver;

  /// No description provided for @colorYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get colorYellow;

  /// No description provided for @colorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get colorOrange;

  /// No description provided for @colorBrown.
  ///
  /// In en, this message translates to:
  /// **'Brown'**
  String get colorBrown;

  /// No description provided for @colorPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get colorPurple;

  /// No description provided for @colorPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get colorPink;

  /// No description provided for @docYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get docYou;

  /// No description provided for @docCompany.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get docCompany;

  /// No description provided for @docCar.
  ///
  /// In en, this message translates to:
  /// **'Car {plate}'**
  String docCar(Object plate);

  /// No description provided for @docMoveraBooks.
  ///
  /// In en, this message translates to:
  /// **'Movera books this with you'**
  String get docMoveraBooks;

  /// No description provided for @docTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get docTakePhoto;

  /// No description provided for @docChoosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get docChoosePhoto;

  /// No description provided for @docChoosePdf.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF'**
  String get docChoosePdf;

  /// No description provided for @docUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get docUploading;

  /// No description provided for @docUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded. Movera checks it.'**
  String get docUploaded;

  /// No description provided for @docUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t upload. Try again.'**
  String get docUploadFailed;

  /// No description provided for @docFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is larger than 10 MB.'**
  String get docFileTooLarge;

  /// No description provided for @docUnsupportedFile.
  ///
  /// In en, this message translates to:
  /// **'Send a JPEG, PNG, HEIC or PDF.'**
  String get docUnsupportedFile;

  /// No description provided for @docEmptyFile.
  ///
  /// In en, this message translates to:
  /// **'The file is empty.'**
  String get docEmptyFile;

  /// No description provided for @docTypeNotAccepted.
  ///
  /// In en, this message translates to:
  /// **'This document can’t be uploaded here.'**
  String get docTypeNotAccepted;

  /// No description provided for @docCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load your documents.'**
  String get docCouldNotLoad;

  /// No description provided for @docNoneYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing to upload yet.'**
  String get docNoneYet;

  /// No description provided for @docUploadNew.
  ///
  /// In en, this message translates to:
  /// **'Upload a new one'**
  String get docUploadNew;

  /// No description provided for @vehStatusBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get vehStatusBlocked;

  /// No description provided for @vehDocumentsOnDocs.
  ///
  /// In en, this message translates to:
  /// **'Upload the car’s documents under Documents.'**
  String get vehDocumentsOnDocs;

  /// No description provided for @docChooseHow.
  ///
  /// In en, this message translates to:
  /// **'How do you want to add it?'**
  String get docChooseHow;

  /// No description provided for @vehDocsMissingCantDrive.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be driven – upload documents'**
  String get vehDocsMissingCantDrive;

  /// No description provided for @docOpenGuide.
  ///
  /// In en, this message translates to:
  /// **'Open the guide and upload'**
  String get docOpenGuide;

  /// No description provided for @docExpiresOnNote.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String docExpiresOnNote(Object date);

  /// No description provided for @carFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get carFuel;

  /// No description provided for @carTypesFitHint.
  ///
  /// In en, this message translates to:
  /// **'Only the car types this car fits are shown (Movera\'s rules for {country}).'**
  String carTypesFitHint(Object country);

  /// No description provided for @carTypesEnterFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter the year, seats and fuel to see the car types.'**
  String get carTypesEnterFirst;

  /// No description provided for @carNoTypeFits.
  ///
  /// In en, this message translates to:
  /// **'This car fits no car type. Check the year, seats and fuel.'**
  String get carNoTypeFits;

  /// No description provided for @carRulesCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load Movera\'s car rules.'**
  String get carRulesCouldNotLoad;

  /// No description provided for @carCategoryNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'This car does not fit one of the chosen car types.'**
  String get carCategoryNotAllowed;

  /// No description provided for @carPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos of the car'**
  String get carPhotosTitle;

  /// No description provided for @carPhotosIntro.
  ///
  /// In en, this message translates to:
  /// **'Movera needs these 4 photos of {car} before it can be driven.'**
  String carPhotosIntro(Object car);

  /// No description provided for @carPhotosDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get carPhotosDone;

  /// No description provided for @vehNotApprovedCantDrive.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be driven – Movera has not approved this car yet'**
  String get vehNotApprovedCantDrive;

  /// No description provided for @vehDocsMissingOwnerUploads.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be driven – the fleet owner must finish its documents'**
  String get vehDocsMissingOwnerUploads;

  /// No description provided for @docFleetOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the fleet owner can upload or open car documents.'**
  String get docFleetOwnerOnly;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'Booster Seat is an extra: also choose a ride type.'**
  String get carExtraNeedsRide;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'This car does not meet Movera’s rules:'**
  String get carRulesNotMet;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'{category}: {problem}'**
  String carProblemLine(Object category, Object problem);

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'The car'**
  String get carWholeCar;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'the car is too old for Movera'**
  String get carProblemYearTooOld;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'the car must be from {year} or later'**
  String carProblemYearTooOldBase(int year);

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'not offered in this country'**
  String get carProblemCategoryOff;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'too few seats'**
  String get carProblemTooFewSeats;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'this fuel is not allowed'**
  String get carProblemFuelNotAllowed;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'choose the fuel'**
  String get carProblemFuelRequired;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'only together with a ride type'**
  String get carProblemExtraNeedsRide;

  /// Contract v0.18.3 driver group 2 re-check (owner 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'does not fit'**
  String get carProblemOther;

  /// Contract v0.18.5 documents.upload.contentCheck (G2-D5.2).
  ///
  /// In en, this message translates to:
  /// **'This file is not a photo or PDF'**
  String get docInvalidFileContent;

  /// Contract v0.18.5 documentExpiry (G2-D5.8).
  ///
  /// In en, this message translates to:
  /// **'Check the end date'**
  String get docExpiryTooFar;

  /// Contract v0.18.5 documentRenewal (G2-D1).
  ///
  /// In en, this message translates to:
  /// **'New document waiting for review'**
  String get docRenewalWaiting;

  /// Contract v0.18.5 documentRenewal (G2-D1).
  ///
  /// In en, this message translates to:
  /// **'New document rejected'**
  String get docRenewalRejected;

  /// Contract v0.18.5 vehicleRules.categoriesByAdmin (G2-D5.3).
  ///
  /// In en, this message translates to:
  /// **'Movera chooses the ride types when it approves the car.'**
  String get carTypesByMovera;

  /// Payout card: rides plus tips of the week.
  ///
  /// In en, this message translates to:
  /// **'Rides and tips'**
  String get payoutRidesAndTips;

  /// Payout: disputes, bonuses and corrections from Movera.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get payoutOther;

  /// Payout amount of a waiting week.
  ///
  /// In en, this message translates to:
  /// **'To be paid'**
  String get payoutToBePaid;

  /// Payout amount of a paid week.
  ///
  /// In en, this message translates to:
  /// **'Paid out'**
  String get payoutPaidOut;

  /// Week detail: rides.
  ///
  /// In en, this message translates to:
  /// **'Rides'**
  String get payoutRides;

  /// Week detail: tips.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get payoutTips;

  /// Week detail: cash he already got in the car.
  ///
  /// In en, this message translates to:
  /// **'Cash received'**
  String get payoutCashReceived;

  /// Week detail: his debt of the week, settled by the payout.
  ///
  /// In en, this message translates to:
  /// **'You owe Movera · settled'**
  String get payoutDebtSettled;

  /// Week detail: his debt, more than the payout, carried to next week.
  ///
  /// In en, this message translates to:
  /// **'You owe Movera · moved to next week'**
  String get payoutDebtCarried;

  /// Week detail: last week's debt taken from this payout.
  ///
  /// In en, this message translates to:
  /// **'Debt to Movera (last week)'**
  String get payoutDebtFromLastWeek;

  /// Week detail: status card title.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get payoutStatus;

  /// Week detail: Movera's part.
  ///
  /// In en, this message translates to:
  /// **'Movera\'s fee'**
  String get payoutMoveraFee;

  /// Other item type: a lost card dispute.
  ///
  /// In en, this message translates to:
  /// **'Dispute'**
  String get payoutAdjDispute;

  /// Other item type: a bonus.
  ///
  /// In en, this message translates to:
  /// **'Bonus'**
  String get payoutAdjBonus;

  /// Other item type: a correction by Movera.
  ///
  /// In en, this message translates to:
  /// **'Correction'**
  String get payoutAdjCorrection;

  /// Week detail footnote.
  ///
  /// In en, this message translates to:
  /// **'Cash received is money you already got in the car. Other is disputes, bonuses and other corrections from Movera.'**
  String get payoutDetailFootnote;

  /// Week detail: arrow to the older week.
  ///
  /// In en, this message translates to:
  /// **'Previous week'**
  String get payoutPrevWeek;

  /// Week detail: arrow to the newer week.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get payoutNextWeek;

  /// Payout status chip of a waiting week; date = weekday day month.
  ///
  /// In en, this message translates to:
  /// **'Waiting · {date}'**
  String payoutChipPending(String date);

  /// Payout status chip of a paid week.
  ///
  /// In en, this message translates to:
  /// **'Paid {date}'**
  String payoutChipPaid(String date);

  /// Other item: the trip it is about.
  ///
  /// In en, this message translates to:
  /// **'trip {date}'**
  String payoutAdjTrip(String date);

  /// Week detail: when a waiting payout is paid.
  ///
  /// In en, this message translates to:
  /// **'Paid to your bank account {date}.'**
  String payoutDueNote(String date);

  /// Week detail: when a paid payout was sent.
  ///
  /// In en, this message translates to:
  /// **'Sent to your bank account {date}.'**
  String payoutPaidNote(String date);

  /// Week detail: number of trips.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 trip} other{{count} trips}}'**
  String payoutTripCount(int count);

  /// Week detail: the part of a paid payout's transfer still held out (an open dispute or money not yet settled); it is sent in a later transfer.
  ///
  /// In en, this message translates to:
  /// **'Held, sent later: {amount}'**
  String payoutHeldSentLater(String amount);

  /// Week detail: the part of a paid payout's transfer that was held out and has since been sent in a later transfer.
  ///
  /// In en, this message translates to:
  /// **'Sent later: {amount}'**
  String payoutSentLater(String amount);

  /// The waybill: the head over the trip number, time, places and fare.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get waybillTrip;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement.
  ///
  /// In en, this message translates to:
  /// **'Year statement'**
  String get yearStatementTitle;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. contract driverIncomeYear.texts.reported.
  ///
  /// In en, this message translates to:
  /// **'What Movera reports to the tax office for {year}'**
  String yearStatementReported(int year);

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. texts.empty.
  ///
  /// In en, this message translates to:
  /// **'No earnings in this year.'**
  String get yearStatementEmpty;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. texts.tooBig.
  ///
  /// In en, this message translates to:
  /// **'Too many trips to show at once. Pick a month.'**
  String get yearStatementTooBig;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement.
  ///
  /// In en, this message translates to:
  /// **'The year statement could not be loaded.'**
  String get yearStatementUnavailable;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement.
  ///
  /// In en, this message translates to:
  /// **'{count} rides'**
  String yearStatementRides(int count);

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. netEarnings (the DAC7 amount).
  ///
  /// In en, this message translates to:
  /// **'Earnings'**
  String get yearStatementEarnings;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. grossFares.
  ///
  /// In en, this message translates to:
  /// **'Fares'**
  String get yearStatementFares;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. moveraCommission.
  ///
  /// In en, this message translates to:
  /// **'Movera\'s fee'**
  String get yearStatementCommission;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get yearStatementTips;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement.
  ///
  /// In en, this message translates to:
  /// **'Bonuses'**
  String get yearStatementBonuses;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. cashCollectedByDriver.
  ///
  /// In en, this message translates to:
  /// **'Cash in the car'**
  String get yearStatementCash;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. paidOutByMovera.
  ///
  /// In en, this message translates to:
  /// **'Paid out by Movera'**
  String get yearStatementPaidOut;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. ownPartOnly: a fleet driver who does not own the fleet sees only his own money.
  ///
  /// In en, this message translates to:
  /// **'Your own part of {company}'**
  String yearStatementOwnPart(String company);

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. a line with no trip.
  ///
  /// In en, this message translates to:
  /// **'Bonus campaign'**
  String get yearStatementBonusLine;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. the share button.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get yearStatementShare;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. the year picker.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get yearStatementYear;

  /// v0.18.153 P29 contract.json#driverIncomeYear (DAC7): Earnings › Year statement. the Wallet tile that opens the screen.
  ///
  /// In en, this message translates to:
  /// **'Year statement for the tax office'**
  String get yearStatementOpen;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr', 'sv'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
    case 'sv':
      return AppLocalizationsSv();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
