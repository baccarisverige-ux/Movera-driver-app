// Job 21 (session G, report G14): a token renewal that began before a
// sign-out must not save its new pair after it. Before: the renewal answered
// 200 after clear() and _performRefresh saved the pair, so the next start
// was signed in again. Now an answer that began before a sign-out is
// dropped, ends no session, and a newer sign-in stays. The same repair as
// the rider app (claude/acct2-g-signout-wins, 1195edfc).
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/secure_token_store.dart';
import 'package:movera/core/auth/token_store.dart';

/// An API whose renewal answers are held until the test lets them go.
class _Server {
  final gates = <Completer<void>>[];
  final refreshStarted = StreamController<int>.broadcast();
  var refreshes = 0;

  http.Client get client => MockClient((request) async {
    if (request.url.path == ApiClient.refreshPath) {
      final n = ++refreshes;
      final gate = Completer<void>();
      gates.add(gate);
      refreshStarted.add(n);
      await gate.future;
      return http.Response(
        jsonEncode({'accessToken': 'a${n + 1}', 'refreshToken': 'r${n + 1}'}),
        200,
      );
    }
    // Only the first pair is refused: a new access token is accepted.
    if (request.headers['Authorization'] == 'Bearer a1') {
      return http.Response(jsonEncode({'code': 'UNAUTHORIZED'}), 401);
    }
    return http.Response(jsonEncode({'ok': true}), 200);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final secure in const [false, true]) {
    final name = secure ? 'SecureTokenStore' : 'MemoryTokenStore';

    Future<TokenStore> store() async {
      final TokenStore tokens = secure
          ? SecureTokenStore(override: MemoryTokenStore())
          : MemoryTokenStore();
      await tokens.save(access: 'a1', refresh: 'r1');
      return tokens;
    }

    ApiClient api(_Server server, TokenStore tokens, [void Function()? end]) =>
        ApiClient(
          client: server.client,
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: tokens,
          onSessionExpired: () async => end?.call(),
        );

    test('$name: a renewal answer that lands after a sign-out is dropped; '
        'the driver stays signed out', () async {
      final server = _Server();
      final tokens = await store();
      var expired = 0;
      final client = api(server, tokens, () => expired++);
      final started = server.refreshStarted.stream.first;
      final outcome = client
          .get('/api/v1/driver/me')
          .then((_) => 'ok', onError: (_) => 'failed');
      await started;
      await tokens.clear(); // the driver signs out meanwhile
      server.gates.single.complete();
      expect(await outcome, 'failed');
      expect(await tokens.readAccess(), isNull);
      expect(await tokens.readRefresh(), isNull);
      expect(expired, 0, reason: 'no "session expired" on top');
    });

    test(
      '$name: the same through renewAccess (offer feed, trip stream)',
      () async {
        final server = _Server();
        final tokens = await store();
        var expired = 0;
        final client = api(server, tokens, () => expired++);
        final started = server.refreshStarted.stream.first;
        final renewal = client.renewAccess();
        await started;
        await tokens.clear();
        server.gates.single.complete();
        await renewal;
        expect(await tokens.readRefresh(), isNull);
        expect(expired, 0);
      },
    );

    test('$name: control, no sign-out: the new pair is saved', () async {
      final server = _Server();
      final tokens = await store();
      final client = api(server, tokens);
      final started = server.refreshStarted.stream.first;
      final call = client.get('/api/v1/driver/me');
      await started;
      server.gates.single.complete();
      expect(await call, {'ok': true});
      expect(await tokens.readAccess(), 'a2');
      expect(await tokens.readRefresh(), 'r2');
    });

    test(
      '$name: a sign-out and a new sign-in between: the old answer '
      'neither saves nor ends the new session; a later renewal saves',
      () async {
        final server = _Server();
        final tokens = await store();
        var expired = 0;
        final client = api(server, tokens, () => expired++);
        final first = server.refreshStarted.stream.first;
        final call1 = client
            .get('/api/v1/driver/me')
            .then((_) => 'ok', onError: (_) => 'failed');
        await first;
        await tokens.clear();
        await tokens.save(access: 'a1', refresh: 'r1b');
        server.gates[0].complete();
        expect(await call1, 'failed');
        expect(await tokens.readAccess(), 'a1');
        expect(await tokens.readRefresh(), 'r1b');
        expect(expired, 0);
        final second = server.refreshStarted.stream.first;
        final call2 = client.get('/api/v1/driver/me');
        await second;
        server.gates[1].complete();
        expect(await call2, {'ok': true});
        expect(await tokens.readRefresh(), 'r3');
      },
    );
  }

  // As the rider's G13: the secure save fails and falls back to memory. A
  // sign-out that lands while that save is on its way must keep no pair.
  test('job 24: a sign-out during the token reads (before the renewal is '
      'sent) still drops its answer', () async {
    final server = _Server();
    final tokens = _SlowRead();
    await tokens.save(access: 'a1', refresh: 'r1');
    var expired = 0;
    final client = ApiClient(
      client: server.client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      onSessionExpired: () async => expired++,
    );
    final outcome = client
        .get('/api/v1/driver/me')
        .then((_) => 'ok', onError: (_) => 'failed');
    await tokens.reading.future;
    await tokens.clear(); // the driver signs out during the read
    tokens.gate.complete();
    await server.refreshStarted.stream.first;
    server.gates.single.complete();
    expect(await outcome, 'failed');
    expect(await tokens.readAccess(), isNull);
    expect(expired, 0);
  });

  test('SecureTokenStore: a sign-out during a failing secure save keeps no '
      'pair in memory', () async {
    final failing = _FailingSave();
    final tokens = SecureTokenStore(override: failing);
    final save = tokens.save(access: 'a9', refresh: 'r9');
    await Future<void>.delayed(Duration.zero);
    await tokens.clear(); // the driver signs out meanwhile
    failing.gate.complete();
    await save;
    expect(await tokens.readAccess(), isNull);
    expect(await tokens.readRefresh(), isNull);
  });

  test('SecureTokenStore: control, a failing save with no sign-out keeps '
      'the pair in memory for this run', () async {
    final failing = _FailingSave();
    final tokens = SecureTokenStore(override: failing);
    final save = tokens.save(access: 'a9', refresh: 'r9');
    failing.gate.complete();
    await save;
    expect(await tokens.readRefresh(), 'r9');
  });
}

/// Job 24: a store whose refresh-token read has read the old token but
/// hands it out late; a sign-out can land during that wait.
class _SlowRead implements TokenStore, SignOutCount {
  final _inner = MemoryTokenStore();
  final gate = Completer<void>();
  final reading = Completer<void>();
  @override
  int get signOuts => _inner.signOuts;
  @override
  Future<void> save({required String access, required String refresh}) =>
      _inner.save(access: access, refresh: refresh);
  @override
  Future<String?> readAccess() => _inner.readAccess();
  @override
  Future<String?> readRefresh() async {
    final value = await _inner.readRefresh();
    if (!reading.isCompleted) reading.complete();
    await gate.future;
    return value;
  }

  @override
  Future<void> clear() => _inner.clear();
}

/// A secure store whose save fails late, and whose reads fail too (the
/// Keychain is not there), so reads come from the memory fallback.
class _FailingSave implements TokenStore {
  final gate = Completer<void>();
  @override
  Future<void> save({required String access, required String refresh}) async {
    await gate.future;
    throw StateError('keychain refused');
  }

  @override
  Future<String?> readAccess() async => throw StateError('no keychain');
  @override
  Future<String?> readRefresh() async => throw StateError('no keychain');
  @override
  Future<void> clear() async {}
}
