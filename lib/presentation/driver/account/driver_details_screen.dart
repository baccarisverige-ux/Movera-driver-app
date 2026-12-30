import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/widgets/country_flag.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/account/driver_country_screen.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/details_draft.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/account/org_number.dart';
import 'package:movera/core/auth/otp_challenge.dart';
import 'package:movera/core/auth/phone_country.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/driver_onboarding_rules.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/auth/driver_sign_out.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/account/details_pickers.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_scaffold.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Step 3 of the sign-in (round 4b): the details Movera needs once
/// (contract v0.5.3 §14, `POST /driver/onboarding`), on one scrollable
/// screen under the same head as steps 1 and 2 (wordmark, "Driver",
/// headline). Name, date of birth, e-mail, country (a picker with flags),
/// city and language (pickers), the account type (a driver who works for
/// a fleet, or a fleet with its company), an optional fleet request, and
/// the terms.
///
/// Round 4b additions: the phone is shown read-only; Apple / Google
/// prefill the names and e-mail (editable); picking the language switches
/// the app at once; the company number is checked per country; a draft is
/// kept on the phone while the app is closed; Back opens the country step
/// (Log out signs out);
/// and Profile opens the same screen in [editing] mode while the account
/// is on hold (a resend replaces the details).
class DriverDetailsScreen extends StatefulWidget {
  const DriverDetailsScreen({
    super.key,
    required this.account,
    required this.onDone,
    this.clock,
    this.phone,
    this.prefill,
    this.editing = false,
    this.onBack,
    this.draft,
  });

  final DriverAccountSession account;

  /// Called once the server took the details: opens the app (or pops,
  /// when [editing]).
  final void Function(BuildContext context) onDone;

  /// Today, for the age check (tests).
  final DateTime Function()? clock;

  /// The number the session was opened with (E.164), shown read-only.
  final String? phone;

  /// What Apple / Google gave: names and e-mail, all editable.
  final ProviderLink? prefill;

  /// Profile › Your details while the account is on hold: Back pops, the
  /// fields start from the account.
  final bool editing;

  /// What Back does; null in the sign-in flow: the country step.
  final VoidCallback? onBack;

  /// The draft store (tests hand in one over a memory settings store).
  final DetailsDraft? draft;

  @override
  State<DriverDetailsScreen> createState() => _DriverDetailsScreenState();
}

class _DriverDetailsScreenState extends State<DriverDetailsScreen> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _dateOfBirth = TextEditingController();
  final _email = TextEditingController();
  final _companyName = TextEditingController();
  final _orgNumber = TextEditingController();
  final _companyAddress = TextEditingController();
  final _joinCode = TextEditingController();
  final _joinOwner = TextEditingController();
  final _joinEmail = TextEditingController();

  late String _country;
  String? _cityId;
  late String _language;
  String _accountType = 'driver';
  bool _joinOpen = false;
  bool _busy = false;
  bool _leaving = false;
  final Map<DetailsField, String> _errors = {};
  String? _formError;
  late final DetailsDraft _draft = widget.draft ?? DetailsDraft();

  /// The confirmed phone: the sign-in's, else the one kept in the draft
  /// (R10, owner 2026-10-30: the row stays after the app is reloaded).
  late String? _phone = widget.phone;
  bool _restored = false;

  /// Owner 2026-11-25: a field was edited (Back asks before leaving).
  bool _edited = false;

  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  List<TextEditingController> get _controllers => [
    _firstName,
    _lastName,
    _dateOfBirth,
    _email,
    _companyName,
    _orgNumber,
    _companyAddress,
    _joinCode,
    _joinOwner,
    _joinEmail,
  ];

  @override
  void initState() {
    super.initState();
    final account = widget.account.account;
    final market = DriverAccountRules.current.country;
    _country = account?.country ?? (_open(market) ? market : 'SE');
    _cityId = account?.cityId ?? _onlyCity(_country);
    _language = account?.language ?? DriverAppTexts.language;
    if (!DriverLanguage.supported.contains(_language)) _language = 'en';
    _accountType = account?.accountType ?? 'driver';
    final prefill = widget.prefill;
    String? known(String? value) =>
        value != null && value.trim().isNotEmpty ? value : null;
    _firstName.text = known(account?.firstName) ?? prefill?.firstName ?? '';
    _lastName.text = known(account?.lastName) ?? prefill?.lastName ?? '';
    _dateOfBirth.text = account?.dateOfBirth ?? '';
    _email.text = known(account?.email) ?? prefill?.email ?? '';
    for (final controller in _controllers) {
      controller.addListener(_changed);
    }
    // A sign-up that was interrupted: what was typed comes back. An
    // account that already has details (editing) starts from them.
    if (!widget.editing &&
        !(account?.canSendDetails == true &&
            account?.accountStatus == 'on_hold')) {
      unawaited(_restoreDraft());
    } else {
      _restored = true;
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    // The last keystrokes, before the screen goes.
    unawaited(_draft.flush());
    _draft.dispose();
    super.dispose();
  }

  static bool _open(String country) => DriverOnboardingRules.isOpen(country);

  static String? _onlyCity(String country) {
    final cities = DriverOnboardingRules.citiesOf(country);
    return cities.length == 1 ? cities.single.cityId : null;
  }

  Future<void> _restoreDraft() async {
    final saved = await _draft.restore();
    if (!mounted) return;
    String? text(String key) {
      final value = saved[key];
      return value is String && value.trim().isNotEmpty ? value : null;
    }

    setState(() {
      // The provider's names and e-mail are fresher than an old draft of
      // the same person; an empty field takes the draft.
      void fill(TextEditingController c, String key) {
        if (c.text.trim().isEmpty) c.text = text(key) ?? '';
      }

      fill(_firstName, 'firstName');
      fill(_lastName, 'lastName');
      fill(_dateOfBirth, 'dateOfBirth');
      fill(_email, 'email');
      fill(_companyName, 'companyName');
      fill(_orgNumber, 'orgNumber');
      fill(_companyAddress, 'companyAddress');
      fill(_joinCode, 'joinCode');
      fill(_joinOwner, 'joinOwner');
      fill(_joinEmail, 'joinEmail');
      final country = text('country');
      // Review #686 (MUST): the country saved by the step (the account)
      // wins over an older draft's.
      final stepCountry = widget.account.account?.country;
      if (country != null &&
          _open(country) &&
          (stepCountry == null ||
              stepCountry.isEmpty ||
              stepCountry == country)) {
        _country = country;
        _cityId = _onlyCity(country);
      }
      final city = text('cityId');
      if (city != null && _citiesOf(_country).any((c) => c.cityId == city)) {
        _cityId = city;
      }
      final type = text('accountType');
      if (type != null && DriverOnboardingRules.accountTypes.contains(type)) {
        _accountType = type;
      }
      _joinOpen = saved['joinOpen'] == true;
      _phone ??= text('phone');
      _restored = true;
    });
    // Keep the confirmed phone for a reload of this step.
    if (widget.phone != null) _saveDraft();
  }

  static List<OnboardingCity> _citiesOf(String country) =>
      DriverOnboardingRules.citiesOf(country);

  /// A field changed: the errors go, the draft is saved.
  void _changed() {
    if (_restored) _edited = true;
    if (_errors.isNotEmpty || _formError != null) {
      setState(() {
        _errors.clear();
        _formError = null;
      });
    }
    _saveDraft();
  }

  void _saveDraft() {
    if (!_restored || widget.editing) return;
    _draft.save({
      'firstName': _firstName.text,
      'lastName': _lastName.text,
      'dateOfBirth': _dateOfBirth.text,
      'email': _email.text,
      'country': _country,
      'cityId': _cityId,
      'language': _language,
      'accountType': _accountType,
      'companyName': _companyName.text,
      'orgNumber': _orgNumber.text,
      'companyAddress': _companyAddress.text,
      'joinOpen': _joinOpen,
      'joinCode': _joinCode.text,
      'joinOwner': _joinOwner.text,
      'joinEmail': _joinEmail.text,
      'phone': _phone,
    });
  }

  /// v0.18.162 (`driverCountryFirst`): the country was picked at the step
  /// before this form and is shown read-only; tapping it opens the same
  /// step again (saved by the server) while the account is not approved.
  Future<void> _pickCountry() async {
    if (!(widget.account.account?.canSendDetails ?? false)) return;
    final picked = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => driverCountryScreen(
          account: widget.account,
          selected: _country,
          onDone: (context, saved) => Navigator.of(context).pop(saved.country),
        ),
      ),
    );
    if (picked == null || !mounted || !_open(picked)) return;
    setState(() {
      _country = picked;
      _cityId = _onlyCity(picked);
      _errors.remove(DetailsField.country);
      _errors.remove(DetailsField.city);
      _errors.remove(DetailsField.company);
    });
    _saveDraft();
  }

  Future<void> _pickCity() async {
    final picked = await showDetailsCityPicker(
      context,
      country: _country,
      selected: _cityId,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _cityId = picked;
      _errors.remove(DetailsField.city);
    });
    _saveDraft();
  }

  /// The language the app speaks from now on, and the one saved with the
  /// details (the app opens in it on every phone).
  Future<void> _pickLanguage() async {
    final picked = await showDetailsLanguagePicker(
      context,
      selected: _language,
    );
    if (picked == null || !mounted || picked == _language) return;
    setState(() => _language = picked);
    _saveDraft();
    unawaited(DriverLanguage.choose(picked).catchError((_) {}));
  }

  Future<void> _pickDate() async {
    final now = (widget.clock ?? DateTime.now)();
    final typed = DateTime.tryParse(_dateOfBirth.text.trim());
    final picked = await showDatePicker(
      context: context,
      initialDate: typed ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
      helpText: tr.acctDateOfBirth,
    );
    if (picked == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    _dateOfBirth.text =
        '${picked.year}-${two(picked.month)}-${two(picked.day)}';
  }

  DateTime? get _birthDate {
    final text = _dateOfBirth.text.trim();
    if (!_datePattern.hasMatch(text)) return null;
    final date = DateTime.tryParse(text);
    if (date == null) return null;
    // `DateTime.parse` rolls 2000-02-31 over; refuse such dates.
    final parts = text.split('-').map(int.parse).toList();
    if (date.month != parts[1] || date.day != parts[2]) return null;
    // R10: a real birth date (not 0990-05-05 nor one in the future).
    final now = (widget.clock ?? DateTime.now)();
    if (date.year < now.year - 120 || date.isAfter(now)) return null;
    return date;
  }

  bool get _joinFilled =>
      _joinCode.text.trim().isNotEmpty ||
      _joinOwner.text.trim().isNotEmpty ||
      _joinEmail.text.trim().isNotEmpty;

  /// Client-side checks: the same rules the server applies, so the driver
  /// sees them under the field before a round trip.
  bool _validate() {
    final errors = <DetailsField, String>{};
    if (_firstName.text.trim().isEmpty) {
      errors[DetailsField.firstName] = tr.acctRequired;
    }
    if (_lastName.text.trim().isEmpty) {
      errors[DetailsField.lastName] = tr.acctRequired;
    }
    final birth = _birthDate;
    if (_dateOfBirth.text.trim().isEmpty) {
      errors[DetailsField.dateOfBirth] = tr.acctRequired;
    } else if (birth == null) {
      errors[DetailsField.dateOfBirth] = tr.acctInvalidDate;
    } else if (DriverOnboardingRules.ageAt(
          birth,
          (widget.clock ?? DateTime.now)(),
        ) <
        DriverOnboardingRules.minAge) {
      errors[DetailsField.dateOfBirth] = tr.acctUnderAge(
        DriverOnboardingRules.minAge,
      );
    }
    if (!_emailPattern.hasMatch(_email.text.trim())) {
      errors[DetailsField.email] = tr.acctInvalidEmail;
    }
    if (!_open(_country)) errors[DetailsField.country] = tr.acctCountryNotOpen;
    if (_cityId == null) errors[DetailsField.city] = tr.acctInvalidCity;
    if (_accountType == 'fleet') {
      if (_companyName.text.trim().isEmpty ||
          _orgNumber.text.trim().isEmpty ||
          _companyAddress.text.trim().isEmpty) {
        errors[DetailsField.company] = tr.acctCompanyRequired;
      } else if (!OrgNumber.isValid(_orgNumber.text, _country)) {
        errors[DetailsField.company] = _orgNumberError;
      }
    }
    if (_accountType == 'driver' && _joinOpen && _joinFilled) {
      if (_joinCode.text.trim().isEmpty ||
          _joinOwner.text.trim().isEmpty ||
          !_emailPattern.hasMatch(_joinEmail.text.trim())) {
        errors[DetailsField.fleetJoin] = tr.acctRequired;
      }
    }
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
      _formError = null;
    });
    return errors.isEmpty;
  }

  String get _orgNumberError =>
      _country == 'FR' ? tr.acctOrgNumberFrRule : tr.acctOrgNumberSeRule;

  Future<void> _submit() async {
    if (_busy || !_validate()) return;
    final request = DriverDetailsRequest(
      firstName: _firstName.text,
      lastName: _lastName.text,
      dateOfBirth: _dateOfBirth.text.trim(),
      email: _email.text,
      country: _country,
      cityId: _cityId!,
      language: _language,
      accountType: _accountType,
      company: _accountType == 'fleet'
          ? FleetCompany(
              name: _companyName.text,
              orgNumber: _orgNumber.text,
              address: _companyAddress.text,
            )
          : null,
      fleetJoin: _accountType == 'driver' && _joinOpen && _joinFilled
          ? FleetJoinRequest(
              code: _joinCode.text,
              ownerName: _joinOwner.text,
              ownerEmail: _joinEmail.text,
            )
          : null,
    );
    setState(() => _busy = true);
    try {
      final account = await widget.account.repository.submitDetails(request);
      widget.account.replace(account);
      await _draft.clear();
      if (!mounted) return;
      widget.onDone(context);
    } catch (error) {
      if (!mounted) return;
      final message = accountErrorMessage(error, fallback: tr.acctCouldNotSend);
      final field = detailsFieldOf(error);
      setState(() {
        if (field != null) {
          _errors[field] = message;
        } else {
          _formError = message;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Owner 2026-11-25 ("Page précédente (pays)"): Back on step 3 goes to
  /// the step before, "Which country do you work in?", and the driver stays
  /// signed in; with edited fields "Leave without saving?" first. Only the
  /// Log out button signs out. An account that can no longer change its
  /// country (approved: no country step) keeps the old way out: Back asks
  /// "Leave sign-up?" and signs out.
  Future<void> _back() async {
    // Bug 2026-11-25: Back while sending says so instead of doing nothing.
    if (_busy) return _pleaseWait();
    if (_leaving) return;
    final edited = _edited;
    if (edited && !await confirmLeaveWithoutSaving(context)) return;
    if (!mounted) return;
    final onBack = widget.onBack;
    if (onBack != null) {
      onBack();
      return;
    }
    if (_countryStepReachable) {
      // The popup said the changes are lost: the draft goes with them.
      if (edited) await _draft.clear();
      // The gate's (or the sign-in flow's) route is replaced; [onDone] is
      // carried to the form the country step reopens, as
      // auth_navigation's _openDetails removes routes too.
      if (!mounted) return;
      _openCountryStep();
      return;
    }
    if (!edited && !await _confirmLogOut()) return;
    await _signOut();
  }

  /// The explicit Log out button (sign-in flow only). Owner 2026-11-25
  /// ("Si déconnecter donc demande déconnecter sans modifier"): with
  /// edited fields "Log out without saving?" first; otherwise the usual
  /// log-out question.
  Future<void> _logOut() async {
    if (_busy) return _pleaseWait();
    if (_leaving) return;
    final ok = _edited
        ? await confirmLogOutWithoutSaving(context)
        : await _confirmLogOut();
    if (!ok || !mounted) return;
    await _signOut();
  }

  void _pleaseWait() {
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(tr.pleaseWait)));
  }

  /// The sign-in flow with an account that may still change its country.
  bool get _countryStepReachable =>
      !widget.editing &&
      widget.onBack == null &&
      (widget.account.account?.canSendDetails ?? false);

  /// The country step in place of this screen; Continue there opens this
  /// form again (the same way on: [DriverDetailsScreen.onDone]).
  void _openCountryStep() {
    final w = widget;
    Navigator.of(context, rootNavigator: true).pushReplacement(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'driver-country'),
        builder: (_) => driverCountryScreen(
          account: w.account,
          selected: _country,
          onDone: (context, _) =>
              Navigator.of(context, rootNavigator: true).pushReplacement(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'driver-details'),
                  builder: (_) => driverDetailsScreen(
                    account: w.account,
                    phone: w.phone,
                    prefill: w.prefill,
                    onDone: w.onDone,
                  ),
                ),
              ),
        ),
      ),
    );
  }

  Future<bool> _confirmLogOut() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => MoveraDialogTheme(
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: WholeWordsText(tr.acctLeaveSignUpQ),
          content: Text(tr.acctLeaveSignUpBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(tr.stay),
            ),
            FilledButton(
              key: const ValueKey('details-sign-out'),
              onPressed: () => Navigator.of(dialog).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AccountStyle.of(context).ink,
              ),
              child: Text(tr.logOut),
            ),
          ],
          // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
          scrollable: isLargeText(dialog),
        ),
      ),
    );
    return leave == true;
  }

  Future<void> _signOut() async {
    if (!mounted) return;
    setState(() => _leaving = true);
    final scope = DriverRuntimeScope.maybeOf(context);
    try {
      // Bug 2026-11-25 (TestFlight build 12, iPad): Back froze the screen
      // while a slow sign-out never answered; after 8 s step 1 opens all
      // the same (a late finish never touches a newer sign-in, review #683).
      await scope?.logout?.call().timeout(const Duration(seconds: 8));
    } on SignOutOnTrip {
      // v0.18.49 §71 (owner Q8): refused for a current trip; still signed in.
      if (mounted) {
        setState(() => _leaving = false);
        showSignOutOnTrip(context);
      }
      return;
    } catch (_) {
      // Timed out or failed: step 1. (A "on a trip" refusal that comes
      // after the 8 s cap is not shown; known since #683.)
    }
    if (!mounted) return;
    final signIn = driverRootAfterSignOut(scope);
    final navigator = Navigator.of(context, rootNavigator: true);
    if (signIn == null) {
      // Nothing to go back to (the gate's own root): never stay stuck.
      if (!navigator.canPop()) return setState(() => _leaving = false);
      navigator.popUntil((route) => route.isFirst);
    } else {
      showDriverSignIn(navigator, signIn);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_back());
      },
      child: Scaffold(
        backgroundColor: AuthPalette.of(context).ground,
        // Bug 2026-11-25: signing out shows a spinner (never a still screen).
        floatingActionButton: _leaving
            ? const CircularProgressIndicator(key: ValueKey('details-leaving'))
            : null,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            key: const ValueKey('details-scroll'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
                      child: AuthTopBar(
                        step: 3,
                        totalSteps: 3,
                        showSteps: !widget.editing,
                        onBack: _leaving ? null : _back,
                      ),
                    ),
                    AuthStepHeader(
                      headline: tr.acctDetailsHead,
                      headlineAccent: tr.acctDetailsAccent,
                      headlineSize: 34,
                      lede: Text(
                        widget.editing
                            ? tr.acctDetailsEditIntro
                            : tr.acctDetailsIntro,
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Container(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 28 + bottomInset),
                  decoration: BoxDecoration(
                    color: AuthPalette.of(context).card,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 30,
                        offset: Offset(0, -10),
                      ),
                    ],
                  ),
                  child: _form(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final prefill = widget.prefill;
    final phone = _phone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AuthPalette.of(context).gripSoft,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        if (phone != null && phone.isNotEmpty) ...[
          _label(tr.acctPhone),
          _ReadOnlyBox(
            key: const ValueKey('details-phone'),
            text: displayPhoneNumber(phone),
            icon: Icons.lock_outline_rounded,
          ),
          const SizedBox(height: 14),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _field(
                key: 'details-first-name',
                label: tr.acctFirstName,
                controller: _firstName,
                error: _errors[DetailsField.firstName],
                capitalization: TextCapitalization.words,
                autofill: AutofillHints.givenName,
                bottom: 0,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(
                key: 'details-last-name',
                label: tr.acctLastName,
                controller: _lastName,
                error: _errors[DetailsField.lastName],
                capitalization: TextCapitalization.words,
                autofill: AutofillHints.familyName,
                bottom: 0,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _field(
          key: 'details-email',
          label: tr.acctEmail,
          controller: _email,
          error: _errors[DetailsField.email],
          keyboard: TextInputType.emailAddress,
          autofill: AutofillHints.email,
          chip: prefill?.email != null
              ? _ProviderChip(provider: prefill!.provider)
              : null,
        ),
        _field(
          key: 'details-dob',
          label: tr.acctDateOfBirth,
          controller: _dateOfBirth,
          error: _errors[DetailsField.dateOfBirth],
          hint: 'YYYY-MM-DD',
          keyboard: TextInputType.datetime,
          // R10 (owner 2026-10-30): "19900505" becomes "1990-05-05".
          formatters: const [BirthDateFormatter()],
          suffix: IconButton(
            key: const ValueKey('details-pick-date'),
            tooltip: tr.acctPickDate,
            onPressed: _busy ? null : _pickDate,
            icon: Icon(
              Icons.calendar_today_outlined,
              color: AccountStyle.of(context).ink,
              size: 20,
            ),
          ),
        ),
        _label(tr.acctCountry),
        _PickBox(
          key: const ValueKey('details-country'),
          leading: CountryFlag(_country, width: 26),
          title: countryName(_country),
          onTap: _busy ? null : _pickCountry,
          error: _errors[DetailsField.country],
        ),
        const SizedBox(height: 14),
        _label(tr.acctCity),
        _PickBox(
          key: const ValueKey('details-city'),
          title:
              _citiesOf(_country)
                  .where((c) => c.cityId == _cityId)
                  .map((c) => c.name)
                  .firstOrNull ??
              tr.acctChooseCity,
          subtitle: cityHint(_cityId),
          muted: _cityId == null,
          onTap: _busy ? null : _pickCity,
          error: _errors[DetailsField.city],
        ),
        const SizedBox(height: 14),
        _label(tr.acctLanguage),
        _PickBox(
          key: const ValueKey('details-language'),
          title: DriverLanguage.names[_language] ?? _language,
          onTap: _busy ? null : _pickLanguage,
        ),
        const SizedBox(height: 18),
        _label(tr.acctAccountType),
        _TypeCard(
          key: const ValueKey('details-type-driver'),
          title: tr.acctTypeDriverTitle,
          body: tr.acctTypeDriverBody,
          icon: Icons.person_rounded,
          selected: _accountType == 'driver',
          onTap: _busy
              ? null
              : () {
                  setState(() => _accountType = 'driver');
                  _saveDraft();
                },
        ),
        const SizedBox(height: 10),
        _TypeCard(
          key: const ValueKey('details-type-fleet'),
          title: tr.acctTypeFleetTitle,
          body: tr.acctTypeFleetBody,
          icon: Icons.apartment_rounded,
          selected: _accountType == 'fleet',
          onTap: _busy
              ? null
              : () {
                  setState(() => _accountType = 'fleet');
                  _saveDraft();
                },
        ),
        const SizedBox(height: 18),
        if (_accountType == 'fleet') ...[
          _field(
            key: 'details-company-name',
            label: tr.acctCompanyName,
            controller: _companyName,
            capitalization: TextCapitalization.words,
            autofill: AutofillHints.organizationName,
          ),
          _field(
            key: 'details-org-number',
            label: _country == 'FR' ? tr.acctOrgNumberFr : tr.acctOrgNumberSe,
            controller: _orgNumber,
            hint: OrgNumber.hintFor(_country),
            keyboard: TextInputType.number,
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9 \-]')),
              LengthLimitingTextInputFormatter(
                OrgNumber.maxLengthFor(_country),
              ),
            ],
          ),
          _field(
            key: 'details-company-address',
            label: tr.acctCompanyAddress,
            controller: _companyAddress,
            error: _errors[DetailsField.company],
            hint: tr.acctCompanyAddressHint,
            capitalization: TextCapitalization.sentences,
            autofill: AutofillHints.fullStreetAddress,
          ),
        ] else ...[
          _JoinBox(
            open: _joinOpen,
            onToggle: _busy
                ? null
                : () {
                    setState(() => _joinOpen = !_joinOpen);
                    _saveDraft();
                  },
            children: [
              _field(
                key: 'details-join-code',
                label: tr.acctFleetCode,
                controller: _joinCode,
                hint: 'MV-',
                capitalization: TextCapitalization.characters,
                white: true,
              ),
              _field(
                key: 'details-join-owner',
                label: tr.acctOwnerName,
                controller: _joinOwner,
                capitalization: TextCapitalization.words,
                white: true,
              ),
              _field(
                key: 'details-join-email',
                label: tr.acctOwnerEmail,
                controller: _joinEmail,
                error: _errors[DetailsField.fleetJoin],
                hint: tr.acctOwnerEmailHint,
                keyboard: TextInputType.emailAddress,
                bottom: 4,
                white: true,
              ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        // Contract v0.18.2 `auth.driverTermsOnce` (owner 2026-10-30, "Ask
        // once"): the terms are ticked on the phone-number screen only;
        // the request still says termsAccepted. A server that refuses it
        // anyway (`terms_required`) is shown here.
        if (_errors[DetailsField.terms] != null)
          AccountErrorLine(_errors[DetailsField.terms]!),
        if (_formError != null) AccountErrorLine(_formError!),
        const SizedBox(height: 18),
        // Owner 2026-10-30 (keyboard video): Continue stays visible just
        // above the keyboard when it fits with the field being filled.
        KeepAboveKeyboard(
          child: AccountButton(
            key: const ValueKey('details-continue'),
            label: widget.editing ? tr.acctSaveDetails : tr.authContinue,
            busy: _busy,
            onPressed: _submit,
          ),
        ),
        // Owner 2026-11-25: Back goes to the country step; signing out is
        // this button only (sign-in flow).
        if (!widget.editing && widget.onBack == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(
              child: TextButton(
                key: const ValueKey('details-log-out'),
                onPressed: _leaving ? null : _logOut,
                style: TextButton.styleFrom(
                  foregroundColor: AccountStyle.of(context).ink,
                ),
                child: Text(tr.logOut),
              ),
            ),
          ),
      ],
    );
  }

  Widget _label(String text, {Widget? chip}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Flexible(
          child: Text(text.toUpperCase(), style: DetailsStyle.label(context)),
        ),
        if (chip != null) ...[const SizedBox(width: 8), chip],
      ],
    ),
  );

  Widget _field({
    required String key,
    required String label,
    required TextEditingController controller,
    String? error,
    String? hint,
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    String? autofill,
    List<TextInputFormatter>? formatters,
    Widget? suffix,
    Widget? chip,
    double bottom = 14,
    bool white = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(label, chip: chip),
          TextField(
            key: ValueKey(key),
            controller: controller,
            enabled: !_busy,
            keyboardType: keyboard,
            textCapitalization: capitalization,
            autofillHints: autofill == null ? null : [autofill],
            inputFormatters: formatters,
            style: AuthText.of(
              context,
            ).urbanist(size: 16, weight: FontWeight.w600),
            cursorColor: AccountStyle.of(context).ink,
            decoration: DetailsStyle.decoration(
              context,
              hint: hint,
              error: error,
              white: white,
            ).copyWith(suffixIcon: suffix),
          ),
        ],
      ),
    );
  }
}

/// The look of the details step's boxes: soft grey fields with no visible
/// border until focused, uppercase small labels (the approved mock-up).
abstract final class DetailsStyle {
  static const field = Color(0xFFF5F7F4);
  static const label_ = Color(0xFF65716B);

  static TextStyle label(BuildContext context) => AuthText.urbanist(
    size: 11.5,
    weight: FontWeight.w800,
    letterSpacing: 1.2,
    color: AuthPalette.of(context).muted,
  );

  static InputDecoration decoration(
    BuildContext context, {
    String? hint,
    String? error,
    bool white = false,
  }) {
    OutlineInputBorder border(Color color, [double width = 1.5]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    final p = AuthPalette.of(context);
    final fill = white ? p.card : p.detailsField;
    return InputDecoration(
      // One line, smaller where it does not fit (large text).
      hint: hint == null
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                hint,
                style: AuthText.urbanist(size: 16, color: p.detailsHint),
              ),
            ),
      errorText: error,
      errorStyle: AuthText.of(
        context,
      ).urbanist(size: 12.5, color: AccountStyle.of(context).error),
      filled: true,
      fillColor: fill,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: border(fill),
      enabledBorder: border(fill),
      disabledBorder: border(fill),
      focusedBorder: border(AccountStyle.of(context).ink),
      errorBorder: border(AccountStyle.of(context).error),
      focusedErrorBorder: border(AccountStyle.of(context).error),
    );
  }
}

/// The phone, as it was confirmed: not editable here.
class _ReadOnlyBox extends StatelessWidget {
  const _ReadOnlyBox({super.key, required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    // From text 1.6 the box grows with the number.
    final large = isLargeText(context);
    return Container(
      height: large ? null : 52,
      constraints: large ? const BoxConstraints(minHeight: 52) : null,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AuthPalette.of(context).detailsField,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: AuthText.of(context).urbanist(
                size: 16,
                weight: FontWeight.w600,
                color: AuthPalette.of(context).muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Icon(icon, size: 18, color: AuthPalette.of(context).muted),
        ],
      ),
    );
  }
}

/// A value that opens a picker sheet: flag or nothing, the value, a small
/// line under it, a chevron.
class _PickBox extends StatelessWidget {
  const _PickBox({
    super.key,
    required this.title,
    required this.onTap,
    this.leading,
    this.subtitle,
    this.muted = false,
    this.error,
  });

  final String title;
  final VoidCallback? onTap;
  final Widget? leading;
  final String? subtitle;
  final bool muted;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: subtitle == null ? title : '$title, $subtitle',
          hint: tr.acctTapToChange,
          onTap: onTap,
          excludeSemantics: true,
          child: Material(
            color: AuthPalette.of(context).detailsField,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: error == null
                    ? null
                    : BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AccountStyle.of(context).error,
                          width: 1.5,
                        ),
                      ),
                child: Row(
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AuthText.of(context).urbanist(
                              size: 16,
                              weight: FontWeight.w600,
                              color: muted
                                  ? AuthPalette.of(context).detailsHint
                                  : AuthPalette.of(context).ink,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: AuthText.of(context).urbanist(
                                size: 12,
                                color: AuthPalette.of(context).muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.expand_more_rounded,
                      color: AuthPalette.of(context).muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (error != null) AccountErrorLine(error!),
      ],
    );
  }
}

/// "from Google": the e-mail came from the provider (still editable).
class _ProviderChip extends StatelessWidget {
  const _ProviderChip({required this.provider});

  final String provider;

  @override
  Widget build(BuildContext context) {
    final label = provider == 'apple' ? 'Apple' : 'Google';
    return Container(
      key: ValueKey('details-from-$provider'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AuthPalette.of(context).providerTag,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Branding rule: Apple/Google logos only on their sign-in
          // buttons; here the provider is named in text.
          Icon(
            Icons.link_rounded,
            size: 13,
            color: AuthPalette.of(context).green,
          ),
          const SizedBox(width: 5),
          Text(
            tr.acctFromProvider(label),
            style: AuthText.of(context).urbanist(
              size: 11,
              weight: FontWeight.w800,
              color: AuthPalette.of(context).green,
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    super.key,
    required this.title,
    required this.body,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String body;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $body',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          decoration: BoxDecoration(
            color: selected
                ? AuthPalette.of(context).chosenCard
                : AuthPalette.of(context).card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AccountStyle.of(context).ink
                  : AccountStyle.of(context).line,
              width: selected ? 2 : 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected
                      ? AuthPalette.of(context).green
                      : AccountStyle.of(context).ink,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: AuthPalette.of(context).onButton,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AuthText.of(
                        context,
                      ).urbanist(size: 16, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(body, style: AccountStyle.of(context).hint()),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected
                    ? AccountStyle.of(context).ink
                    : AuthPalette.of(context).radioOff,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Join your fleet now": a soft box, "Later" leaves it closed.
class _JoinBox extends StatelessWidget {
  const _JoinBox({
    required this.open,
    required this.onToggle,
    required this.children,
  });

  final bool open;
  final VoidCallback? onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AuthPalette.of(context).detailsField,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('details-join-toggle'),
            borderRadius: BorderRadius.circular(16),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr.acctJoinNow,
                          style: AuthText.of(
                            context,
                          ).urbanist(size: 15, weight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          open ? tr.acctJoinNowShort : tr.acctJoinNowBody,
                          style: AccountStyle.of(context).hint(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    open ? tr.now : tr.later,
                    style: AuthText.of(
                      context,
                    ).urbanist(size: 14, weight: FontWeight.w800),
                  ),
                  Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AccountStyle.of(context).ink,
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(children: children),
            ),
        ],
      ),
    );
  }
}

/// R10 (owner 2026-10-30, "birth date format check"): the date of birth
/// is typed as digits and shown as `YYYY-MM-DD`: the dashes come by
/// themselves ("19900505" becomes "1990-05-05"), anything else is
/// dropped, at most 8 digits.
class BirthDateFormatter extends TextInputFormatter {
  const BirthDateFormatter();

  static String format(String text) {
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    final kept = digits.length > 8 ? digits.substring(0, 8) : digits;
    final out = StringBuffer();
    for (var i = 0; i < kept.length; i++) {
      if (i == 4 || i == 6) out.write('-');
      out.write(kept[i]);
    }
    return out.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = format(newValue.text);
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
