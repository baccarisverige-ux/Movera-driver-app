import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  /// Apple or Google was silent in the last scan too.
  bool _silent = false;

  /// The 32 bytes that are signed. [pictures] are the upload's picture
  /// parts, in its order, as they are sent.
  static Uint8List bytesOf(String sessionId, List<Uint8List> pictures) {
    final parts = [
      'movera-identity-scan',
      sessionId,
      for (final picture in pictures) sha256.convert(picture).toString(),
    ];
    return Uint8List.fromList(
      sha256.convert(utf8.encode(parts.join('|'))).bytes,
    );
  }

  /// Null when this phone cannot make one. Throws [AppProofSilent].
  Future<ScanProof?> make(String sessionId, List<Uint8List> pictures) async {
    if (kIsWeb) return null;
    try {
      final hash = bytesOf(sessionId, pictures);
      final proof = switch (defaultTargetPlatform) {
        TargetPlatform.iOS => await _apple(hash),
        TargetPlatform.android => await _google(hash),
        _ => null,
      };
      // Too long, and the server would refuse the whole upload.
      if (proof == null || utf8.encode(proof.text).length > maxBytes) {
        return null;
      }
      return proof;
    } on AppProofSilent {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  /// Waits for [made], at most [patience] and never after [late]. Silence
  /// throws once; the second time in a row the scan goes without a proof,
  /// so nobody is stuck.
  Future<ScanProof?> inTime(Future<ScanProof?> made, Future<void> late) async {
    try {
      final proof = await Future.any([
        made,
        // A turn later: a proof that is already there wins.
        late
            .then((_) => Future<void>.delayed(Duration.zero))
            .then<ScanProof?>((_) => throw const AppProofSilent()),
      ]).timeout(patience, onTimeout: () => throw const AppProofSilent());
      _silent = false;
      return proof;
    } on AppProofSilent {
      _silent = !_silent;
      if (_silent) rethrow;
      return null;
    }
  }

  /// The server's [result] for [proof]. After `ready` or `retry` it knows
  /// the key. After any other end, or none, the next scan has a new key:
  /// Apple vouches for a key once.
  Future<void> answered(ScanProof? proof, String result) async {
    final keyId = proof?.keyId;
    if (keyId == null) return;
    try {
      if (result == 'ready' || result == 'retry') {
        await _mark(keyId, _known);
      } else if (result == 'sent_to_support') {
        await _mark(keyId, _used);
      }
    } catch (_) {
      // Not written: the server's answer is still shown.
    }
  }

  Future<ScanProof?> _google(Uint8List hash) async {
    final token = await _ask<String>('token', {
      'nonce': base64Url.encode(hash).replaceAll('=', ''),
    });
    if (token.isEmpty) return null;
    return ScanProof(jsonEncode({'platform': 'android', 'token': token}));
  }

  /// Apple has not vouched for the key yet.
  static const _new = 'new';

  /// Apple was asked, or the server is done with it: never used again.
  static const _used = 'used';

  /// The server knows it: only a later proof is needed.
  static const _known = 'known';

  Future<ScanProof?> _apple(Uint8List hash) async {
    var key = await _load();
    var fresh = false;
    while (true) {
      if (key == null) {
        fresh = true;
        key = (id: await _ask<String>('newKey', null), state: _new);
        await _save(key.id, _new);
      }
      final (:id, :state) = key;
      final later = state == _known;
      try {
        // Written before Apple is asked: if the app dies now, nobody knows
        // whether Apple vouched for it.
        if (!later) await _mark(id, _used);
        final proof = await _ask<Uint8List>(
          later ? 'laterProof' : 'firstProof',
          {'keyId': id, 'hash': hash},
        );
        return ScanProof(
          jsonEncode({
            'platform': 'ios',
            'keyId': id,
            later ? 'assertion' : 'attestation': base64.encode(proof),
          }),
          keyId: id,
        );
      } on AppProofSilent {
        // Apple: try later with the same key.
        if (!later) await _mark(id, _new);
        rethrow;
      } on PlatformException catch (error) {
        await _mark(id, _used);
        // The app was moved to another phone, or installed again.
        if (error.code != 'key' || fresh) return null;
        key = null;
      }
    }
  }

  /// The phone's words: `again` = no answer now, `key` = Apple does not take
  /// this key, anything else = not on this phone.
  Future<T> _ask<T>(String method, Map<String, Object>? arguments) async {
    try {
      final answer = await channel.invokeMethod<T>(method, arguments);
      if (answer == null) throw PlatformException(code: 'no');
      return answer;
    } on PlatformException catch (error) {
      if (error.code == 'again') throw const AppProofSilent();
      rethrow;
    }
  }

  /// This driver's key, unless it was used.
  Future<({String id, String state})?> _load() async {
    final kept = await _read();
    if (kept == null ||
        kept['driver'] != _driver ||
        kept['state'] != _new && kept['state'] != _known) {
      return null;
    }
    final id = kept['keyId'];
    return id is String ? (id: id, state: kept['state'] as String) : null;
  }

  Future<Map<String, Object?>?> _read() async {
    final text = (await SharedPreferences.getInstance()).getString(storeKey);
    if (text == null) return null;
    try {
      return (jsonDecode(text) as Map).cast<String, Object?>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(String keyId, String state) async =>
      (await SharedPreferences.getInstance()).setString(
        storeKey,
        jsonEncode({'driver': _driver, 'keyId': keyId, 'state': state}),
      );

  /// Only while [keyId] is still the phone's key: a late answer to an older
  /// scan changes nothing.
  Future<void> _mark(String keyId, String state) async {
    final kept = await _read();
    if (kept == null || kept['keyId'] != keyId) return;
    await (await SharedPreferences.getInstance()).setString(
      storeKey,
      jsonEncode({...kept, 'state': state}),
    );
  }

  static String get _driver => DriverLegal.instance.driverId ?? '';
}
