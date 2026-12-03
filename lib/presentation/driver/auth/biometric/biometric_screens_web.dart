import 'package:flutter/material.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';

/// The web build's stand-in for biometric_screens_io.dart (Fable round 5): the web app never offers Face ID
/// (`contract.json#biometricSignIn.apps.web`). Same public API, nothing of Face ID shown.

/// Today's sign-in screen gets the Face ID block through this (never on the web).
class BiometricQuick {
  const BiometricQuick({required this.block, required this.back});
  final Widget Function(VoidCallback onOtherMethod) block;
  final Widget Function(VoidCallback onBack) back;
}

/// Today's sign-in screen as it is.
class BiometricUnlockGate extends StatelessWidget {
  const BiometricUnlockGate({
    super.key,
    required this.auth,
    required this.signIn,
    this.service,
    this.onSignedIn,
  });

  final AuthController auth;
  final Widget Function(BiometricQuick? quick) signIn;
  final BiometricSignIn? service;
  final Future<void> Function(BuildContext context)? onSignedIn;

  @override
  Widget build(BuildContext context) => signIn(null);
}

/// Home as it is: no choice screen on the web.
class BiometricAskOnOpen extends StatelessWidget {
  const BiometricAskOnOpen({super.key, required this.child, this.service});
  final Widget child;
  final BiometricSignIn? service;

  @override
  Widget build(BuildContext context) => child;
}

/// No "Logga in med Face ID" row on the web.
class BiometricSettingRow extends StatelessWidget {
  const BiometricSettingRow({super.key, this.service});
  final BiometricSignIn? service;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// No offer after an SMS sign-in on the web.
Future<void> offerBiometricSignIn(
  BuildContext context, {
  BiometricSignIn? service,
  String? phone,
}) async {}

/// The one-time push never opens anything on the web.
Future<bool> openBiometricChoiceFromPush(
  BuildContext? context, {
  BiometricSignIn? service,
}) async => false;
