/// Contract v0.18.195 (`contract.json#biometricSignIn.apps`): the Face ID screens. Fable round 5 (web bundle budget):
/// the web build gets [biometric_screens_web.dart], a stub with the same public API that shows nothing of Face ID
/// (today's sign-in screen, no settings row, no choice screen); phones (and the VM tests) get the real screens.
library;

export 'biometric_screens_web.dart'
    if (dart.library.io) 'biometric_screens_io.dart';
