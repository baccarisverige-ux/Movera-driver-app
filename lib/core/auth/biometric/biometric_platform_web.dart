import 'package:movera/core/auth/biometric/biometric_sign_in.dart';

/// The web build's stand-in for biometric_platform_io.dart (Fable round 5): the web app never offers Face ID
/// (`contract.json#biometricSignIn.apps.web`), so every part says "not available" and nothing is kept.

class LocalAuthDevice implements BiometricDevice {
  LocalAuthDevice([Object? auth]);

  @override
  Future<BiometricMethod?> method({required bool ios}) async => null;

  @override
  Future<bool> confirm(String reason) async => false;
}

class SecureBiometricVault implements BiometricVault {
  SecureBiometricVault({Object? storage});

  @override
  Future<void> write(
    String token, {
    required String reason,
    bool newKey = false,
  }) async => throw const BiometricCancelled('unavailable');

  @override
  Future<String?> read({required String reason}) async =>
      throw const BiometricCancelled('unavailable');

  @override
  Future<void> delete() async {}
}

class AndroidKeystoreVault extends SecureBiometricVault
    implements BiometricStrongConfirm {
  AndroidKeystoreVault();

  @override
  Future<bool> confirmStrong(String reason) async => false;

  static Future<void> dropLegacy() async {}
}

class SecureBiometricPrefs implements BiometricPrefs {
  SecureBiometricPrefs([Object? storage]);

  @override
  Future<String?> read(String key) async => null;

  @override
  Future<String?> readOrThrow(String key) async => null;

  @override
  Future<void> write(String key, String? value) async {}
}
