import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/core/support/support_details.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens_io.dart';
import 'package:movera/presentation/driver/auth/phone_verify.dart';
import 'package:movera/presentation/driver/auth/session_gate.dart';
import 'package:movera/presentation/driver/auth/widgets/need_help.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:pinput/pinput.dart';

/// P6 pictures 18 (the code page), 19 (the Need help? sheet), wall4, 26
/// (Face ID) and 27 (No connection), wall5, approved 24 Dec, in the new
/// design.
/// SIGNUP_PICTURES set to a folder writes its picture (393 x 852, en) to put
/// beside the approved one; nothing is written in CI. The checks run always.
final String? _out = Platform.environment['SIGNUP_PICTURES'];

AuthController _auth() {
  final client = MockClient((request) async {
    if (request.url.path == AuthRepository.requestPath) {
      return http.Response(
        jsonEncode({
          'sessionId': 'otp-1',
          'expiresAt': '2030-01-01T10:00:00Z',
          'retryAfterSeconds': 42,
          'codeLength': 6,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return http.Response('{"code":"not_found","message":"x"}', 404);
  });
  final store = MemoryTokenStore();
  return AuthController(
    repository: AuthRepository(
      api: ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: store,
      ),
      tokens: store,
    ),
  );
}

Future<void> _inter() async {
  final loader = FontLoader('Inter');
  for (final w in [400, 500, 600]) {
    loader.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await loader.load();
  // The language switch keeps today's font.
  final urbanist = FontLoader('Urbanist');
  for (final w in [500, 600, 800]) {
    urbanist.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/urbanist/Urbanist-$w.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await urbanist.load();
}

void main() {
  setUpAll(_inter);

  testWidgets('18 code: white page, blue dots, grey boxes, the boxes\' name, '
      'Verify, resend and the note', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = _auth();
    final challenge = await auth.requestCode('+46700000000');
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Inter'),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: DriverPhoneVerification(
              controller: auth,
              challenge: challenge,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byKey(const ValueKey('auth-code')), '482');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Enter your code'), findsOneWidget);
    expect(find.text('6-digit code from the SMS'), findsOneWidget);
    expect(
      tester.widget<Pinput>(find.byKey(const ValueKey('auth-code'))).length,
      6,
    );
    final verify = find.byKey(const ValueKey('auth-verify'));
    expect(tester.widget<MoveraButton>(verify).onTap, isNull);
    expect(
      tester.getRect(find.byKey(const ValueKey('auth-resend-wait'))).top,
      greaterThan(tester.getRect(verify).bottom),
    );
    await _write(tester, key, '18-code');
  });

  testWidgets('19 need help: the shared sheet, one row per detail, the name '
      'at the left and the detail at the right', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Inter'),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment(0, .6),
                child: NeedHelpLink(
                  details: SupportDetails(
                    email: 'support@example.com',
                    phone: '+46 8 000 00 00',
                    company: 'Movera',
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('auth-need-help')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Need help?'), findsNWidgets(2));
    final name = tester.getRect(find.text('Company'));
    final detail = tester.getRect(find.text('Movera'));
    expect(detail.left, greaterThan(name.right));
    expect((detail.center.dy - name.center.dy).abs(), lessThan(4));
    expect(find.byKey(const ValueKey('auth-need-help-close')), findsOneWidget);
    await _write(tester, key, '19-need-help');
  });

  testWidgets('26 Face ID: the face in a blue circle, title, text, Use and '
      "Don't use, the grey lines, the privacy link", (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Inter'),
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: BiometricChoiceScreen(method: BiometricMethod.faceId),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Sign in with Face ID'), findsOneWidget);
    final use = tester.getRect(find.byKey(const ValueKey('bio-choice-use')));
    final no = tester.getRect(find.byKey(const ValueKey('bio-choice-no')));
    expect(no.top, greaterThan(use.bottom));
    expect(use.height, closeTo(45.6, .5));
    expect(
      tester.getRect(find.byKey(const ValueKey('bio-choice-privacy'))).top,
      greaterThan(no.bottom),
    );
    expect(find.byTooltip('Back'), findsOneWidget);
    await _write(tester, key, '26-face-id');
  });

  testWidgets('27 no connection: the crossed cloud, title, text, Try again, '
      'Contact support and Sign out', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tokens = MemoryTokenStore();
    await tokens.save(access: 'a', refresh: 'r');
    final api = ApiClient(
      client: MockClient(
        (request) async =>
            request.url.path == DriverAccountRepository.profilePath
            ? http.Response(
                '{"code":"unavailable","message":"x"}',
                503,
                headers: {'content-type': 'application/json'},
              )
            : http.Response('', 204),
      ),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    );
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Inter'),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: DriverSessionGate(
              auth: AuthController(
                repository: AuthRepository(api: api, tokens: tokens),
              ),
              homeBuilder: () => const Text('home'),
              signInBuilder: () => const Text('sign in'),
              account: DriverAccountSession(
                repository: DriverAccountRepository(api),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Couldn’t load your account.'), findsOneWidget);
    final retry = tester.getRect(find.byKey(const ValueKey('gate-retry')));
    final support = tester.getRect(find.byKey(const ValueKey('gate-support')));
    final out = tester.getRect(find.byKey(const ValueKey('gate-sign-out')));
    expect(support.top, greaterThan(retry.bottom));
    expect(out.top, greaterThan(support.bottom));
    expect(retry.height, closeTo(45.6, .5));
    await _write(tester, key, '27-no-connection');
  });
}

/// Writes the picture when SIGNUP_PICTURES names a folder.
Future<void> _write(WidgetTester tester, GlobalKey key, String name) async {
  if (_out == null) return;
  final render =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: 3.069);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}
