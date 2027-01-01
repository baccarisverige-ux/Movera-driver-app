import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:movera/core/auth/mobile_os.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/auth/web_session_token_store.dart';
import 'package:movera/core/logging/driver_log.dart';

/// The driver's session tokens: iOS Keychain / Android Keystore through
/// flutter_secure_storage; on web localStorage, kept until sign-out (see
/// [webSessionTokenStore]); memory anywhere else (tests, Linux CI).
///
/// A store that fails (a missing plugin, a locked Keychain) falls back to
/// memory and logs it without the tokens. A pair it could not save is the
/// session until a later save succeeds: the pair it still holds is over.
class SecureTokenStore implements TokenStore, SignOutCount {
  SecureTokenStore({TokenStore? override, SecureKeyValue? native})
    : _override = override,
      _native = native;

  final TokenStore? _override;
  final SecureKeyValue? _native;
  final MemoryTokenStore _memory = MemoryTokenStore();

  /// Job 21: sign-outs in this app run (memory only: a renewal in flight
  /// lives in the same run). The web and native stores sit under this one.
  @override
  int get signOuts => _signOuts;
  int _signOuts = 0;

  /// The newest pair is in [_memory] only: the store could not save it.
  bool _unsaved = false;
  int _saves = 0;
  late final TokenStore? _web = kIsWeb ? webSessionTokenStore() : null;

  /// One entry holding both tokens as JSON (native).
  static const sessionKey = 'movera_driver_session';

  bool get _nativeSecure =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  late final TokenStore _active = () {
    final override = _override;
    if (override != null) return override;
    final web = _web;
    if (web != null) return web;
    if (!_nativeSecure) return _memory;
    return NativeSecureTokenStore(_native ?? sessionKeychain());
  }();

  @override
  Future<void> save({required String access, required String refresh}) async {
    final signOutsBefore = _signOuts;
    final mine = ++_saves;
    try {
      await _active.save(access: access, refresh: refresh);
      // A newer pair that failed meanwhile stays the newest.
      if (mine != _saves || !_unsaved) return;
      _unsaved = false;
      await _memory.clear();
    } catch (error) {
      DriverLog.warn(
        'secure save failed: ${error.runtimeType}',
        name: 'auth.tokens',
      );
      // Job 21 (as the rider's G13): a sign-out while this save was on its
      // way keeps no pair in memory.
      if (_signOuts != signOutsBefore || mine != _saves) return;
      _unsaved = true;
      await _memory.save(access: access, refresh: refresh);
    }
  }

  @override
  Future<String?> readAccess() async {
    if (_unsaved) return _memory.readAccess();
    try {
      return await _active.readAccess();
    } catch (error) {
      DriverLog.warn(
        'secure read failed: ${error.runtimeType}',
        name: 'auth.tokens',
      );
      return _memory.readAccess();
    }
  }

  @override
  Future<String?> readRefresh() async {
    if (_unsaved) return _memory.readRefresh();
    try {
      return await _active.readRefresh();
    } catch (error) {
      DriverLog.warn(
        'secure read failed: ${error.runtimeType}',
        name: 'auth.tokens',
      );
      return _memory.readRefresh();
    }
  }

  @override
  Future<void> clear() async {
    // Job 21: counted first, so a renewal answering during the wipe is
    // dropped.
    _signOuts++;
    _unsaved = false;
    try {
      await _active.clear();
    } catch (error) {
      DriverLog.warn(
        'secure clear failed: ${error.runtimeType}',
        name: 'auth.tokens',
      );
    } finally {
      await _memory.clear();
    }
  }
}

/// The few calls [NativeSecureTokenStore] makes on Keychain/Keystore.
abstract class SecureKeyValue {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// D-B (Sentry MOVERA-DRIVER-1/-3, server 401 every 10 s on
/// POST /driver/location, 2026-12-12): the session entry used the plugin's
/// default iOS accessibility, readable only while the phone is unlocked. A
/// locked iPhone kept running in the background (location), every read
/// failed, the calls went out without a token (401, no refresh possible) and
/// Sentry events had no user id. The session now lives in an item readable
/// after the first unlock, on this device only (never in a backup).
const sessionKeychainOptions = IOSOptions(
  accessibility: KeychainAccessibility.first_unlock_this_device,
);

/// The session entry's store: [sessionKeychainOptions], moving an entry the
/// app wrote before with the default options on first read.
SecureKeyValue sessionKeychain() => MigratingSecureKeyValue(
  primary: const _FlutterSecureKeyValue(
    FlutterSecureStorage(iOptions: sessionKeychainOptions),
  ),
  legacy: const _FlutterSecureKeyValue(FlutterSecureStorage()),
);

/// The new entry lives under a NEW key name (`<key>_v2`), written only by
/// this code and only through [primary] ([sessionKeychainOptions]), so:
///  * the upgrade is certain: flutter_secure_storage_darwin 0.3.2 puts
///    kSecAttrAccessible in its read query (FlutterSecureStorage.swift
///    baseQuery, lines 216-220), but even a plugin that did not filter on it
///    could never hand back the old "when unlocked" item under the new name;
///  * the move is write-then-delete: the new item is written first (another
///    account, so no duplicate-item clash with the old one), the old one is
///    deleted after. A process that dies between the two leaves both; the
///    new one wins and the old one is deleted on a later read. The plugin's
///    delete removes every accessibility variant of a key, so a same-name
///    move could only be delete-then-write, which a kill can lose.
/// A legacy read on a locked phone (before the first unlocked read after the
/// update) throws as before; nothing is written or deleted then.
/// Android ignores the iOS options: [primary] and [legacy] are the same
/// Keystore, the entry is copied to the new name once.
class MigratingSecureKeyValue implements SecureKeyValue {
  MigratingSecureKeyValue({required this.primary, required this.legacy});

  final SecureKeyValue primary;
  final SecureKeyValue legacy;

  /// The new entry's name for [key].
  static String newKey(String key) => '${key}_v2';

  /// Keys whose old entry is known gone in this process.
  final Set<String> _legacyGone = <String>{};

  @override
  Future<String?> read(String key) async {
    final value = await primary.read(newKey(key));
    if (value != null) {
      await _dropLegacy(key);
      return value;
    }
    final old = await legacy.read(key);
    if (old == null) {
      _legacyGone.add(key);
      return null;
    }
    try {
      await primary.write(newKey(key), old);
    } catch (error) {
      DriverLog.warn(
        'keychain move not written: ${error.runtimeType}',
        name: 'auth.tokens',
      );
      return old; // The old entry stays; the move is tried again later.
    }
    await _dropLegacy(key);
    return old;
  }

  Future<void> _dropLegacy(String key) async {
    if (_legacyGone.contains(key)) return;
    try {
      await legacy.delete(key);
      _legacyGone.add(key);
    } catch (_) {
      // A locked phone: tried again at a later read.
    }
  }

  @override
  Future<void> write(String key, String value) async {
    await primary.write(newKey(key), value);
    await _dropLegacy(key);
  }

  @override
  Future<void> delete(String key) async {
    await primary.delete(newKey(key));
    _legacyGone.remove(key);
    await legacy.delete(key);
    _legacyGone.add(key);
  }
}

/// The phone's Keychain / Keystore on iOS and Android; null elsewhere (web,
/// desktop, tests), where callers keep their own fallback.
/// The real operating system decides (not defaultTargetPlatform, which
/// tests set to Android with no Keychain plugin).
SecureKeyValue? nativeSecureKeyValue() {
  if (kIsWeb) return null;
  if (!isMobileOs) return null;
  return const _FlutterSecureKeyValue(FlutterSecureStorage());
}

class _FlutterSecureKeyValue implements SecureKeyValue {
  const _FlutterSecureKeyValue(this._storage);
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Both tokens live in one entry ([SecureTokenStore.sessionKey]), so a kill
/// between two writes can never pair a new access token with the refresh
/// token the server just rotated away. Reads never write.
class NativeSecureTokenStore implements TokenStore {
  NativeSecureTokenStore(this._storage);
  final SecureKeyValue _storage;

  @override
  Future<void> save({required String access, required String refresh}) =>
      _storage.write(
        SecureTokenStore.sessionKey,
        jsonEncode({'access': access, 'refresh': refresh}),
      );

  @override
  Future<String?> readAccess() async => (await _read())?.access;

  @override
  Future<String?> readRefresh() async => (await _read())?.refresh;

  @override
  Future<void> clear() => _storage.delete(SecureTokenStore.sessionKey);

  Future<({String access, String refresh})?> _read() async {
    final raw = await _storage.read(SecureTokenStore.sessionKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map &&
          decoded['access'] is String &&
          decoded['refresh'] is String) {
        return (
          access: decoded['access'] as String,
          refresh: decoded['refresh'] as String,
        );
      }
    } on FormatException {
      // Unreadable entry: treated as no session, like a missing one.
    }
    return null;
  }
}
