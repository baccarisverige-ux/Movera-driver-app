/// Contract v0.18.195 (`contract.json#biometricSignIn`): the phone side of Face ID sign-in. Fable round 5 (web bundle
/// budget): the web build gets [biometric_platform_web.dart], a stub that says "not available", so local_auth and
/// the Keystore channel never ship on the web; phones (and the VM tests) get the real one.
library;

export 'biometric_platform_web.dart'
    if (dart.library.io) 'biometric_platform_io.dart';
