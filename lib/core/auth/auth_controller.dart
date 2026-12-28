import 'dart:async';

import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/core/auth/otp_challenge.dart';
import 'package:movera/core/auth/provider_token_source.dart';
import 'package:movera/core/auth/signed_out_notice.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/routing/offer_routes.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/kept_ride_checks.dart';

/// The sign-in flow's state between its three steps, over [AuthRepository].
///
/// Screens find it in `DriverRuntimeScope.auth`; tests hand one in.
class AuthController {
  AuthController({
    required AuthRepository repository,
    ProviderTokenSource? providerTokens,
    this.onSignedIn,
    this.onSignedOut,
  }) : _auth = repository,
       _providerTokens = providerTokens ?? PlatformProviderTokenSource();

  final AuthRepository _auth;
  final ProviderTokenSource _providerTokens;

  /// Contract v0.18.2 `auth.beforeSignIn`: the calls that need a session
  /// start here, right after a sign-in (the app root hands it in). Waited
  /// for: another driver's local data is gone before the app opens.
  final FutureOr<void> Function()? onSignedIn;

  /// And stop here, when the session ends on this device.
  final void Function()? onSignedOut;

  /// The code last sent, until it is verified.
  OtpChallenge? lastChallenge;

  /// Round 4b: the Apple / Google identity being linked (its names and
  /// e-mail prefill the details step); null for a phone sign-in.
  ProviderLink? providerLink;

  /// The terms box as ticked on the sign-in page for the sign-in under way;
  /// recorded when it succeeds ([DriverLegal.signedInWith]).
  TermsTick? termsTick;

  Future<void> _recordTick() {
    final tick = termsTick;
    termsTick = null;
    return DriverLegal.instance.signedInWith(tick);
  }

  /// The phone the session was opened with (shown read-only on the
  /// details step); null when the session came from an earlier launch.
  String? signedInPhone;

  /// The outcome of the last verified code. Round 5 hook: `isNewDriver`
  /// decides whether `enterDriverApp` opens the details screen instead
  /// of Home.
  DriverSignInResult? signInResult;

  Future<OtpChallenge> requestCode(String phone, {ProviderLink? link}) async {
    final challenge = await _auth.requestCode(
      phone,
      link: link ?? providerLink,
    );
    lastChallenge = challenge;
    return challenge;
  }

  Future<DriverSignInResult> verify({
    required OtpChallenge challenge,
    required String code,
  }) async {
    final result = await _auth.verify(
      challenge.phone,
      challenge.sessionId,
      code,
      link: challenge.link,
      codeLength: challenge.codeLength,
    );
    lastChallenge = null;
    signInResult = result;
    signedInPhone = challenge.phone;
    await _recordTick();
    await onSignedIn?.call();
    return result;
  }

  /// Round 4b: Apple or Google. Gets the identity token from the
  /// provider's SDK, then `POST /auth/provider`. Null when the driver
  /// closed the provider's sheet. A [ProviderPhoneRequired] answer keeps
  /// its link in [providerLink] for the phone step and the details step.
  Future<ProviderSignInResult?> signInWithProvider(String provider) async {
    final token = await _providerTokens.obtain(provider);
    if (token == null) return null;
    final result = await _auth.signInWithProvider(
      provider: provider,
      idToken: token.idToken,
      name: token.name,
    );
    switch (result) {
      case ProviderSignedIn(:final result):
        // Fable review 2026-12-02 (A4): the shared-phone guard, as after SMS.
        await afterProviderSignIn();
        providerLink = null;
        signInResult = result;
        signedInPhone = null;
        await _recordTick();
        await onSignedIn?.call();
      case ProviderPhoneRequired(:final link):
        providerLink = link;
    }
    return result;
  }

  /// Fable review 2026-12-02 (A4): after an Apple / Google sign-in, a Face ID
  /// token kept for ANOTHER account on this phone is forgotten (a shared
  /// phone), exactly as after an SMS sign-in.
  Future<void> afterProviderSignIn() async {
    await BiometricSignIn.instance?.afterSmsSignIn();
  }

  /// Back from the phone step to step 1: the provider identity is let go.
  void forgetProvider() {
    providerLink = null;
  }

  Future<bool> hasSession() => _auth.hasSession();

  /// v0.18.189 (contract.json#biometricSignIn): the phone's scan instead of
  /// an SMS code. On success the session is saved as an SMS sign-in's and
  /// [onSignedIn] runs; anything else leaves the phone signed out.
  Future<BiometricUnlock> unlockWithBiometrics(
    BiometricSignIn biometrics, {
    required String reason,
    void Function()? onScanned,
    bool Function()? cancelled,
  }) async {
    final result = await biometrics.unlock(
      reason: reason,
      save: _auth.saveBiometricSession,
      onScanned: onScanned,
      cancelled: cancelled,
    );
    if (result.state == BiometricUnlockState.ok) {
      final session = result.session;
      signInResult = session is DriverSignInResult ? session : null;
      lastChallenge = null;
      providerLink = null;
      signedInPhone = null;
      // The scan shows no terms box.
      termsTick = null;
      await _recordTick();
      await onSignedIn?.call();
    }
    return result;
  }

  /// A session this phone must not keep: the tokens go first, then the
  /// server ends it ([AuthRepository.endSessionHereFirst]).
  Future<void> endSessionHereFirst({String? session}) =>
      _auth.endSessionHereFirst(session: session);

  /// Contract v0.15.0 (decision 5): `POST /auth/waitlist`.
  Future<void> joinWaitlist(String phone, {String? locale}) =>
      _auth.joinWaitlist(phone, locale: locale);

  /// Contract v0.15.0 (decision 6): the test numbers, test builds only.

  /// Sessions saved by a sign-in on this device (review #683: a late
  /// sign-out never touches a newer session).
  int get signInCount => _auth.signInCount;

  /// Ends the session on the server and on this device.
  Future<void> signOut() async {
    final signIns = _auth.signInCount;
    // Fable round 1 (v0.18.199): marked BEFORE the server is called, so a
    // background 401 during this sign-out is never "ended by Movera".
    SignedOutNotice.beginOwnSignOut();
    // v0.18.49 §71 (owner Q8): the server first; a refusal (a current trip,
    // [SignOutOnTrip]) changes nothing on this phone.
    try {
      await _auth.signOut();
    } on SignOutOnTrip {
      SignedOutNotice.signedIn();
      rethrow;
    }
    // Review #683: a newer sign-in came while this one was still running
    // (the details screen stopped waiting): leave the new session alone.
    if (_auth.signInCount != signIns) return;
    // Owner 2026-11-20: a kept SOS never goes with the next driver; this
    // driver is told it was not sent.
    // Not awaited: sign-out never waits for the phone storage.
    unawaited(DriverSos.signedOut().catchError((Object _) {}));
    // Kept Ride check reports are this driver's too.
    unawaited(KeptRideChecks.signedOut().catchError((Object _) {}));
    // Contract v0.18.5 `auth.signedOut.ownSignOut`: no message after the
    // driver's own Sign out.
    SignedOutNotice.clear();
    // v0.18.168: the last driver's offer roads do not stay on the phone.
    OfferRoutes.clear();
    // Checker HIGH 2: the next account on this phone is asked on its own.
    await DriverLegal.instance.signedOut();
    // v0.18.199 (contract.json#biometricSignIn.apps.signedOut): the token
    // stays while the country keeps Face ID after a sign-out (default on);
    // off, the server ended this phone's Face ID and the token goes too.
    await BiometricSignIn.instance?.afterSignOut();
    if (_auth.signInCount != signIns) return;
    signInResult = null;
    lastChallenge = null;
    providerLink = null;
    signedInPhone = null;
    onSignedOut?.call();
  }
}
