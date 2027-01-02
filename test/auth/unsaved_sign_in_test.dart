// The phone cannot save a renewed sign-in: the newest pair is the session
// until a later save succeeds; the older pair in the store is never used.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/secure_token_store.dart';

/// A phone store whose reads, writes and deletes can fail.
class _Store implements SecureKeyValue {
  final values = <String, String>{};
  bool writes = true;
  bool reads = true;
  Completer<void>? hold;

  String? get refresh => switch (values[SecureTokenStore.sessionKey]) {
    final saved? => RegExp(r'r\d+').firstMatch(saved)?.group(0),
    null => null,
  };

  @override
  Future<String?> read(String key) async =>
      reads ? values[key] : throw StateError('not readable');

  @override
  Future<void> write(String key, String value) async {
    final works = writes;
    await hold?.future;
    if (!works) throw StateError('store full');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// The server's rule: each refresh token once. An older one is taken once
/// more, the next time it ends the session.
class _Server {
  int issued = 1;
  String good = 'a1';
  bool olderTaken = false;
  final sent = <String>[];

  void accessOver() => good = 'none';

  Future<http.Response> handle(http.Request r) async {
    if (r.url.path != ApiClient.refreshPath) {
      return r.headers['authorization'] == 'Bearer $good'
          ? http.Response('{}', 200)
          : http.Response('{"code":"unauthenticated"}', 401);
    }
    final used = (jsonDecode(r.body) as Map)['refreshToken'] as String;
    sent.add(used);
    if (used != 'r$issued') {
      if (olderTaken) {
        return http.Response(
          '{"code":"unauthenticated","reason":"refresh_token_reused"}',
          401,
        );
      }
      olderTaken = true;
    }
    issued++;
    good = 'a$issued';
    return http.Response(
      jsonEncode({'accessToken': good, 'refreshToken': 'r$issued'}),
      200,
    );
  }
}

void main() {
  late _Store store;
  late SecureTokenStore tokens;
  late _Server server;
  late ApiClient api;
  late int ended;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    store = _Store();
    tokens = SecureTokenStore(native: store);
    server = _Server();
    ended = 0;
    api = ApiClient(
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      onSessionExpired: () async => ended++,
      client: MockClient(server.handle),
    );
    await tokens.save(access: 'a1', refresh: 'r1');
  });

  /// The access token is over (15 minutes later); the next call renews.
  Future<void> renew() async {
    server.accessOver();
    try {
      await api.get('/api/v1/driver/profile');
    } catch (_) {
      // The session's end is what the tests look at.
    }
  }

  test('T1 the phone cannot save the renewed sign-in: each renewal sends '
      'the newest token, still signed in', () async {
    store.writes = false;
    await renew();
    await renew();
    await renew();
    expect(server.sent, ['r1', 'r2', 'r3']);
    expect(ended, 0);
    expect(await tokens.readAccess(), 'a4');
    expect(store.refresh, 'r1', reason: 'nothing else was written');
  });

  test('the save fails once and works again: the store holds the newest '
      'and is read again', () async {
    store.writes = false;
    await renew();
    store.writes = true;
    await renew();
    expect(server.sent, ['r1', 'r2']);
    expect(store.refresh, 'r3');
    // What the store holds is what is read now.
    await tokens.clear();
    expect(await tokens.readRefresh(), isNull);
    await tokens.save(access: 'a9', refresh: 'r9');
    store.values[SecureTokenStore.sessionKey] = store
        .values[SecureTokenStore.sessionKey]!
        .replaceAll('r9', 'r10');
    expect(await tokens.readRefresh(), 'r10');
  });

  test('a save failed, a later one worked, then the store cannot be read: '
      'the older pair is not handed out', () async {
    store.writes = false;
    await tokens.save(access: 'a2', refresh: 'r2');
    store.writes = true;
    await tokens.save(access: 'a3', refresh: 'r3');
    store.reads = false;
    expect(await tokens.readRefresh(), isNull);
    store.reads = true;
    expect(await tokens.readRefresh(), 'r3');
  });

  test('the store cannot be read but saves work: as before, no pair for '
      'that call, the saved one afterwards', () async {
    store.reads = false;
    expect(await tokens.readRefresh(), isNull);
    expect(await tokens.readAccess(), isNull);
    store.reads = true;
    expect(await tokens.readRefresh(), 'r1');
  });

  test('signed out while a failing save is on its way: nothing is '
      'kept', () async {
    store
      ..writes = false
      ..hold = Completer<void>();
    final save = tokens.save(access: 'a2', refresh: 'r2');
    await tokens.clear();
    store.hold!.complete();
    await save;
    expect(await tokens.readRefresh(), isNull);
    expect(await tokens.readAccess(), isNull);
  });

  test('signed out with a pair only in memory: gone, and the next sign-in '
      'is the session', () async {
    store.writes = false;
    await tokens.save(access: 'a2', refresh: 'r2');
    await tokens.clear();
    expect(await tokens.readRefresh(), isNull);
    store.writes = true;
    await tokens.save(access: 'a5', refresh: 'r5');
    expect(await tokens.readRefresh(), 'r5');
  });

  test('two calls need a renewal at the same moment while saves fail: one '
      'renewal, the newest token', () async {
    store.writes = false;
    await renew();
    server.accessOver();
    await Future.wait([
      api.get('/api/v1/driver/profile'),
      api.get('/api/v1/driver/events'),
    ]);
    expect(server.sent, ['r1', 'r2']);
    expect(ended, 0);
  });

  test('an older save that fails late does not replace the newer saved '
      'pair', () async {
    final late = store.hold = Completer<void>();
    store.writes = false;
    final older = tokens.save(access: 'a2', refresh: 'r2');
    store
      ..hold = null
      ..writes = true;
    await tokens.save(access: 'a3', refresh: 'r3');
    late.complete();
    await older;
    expect(await tokens.readRefresh(), 'r3');
  });

  test('the app is started again with a store that never took the new '
      'pair: the old pair is all there is', () async {
    store.writes = false;
    await renew();
    final again = SecureTokenStore(native: store);
    expect(await again.readRefresh(), 'r1');
  });
}
