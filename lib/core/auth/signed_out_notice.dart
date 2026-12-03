import 'package:flutter/foundation.dart';

/// Contract v0.18.5 `auth.signedOut` (owner G1-D3 "Show a message
/// (Recommended)"): when `POST /auth/refresh` answers 401 the app signs out
/// and the sign-in screen says why: "You were signed out – please sign in
/// again" and, when the reason is known, one more line (30 days unused, or
/// Movera ended the session). After the driver's own Sign out there is no
/// message.
abstract final class SignedOutNotice {
  /// `auth.signedOut.reasons`: the 401 reason → kind.
  static const Map<String, String> reasons = <String, String>{
    'session_expired': expired,
    'session_ended': revoked,
    'refresh_token_reused': revoked,
    'refresh_token_unknown': revoked,
    'signed_in_elsewhere': revoked,
    'signed_out_by_movera': revoked,
  };

  static const String expired = 'expired';
  static const String revoked = 'revoked';

  /// Contract v0.18.14 `auth.signedOut.elsewhereTexts`: one phone at a
  /// time for a driver; a sign-in on another phone ended this one ("Signed
  /// in on another phone" as the detail line).
  static const String elsewhere = 'elsewhere';

  /// Contract v0.18.149 `auth.signedOut.byMoveraTexts` (owner G12 Q6): an
  /// admin signed this phone out ("You were signed out by Movera" as the
  /// detail line), shown once, until the next sign-in.
  static const String byMovera = 'by_movera';

  /// The kind to show on Sign in ([expired], [revoked], or '' when the
  /// server gave no known reason: the message without a detail line);
  /// null shows nothing.
  static final ValueNotifier<String?> kind = ValueNotifier<String?>(null);

  /// v0.18.195 revoke fix 2 (`contract.json#biometricSignIn.apps.endedByMovera`):
  /// the last refresh refusal's 401 reason, until a sign-in or the driver's
  /// own sign-out; [refused] is false when there was none.
  static bool refused = false;
  static String? refusedReason;

  /// Fable round 1 (v0.18.199, `biometricSignIn.apps.signedOut`): the
  /// person's own "Logga ut" started in this app run and no sign-in came
  /// after it. While true, a refresh refusal (a background request answered
  /// 401 during or after that sign-out) is never read as "ended by Movera",
  /// and (owner 2026-12-03 "Wait for a tap") the Face ID scan does not start
  /// by itself. A new app run starts with it false (a cold start).
  static bool ownSignOut = false;

  /// The person's own "Logga ut" starts: set BEFORE the server is called.
  static void beginOwnSignOut() {
    ownSignOut = true;
    clear();
  }

  /// A sign-in (SMS, Apple / Google, Face ID), or the own sign-out was
  /// refused (a current trip): back to normal.
  static void signedIn() => ownSignOut = false;

  /// Tests only: the state a NEW app run starts with (a process start resets
  /// every static: no own sign-out, nothing refused, no notice).
  @visibleForTesting
  static void resetForNewRun() {
    ownSignOut = false;
    clear();
  }

  /// The refresh was refused with this 401 [reason].
  static void sessionRefused(String? reason) {
    // Fable round 1: never "ended by Movera" during or after the own sign-out.
    if (ownSignOut) return;
    refused = true;
    refusedReason = reason;
    kind.value = switch (reason) {
      'signed_in_elsewhere' => elsewhere,
      'signed_out_by_movera' => byMovera,
      _ => reasons[reason] ?? '',
    };
  }

  /// The driver's own Sign out, or a new sign-in: nothing to say.
  static void clear() {
    kind.value = null;
    refused = false;
    refusedReason = null;
  }
}
