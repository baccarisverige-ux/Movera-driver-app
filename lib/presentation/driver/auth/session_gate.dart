import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/privacy/start_clean_up.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// The app's first route when a session is required
/// (`MOVERA_AUTH_REQUIRED=true`): Sign in without tokens; with them the
/// live profile is read and a `pending` account (no details yet) gets the
/// details screen, every other one Home (which shows the hold until the
/// account is active). Sign-in and sign-out then replace the root
/// themselves (`enterDriverApp`, `driverRootAfterSignOut`).
class DriverSessionGate extends StatefulWidget {
  const DriverSessionGate({
    super.key,
    required this.auth,
    required this.homeBuilder,
    required this.signInBuilder,
    this.account,
    this.supportBuilder,
    this.ready,
  });

  /// Done when the local data belongs to the kept session's driver
  /// (`main.dart` `_claimKeptSession`); the session is read after it.
  final Future<void>? ready;

  /// Owner 2026-10-29, decision 2: how long the start waits in silence
  /// before a spinner shows.
  static const spinnerAfter = Duration(seconds: 2);

  /// "Contact support" on the error view opens the in-app support tickets
  /// (owner 2026-10-29: "Open the in-app support chat"); null: Support.
  final Widget Function()? supportBuilder;

  final AuthController auth;
  final Widget Function() homeBuilder;
  final Widget Function() signInBuilder;

  /// The live account; null skips the profile read (Home at once).
  final DriverAccountSession? account;

  @override
  State<DriverSessionGate> createState() => _DriverSessionGateState();
}

enum _Root { signIn, country, details, home }

class _DriverSessionGateState extends State<DriverSessionGate> {
  late Future<_Root> _root = _decide();

  /// Owner decision 2: the spinner appears only when the start takes more
  /// than [DriverSessionGate.spinnerAfter].
  bool _slow = false;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    _armSpinner();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  void _armSpinner() {
    _slowTimer?.cancel();
    _slow = false;
    _slowTimer = Timer(DriverSessionGate.spinnerAfter, () {
      if (mounted) setState(() => _slow = true);
    });
  }

  Future<_Root> _decide() async {
    final bool signedIn;
    try {
      final ready = widget.ready;
      if (ready != null) {
        // Owner 2026-11-19 (N1): a clean-up past the limit shows Sign in;
        // the session is not read (the next sign-in clears first).
        try {
          await ready.timeout(StartCleanUp.limit);
        } on TimeoutException {
          return _Root.signIn;
        }
      }
      signedIn = await widget.auth.hasSession();
    } catch (_) {
      return _Root.signIn;
    }
    if (!signedIn) return _Root.signIn;
    final account = widget.account;
    if (account == null) return _Root.home;
    // The profile: a network failure here is shown with a retry (the
    // account's state decides the first screen, so no guess).
    final DriverAccount profile;
    try {
      profile = await account.refresh();
    } on ApiError catch (error) {
      // Suspended: Home says so, and opens the ride that is still going.
      if (error.isAccountSuspended) return _Root.home;
      rethrow;
    }
    // v0.18.162 (driverCountryFirst): the country step first, once.
    if (profile.needsCountry) return _Root.country;
    return profile.needsDetails ? _Root.details : _Root.home;
  }

  void _retry() => setState(() {
    _root = _decide();
    _armSpinner();
  });

  /// Owner decision 2: a way out when the account cannot be read.
  Future<void> _signOut() async {
    try {
      await widget.auth.signOut();
    } on SignOutOnTrip {
      // v0.18.49 §71 (owner Q8): still signed in, with a current trip:
      // say so and read the account again (Home opens the trip).
      if (mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(SnackBar(content: Text(tr.fleetOnTrip)));
        _retry();
      }
      return;
    } catch (_) {
      // Any other failure: the phone is signed out all the same.
    }
    if (mounted) {
      setState(() {
        _root = Future.value(_Root.signIn);
        _armSpinner();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Root>(
      future: _root,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _GateError(
            onRetry: _retry,
            onSignOut: _signOut,
            supportBuilder: widget.supportBuilder ?? () => supportScreen(),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          // The store answers within a frame or two; the sign-in ground
          // meanwhile, so nothing flashes. A slow profile read (a sleeping
          // server) gets a spinner after 2 s.
          return ColoredBox(
            color: AuthPalette.of(context).ground,
            child: _slow
                ? Center(
                    key: ValueKey('gate-spinner'),
                    child: CircularProgressIndicator(
                      color: AuthPalette.of(context).ink,
                    ),
                  )
                : null,
          );
        }
        return switch (snapshot.data) {
          // v0.18.195 (owner 2026-12-02): already signed in and never
          // asked: the "Aktivera Face ID?" card once on open.
          _Root.home => BiometricAskOnOpen(child: widget.homeBuilder()),
          // v0.18.166 (signupV2): the country step and the details form
          // are now ONE "Vos informations" screen, then the checklist; it
          // comes back on every opening until the registration is sent.
          // driverCountryScreen / driverDetailsScreen stay (Rule 21).
          _Root.country || _Root.details => driverSignupScreen(
            account: widget.account!,
            phone: widget.auth.signedInPhone,
            prefill: widget.auth.providerLink,
            onHome: (context) => Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute<void>(builder: (_) => widget.homeBuilder()),
              (_) => false,
            ),
          ),
          _ => widget.signInBuilder(),
        };
      },
    );
  }
}

/// The profile could not be read: say so, offer to try again, to sign out
/// or to write to support in the app (owner 2026-10-29, decision 2).
class _GateError extends StatefulWidget {
  const _GateError({
    required this.onRetry,
    required this.onSignOut,
    required this.supportBuilder,
  });

  final VoidCallback onRetry;
  final Future<void> Function() onSignOut;
  final Widget Function() supportBuilder;

  @override
  State<_GateError> createState() => _GateErrorState();
}

class _GateErrorState extends State<_GateError> {
  bool _signingOut = false;

  void _contact() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => widget.supportBuilder()));

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    await widget.onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    // Picture 27 (wall5, approved 24 Dec): white, a grey line at the top;
    // the crossed cloud, the title, the grey line; Try again (blue),
    // Contact support (white) and Sign out (blue words). The same three
    // answers and keys; there is no way back from here, so no back.
    return MoveraPage(
      title: '',
      white: true,
      backButton: false,
      closeButton: false,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: MoveraPageIcon(
                  MoveraIcon.cloudOff,
                  size: 60,
                  color: MoveraTokens.of(context).icon,
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: KeepWordsText(
                  tr.acctCouldNotLoad,
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    22.8,
                    weight: FontWeight.w600,
                    color: MoveraTokens.of(context).text,
                    line: 28.7,
                    spacing: -.3,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              KeepWordsText(
                tr.authErrOffline,
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  14.3,
                  color: MoveraTokens.of(context).textSecond,
                  line: 21.5,
                ),
              ),
              const SizedBox(height: 22),
              MoveraButton(
                key: const ValueKey('gate-retry'),
                label: tr.gateTryAgain,
                onTap: widget.onRetry,
              ),
              const SizedBox(height: 8),
              MoveraButton.white(
                key: const ValueKey('gate-support'),
                label: tr.contactSupport,
                onTap: _contact,
              ),
              const SizedBox(height: 4),
              Center(
                child: MoveraTextButton(
                  key: const ValueKey('gate-sign-out'),
                  label: tr.gateSignOut,
                  onTap: _signingOut ? null : _signOut,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
