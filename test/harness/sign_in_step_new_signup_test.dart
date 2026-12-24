// The phone runs' sign-in step (integration_test/staging/driver_steps.dart)
// on the real sign-in, code, Home and sign-up pages, against a fake server.
// Test Lab run of 2026-12-24 said "code not taken" while the code was taken
// and the app had opened the sign-up page (v0.18.166): the test driver was
// not active on the test server.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/home/home.dart';

import '../../integration_test/staging/driver_steps.dart';
import '../widget/home_suite/_helpers.dart';

const _phone = '+46701234567';

/// The app from its first page, for a driver whose account is [status];
/// returns the paths it asked for.
Future<List<String>> _app(WidgetTester tester, String status) async {
  final asked = <String>[];
  final tokens = MemoryTokenStore();
  final api = ApiClient(
    client: MockClient((request) async {
      asked.add(request.url.path);
      http.Response json(int status, Map<String, Object?> body) =>
          http.Response(
            jsonEncode(body),
            status,
            headers: {'content-type': 'application/json'},
          );
      if (request.url.path == AuthRepository.requestPath) {
        return json(200, {
          'sessionId': 'otp-1',
          'expiresAt': '2030-01-01T10:00:00Z',
          'retryAfterSeconds': 30,
        });
      }
      if (request.url.path == AuthRepository.verifyPath) {
        return json(200, {
          'accessToken': 'acc-1',
          'refreshToken': 'ref-1',
          'expiresIn': 900,
          'actor': {'id': 'drv_1', 'role': 'driver'},
          'isNewDriver': false,
        });
      }
      if (request.url.path.endsWith('/driver/profile')) {
        return json(200, {
          'driverId': 'drv_1',
          'accountStatus': status,
          'onlineStatus': 'offline',
          'firstName': 'Test',
          'country': 'SE',
          'cityId': 'stockholm_lan',
          'zoneIds': <String>[],
          'categoryIds': <String>[],
          'documents': <Object>[],
          'version': 2,
        });
      }
      return json(404, {'code': 'not_found', 'message': 'x'});
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: tokens,
  );
  final auth = AuthController(
    repository: AuthRepository(api: api, tokens: tokens),
  );
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    DriverRuntimeScope(
      session: DriverSessionController(),
      homeBuilder: () => const DriverHome(),
      auth: auth,
      account: DriverAccountSession(repository: DriverAccountRepository(api)),
      signInBuilder: () => DriverSignIn(controller: auth),
      // As the app's root (lib/main.dart).
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        builder: (_, _) => MaterialApp(home: DriverSignIn(controller: auth)),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 6));
  return asked;
}

void main() {
  registerCommonSetUp();

  testWidgets('phone, code typed, verify asked once, the real Home', (
    tester,
  ) async {
    final asked = await _app(tester, 'active');
    expect(await signIn(tester, phone: _phone, code: '1234'), isNull);
    expect(find.byType(DriverHome), findsOneWidget);
    expect(asked.where((p) => p == AuthRepository.verifyPath), hasLength(1));
  });

  testWidgets('a driver who is not active: the sign-up page is named, not '
      '"code not taken"', (tester) async {
    final asked = await _app(tester, 'pending');
    final why = await signIn(tester, phone: _phone, code: '1234');
    expect(why, startsWith('signed in, but'));
    expect(why, contains('sign-up page'));
    expect(onSignUpPage(), isTrue);
    expect(find.byType(DriverHome), findsNothing);
    expect(asked.where((p) => p == AuthRepository.verifyPath), hasLength(1));
  });
}
