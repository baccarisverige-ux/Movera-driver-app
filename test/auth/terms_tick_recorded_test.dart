import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/provider_token_source.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The terms box on the sign-in page is recorded on the server
/// (`POST /account/legal/accept`): the country and version the person could
/// open on that page, once per account and version.
class _Server {
  int version = 2;
  int? reacceptFrom;

  /// The accept call: null = taken, else this status.
  int? refuse;
  bool offline = false;

  /// Holds the accept answer until completed.
  Completer<void>? hold;
  final List<Map<String, dynamic>> accepts = [];

  http.Client get client => MockClient((request) async {
    http.Response json(int status, Map<String, Object?> map) => http.Response(
      jsonEncode(map),
      status,
      headers: {'content-type': 'application/json'},
    );
    final path = request.url.path;
    if (path.startsWith('/api/v1/legal/')) {
      if (offline) throw http.ClientException('offline');
      return json(200, {
        'country': path.split('/').last,
        'version': version,
        'source': version == 0 ? 'default' : 'admin',
        'reaccept': reacceptFrom == version,
        'reacceptFrom': reacceptFrom,
        'terms': {
          'title': {'en': 'Terms'},
          'text': {'en': 'v$version'},
        },
        'privacy': {
          'title': {'en': 'Privacy'},
          'text': {'en': 'v$version'},
        },
        'company': <String, String>{},
      });
    }
    switch (path) {
      case AuthRepository.requestPath:
        return json(200, {
          'sessionId': 'otp-1',
          'expiresAt': '2030-01-01T10:00:00Z',
          'retryAfterSeconds': 30,
        });
      case AuthRepository.verifyPath || AuthRepository.providerPath:
        return json(200, {
          'accessToken': 'acc-1',
          'refreshToken': 'ref-1',
          'expiresIn': 900,
          'actor': 'driver',
          'isNewDriver': false,
        });
      case DriverLegal.acceptPath:
        accepts.add(jsonDecode(request.body) as Map<String, dynamic>);
        await hold?.future;
        if (offline) throw http.ClientException('offline');
        if (refuse case final status?) {
          return json(status, {
            'code': switch (status) {
              400 => 'validation_failed',
              409 => 'conflict',
              _ => 'internal',
            },
            'message': 'x',
            if (status == 409) 'reason': 'terms_version_not_current',
          });
        }
        return http.Response('', 204);
    }
    return json(404, {'code': 'not_found', 'message': 'x'});
  });
}

class _Tokens implements ProviderTokenSource {
  @override
  Future<ProviderIdentityToken?> obtain(String provider) async =>
      ProviderIdentityToken(provider: provider, idToken: 'id-$provider');
}

DriverLegal get _legal => DriverLegal.instance;

ApiClient _apiOf(_Server server) => ApiClient(
  client: server.client,
  baseUri: Uri.parse('https://api.test.movera.se'),
  tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
);

/// The app starts: the texts are read, nobody is signed in.
Future<void> _start(_Server server) async {
  _legal.api = _apiOf(server);
  await _legal.start(country: 'FR');
}

/// The app was closed and opens again: only the phone's storage is left.
Future<void> _restart(_Server server) async {
  _legal.reset();
  await _start(server);
}

Future<void> _pump(WidgetTester tester, _Server server) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final tokens = MemoryTokenStore();
  final auth = AuthController(
    repository: AuthRepository(
      api: ApiClient(
        client: server.client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
      ),
      tokens: tokens,
    ),
    providerTokens: _Tokens(),
  );
  await tester.pumpWidget(
    DriverRuntimeScope(
      session: DriverSessionController(),
      homeBuilder: () => const Scaffold(body: Text('Driver home')),
      auth: auth,
      signInBuilder: () => DriverSignIn(controller: auth),
      child: MaterialApp(home: DriverSignIn(controller: auth)),
    ),
  );
  await tester.pump(const Duration(seconds: 6));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tick(WidgetTester tester) async {
  final consent = find.byKey(const ValueKey('auth-consent'));
  await tester.tapAt(tester.getTopLeft(consent) + const Offset(12, 12));
  await tester.pump();
}

Future<void> _apple(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('auth-apple')));
  await _settle(tester);
  expect(find.text('Driver home'), findsOneWidget);
}

Future<void> _sms(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('auth-phone-field')),
    '070 123 45 67',
  );
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('auth-continue')));
  await _settle(tester);
  await tester.enterText(find.byKey(const ValueKey('auth-code')), '1234');
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('auth-verify')));
  await _settle(tester);
}

const _fr2 = {'country': 'FR', 'version': 2};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _legal.reset();
  });
  tearDown(() => _legal.reset());

  /// The account becomes known (`GET /driver/profile`).
  Future<void> account(WidgetTester tester, String id) async {
    _legal.useAccount(driverId: id, country: 'FR');
    await _settle(tester);
  }

  testWidgets('Apple: the ticked terms are sent once, after sign-in', (
    tester,
  ) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    // Nothing before the account is known.
    expect(server.accepts, isEmpty);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    // The profile is read again and again: never twice.
    await account(tester, 'drv_a');
    await _restart(server);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('phone and code: the ticked terms are sent', (tester) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _sms(tester);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a version published after the tick is never sent', (
    tester,
  ) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    server.version = 3;
    await _legal.refresh();
    expect(_legal.current?.version, 3);
    await _apple(tester);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('no answer: kept on the phone over a restart, sent again until '
      'taken', (tester) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    server.offline = true;
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await _restart(server);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2, _fr2]);
    server.offline = false;
    server.refuse = 500;
    await _legal.refresh();
    await _settle(tester);
    expect(server.accepts, hasLength(3));
    server.refuse = null;
    await _legal.refresh();
    await _settle(tester);
    expect(server.accepts, hasLength(4));
    // Taken: finished.
    await _legal.refresh();
    await account(tester, 'drv_a');
    expect(server.accepts, hasLength(4));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the app closed before the account was known: sent at the next '
      'start', (tester) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    await _restart(server);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('another account signs in: the kept tick is dropped, also for '
      'later', (tester) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    server.refuse = 500;
    await account(tester, 'drv_a');
    expect(server.accepts, hasLength(1));
    await _legal.signedOut();
    server.refuse = null;
    await account(tester, 'drv_b');
    await _legal.signedOut();
    await account(tester, 'drv_a');
    expect(server.accepts, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('signed out before the account was known: the tick is nobody\'s '
      'and goes', (tester) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    await _legal.signedOut();
    await account(tester, 'drv_b');
    expect(server.accepts, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('two calls at once send it once', (tester) async {
    final server = _Server()..hold = Completer<void>();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    await account(tester, 'drv_a');
    await account(tester, 'drv_a');
    server.hold!.complete();
    await _settle(tester);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('no longer the live version (409): dropped, never the newer one '
      'in its place; the new terms are asked for', (tester) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    server
      ..version = 3
      ..reacceptFrom = 3
      ..refuse = 409;
    await _apple(tester);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    expect(_legal.current?.version, 3);
    expect(_legal.screenWanted, isTrue);
    await _legal.refresh();
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('not taken as it is (400): dropped, not sent again at a return '
      'or a new start', (tester) async {
    final server = _Server();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    server.refuse = 400;
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await _legal.refresh();
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await _restart(server);
    await account(tester, 'drv_a');
    expect(server.accepts, [_fr2]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('just ticked: the same terms are not asked for again', (
    tester,
  ) async {
    final server = _Server()
      ..reacceptFrom = 2
      ..hold = Completer<void>();
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    await account(tester, 'drv_a');
    expect(_legal.screenWanted, isFalse);
    server.hold!.complete();
    await _settle(tester);
    expect(server.accepts, [_fr2]);
    expect(_legal.due, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Movera\'s draft texts (version 0) and texts never read are not '
      'sent', (tester) async {
    final server = _Server()..version = 0;
    await _start(server);
    await _pump(tester, server);
    await _tick(tester);
    await _apple(tester);
    await account(tester, 'drv_a');
    expect(server.accepts, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
