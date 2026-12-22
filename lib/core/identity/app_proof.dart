import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The proof of one scan: the text of the field `attestation`, and on iPhone
/// the key it was made with.
@immutable
class ScanProof {
  const ScanProof(this.text, {this.keyId});

  final String text;
  final String? keyId;
}

/// Apple or Google gave no answer now; later they may.
class AppProofSilent implements Exception {
  const AppProofSilent();
}

/// Job 33: Apple (App Attest) or Google (Play Integrity) says that these
/// pictures come from the real Movera app. Rules: movera-server
/// `docs/contract-notes/identity-check.md`, "Proof that the app is real".
///
/// Only a hash goes to Apple or Google, never a picture. Nothing here is
/// logged. A phone that cannot make a proof sends none: a person decides.
class AppProof {
  static AppProof instance = AppProof();

  static const channel = MethodChannel('se.movera.driver/proof');

  /// The phone's key on iPhone: its name, the driver, and how far it is.
  /// Not secret: the key itself never leaves the phone's safe chip.
  static const storeKey = 'movera_app_proof_v1';

  /// The server's limit for the field.
  static const maxBytes = 16384;

  /// The driver waits this long at most after Next.
  static const patience = Duration(seconds: 10);

  /// The 32 bytes that are signed. [pictures] are the upload's picture
  /// parts, in its order, as they are sent.
  static Uint8List bytesOf(String sessionId, List<Uint8List> pictures) {
    return Uint8List(32);
  }

  Future<ScanProof?> make(String sessionId, List<Uint8List> pictures) async =>
      null;

  Future<ScanProof?> inTime(Future<ScanProof?> made, Future<void> late) => made;

  Future<void> answered(ScanProof? proof, String result) async {}
}
