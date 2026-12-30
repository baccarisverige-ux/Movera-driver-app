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
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/core/auth/otp_challenge.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/support/support_details.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens_io.dart';
import 'package:movera/presentation/driver/auth/phone_verify.dart';
import 'package:movera/presentation/driver/auth/session_gate.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/auth/widgets/need_help.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_auth_colours.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';

/// Dark mode G6 (plan DARK-MODE-DRIVER-PLAN-2026-12-30), part 1: sign-in,
/// the code, Face ID and the sign-in sheets in light AND dark, with the
/// app's own two themes. Only colours moved: every word, action and handler
/// is as before (their own tests, unchanged, say so). Sign-in is seen
/// before a driver is signed in: Auto with no position is the phone's own
/// setting, so it must read in both.
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    // The sign-in face; and, for pictures only, the app's own text (Roboto)
    // in Inter, so the owner sees words, not the test font's boxes.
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
    if (Platform.environment['DARK_SHOTS'] != null) {
      final roboto = FontLoader('Roboto');
      for (final w in ['400', '500', '600']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await roboto.load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
  });

  final shots = Platform.environment['DARK_SHOTS'];

  /// As G5: dark reads (4.5:1, icons 3:1); light is today exactly, a text
  /// that reads below that TODAY is named in [lightToday] (light only; a
  /// key names the start of a long text);
  /// [bothModes]: named exceptions left out in both modes.
  Future<void> readable(
    WidgetTester t,
    Future<_Screen> Function(WidgetTester t) make, {
    required String shot,
    Map<String, String> lightToday = const {},
    Map<String, String> bothModes = const {},
    Size size = const Size(393, 852),
  }) async {
    final issues = <ContrastIssue>[];
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      final screen = await make(t);
      issues.addAll(
        await contrastIssuesIn(
          t,
          (_) => screen.page,
          mode: mode,
          light: moveraLightTheme(),
          dark: moveraDarkTheme(),
          size: size,
          settle: (t) async {
            for (var i = 0; i < 6; i++) {
              await t.pump(const Duration(milliseconds: 400));
            }
            await screen.settle?.call(t);
          },
        ),
      );
      await _shot(t, shots, '$shot-${mode.name}');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }
    final unexpected = [
      for (final i in issues)
        if (!bothModes.containsKey(i.text) &&
            (i.mode == ThemeMode.dark ||
                !lightToday.keys.any(i.text.startsWith)))
          i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  const today = 'light as it is today; owner decides';
  const logo = 'the Movera logo (WCAG asks no ratio of a logotype)';
  const blue =
      'white on the brand blue, the same in both modes (3.39:1 today), as '
      'the kit button';
  const off = 'a button that cannot be used; $today';
  const behind = 'behind the open sheet: not seen';
  // What reads below 4.5:1 in light TODAY on the sign-in screens (light
  // only, kept as it is).
  final signInToday = <String, String>{
    'DRIVER': '4.45:1 (65716B on EEF1E8) $today',
    '70 123 45 67': '2.50:1 (9AA79F on white, the empty field\'s hint) $today',
    'Search country or code': '2.26:1 (9AA79F on F1F4F2, a hint) $today',
    'Continue': '2.11:1 (A6A7A9 on F0F0F1) $off',
    'Verify': '1.73:1 (white on 8ECBFF) $off',
    for (final grey in [
      '2 / 3',
      '6-digit code from the SMS',
      'Movera will never call or text you',
      'No connection. Check your internet',
      'Resend code in',
      'Sent to +46',
      'Set up later in Settings',
      'Sign in to Movera faster and more securely',
      'Sign in without an SMS code.',
      "We've sent a code to your phone.",
      'You can turn it on later in Settings.',
    ])
      grey: '4.19:1 (777C86 on white) $today',
  };
  final both = {
    'M': logo,
    'vera': logo,
    'Use Face ID': blue,
    'Try again': blue,
    'Need help?': behind,
    '1 / 3': behind,
  };

  testWidgets('Sign-in: the phone step', (t) async {
    await readable(
      t,
      (t) async => const _Screen(DriverSignIn()),
      shot: 'g6-sign-in',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('Sign-in: terms ticked, a number typed', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        const DriverSignIn(),
        settle: (t) async {
          await t.enterText(
            find.byKey(const ValueKey('auth-phone-field')),
            '701234567',
          );
          await t.tap(find.byKey(const ValueKey('auth-consent-box')));
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        },
      ),
      shot: 'g6-sign-in-ready',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('Sign-in: welcome back with Face ID', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        DriverSignIn(
          // The phone build's screens (as test/auth does).
          quick:
              (BiometricQuick(
                    block: (other) => BiometricQuickBlock(
                      method: BiometricMethod.faceId,
                      maskedPhone: '+46 •• ••• 67',
                      busy: false,
                      error: 'Face ID sign-in did not work. Try again.',
                      onUnlock: () {},
                      onOtherMethod: other,
                    ),
                    back: (onBack) => BiometricBackLink(
                      method: BiometricMethod.faceId,
                      onTap: onBack,
                    ),
                  )
                  as dynamic),
        ),
      ),
      shot: 'g6-sign-in-face-id',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('Sign-in: signing in after the scan', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        DriverSignIn(
          // The phone build's screens (as test/auth does).
          quick:
              (BiometricQuick(
                    block: (other) => BiometricSigningInBlock(onCancel: () {}),
                    back: (onBack) => BiometricBackLink(
                      method: BiometricMethod.faceId,
                      onTap: onBack,
                    ),
                  )
                  as dynamic),
        ),
      ),
      shot: 'g6-sign-in-signing',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('The code step', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        DriverPhoneVerification(controller: _auth(), challenge: _challenge()),
        settle: (t) async {
          await t.enterText(find.byKey(const ValueKey('auth-code')), '482');
          await t.pump(const Duration(milliseconds: 400));
        },
      ),
      shot: 'g6-code',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('Face ID: the choice', (t) async {
    await readable(
      t,
      (t) async =>
          const _Screen(BiometricChoiceScreen(method: BiometricMethod.faceId)),
      shot: 'g6-face-id-choice',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('Signed in, the account does not load', (t) async {
    await readable(
      t,
      (t) async => _Screen(await _gate()),
      shot: 'g6-gate',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('Need help? sheet', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        const Scaffold(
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
        settle: (t) async {
          await t.tap(find.byKey(const ValueKey('auth-need-help')));
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
        },
      ),
      shot: 'g6-need-help',
      lightToday: signInToday,
      bothModes: both,
    );
  });

  testWidgets('The country and language sheets', (t) async {
    for (final (key, shot) in const [
      ('auth-phone-country', 'g6-country-sheet'),
      ('auth-language', 'g6-language-sheet'),
    ]) {
      await readable(
        t,
        (t) async => _Screen(
          const DriverSignIn(),
          settle: (t) async {
            await t.tap(find.byKey(ValueKey(key)));
            for (var i = 0; i < 4; i++) {
              await t.pump(const Duration(milliseconds: 300));
            }
          },
        ),
        shot: shot,
        lightToday: signInToday,
        bothModes: {
          ...both,
          for (final under in [
            'By continuing you accept the terms and privacy policy',
            "We'll text you a 6-digit code.",
            'icon U+F720',
          ])
            under: behind,
        },
      );
    }
  });

  testWidgets('before sign-in, Auto at night with nothing known shows '
      'sign-in dark, even on a phone set to light', (t) async {
    // TestFlight 123: Auto with no position at all follows the phone's
    // clock (PROPOSAL, dark 18:00 to 07:00), no longer the phone's setting.
    final mode = DriverAppearance.themeModeFor(
      AppearanceMode.auto,
      now: DateTime(2026, 12, 30, 20),
      enabled: true,
    );
    expect(mode, ThemeMode.dark);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: moveraLightTheme(),
        darkTheme: moveraDarkTheme(),
        themeMode: mode,
        home: const DriverSignIn(),
      ),
    );
    await t.pump(const Duration(seconds: 2));
    final page = t.widget<Scaffold>(find.byType(Scaffold).first);
    expect(page.backgroundColor, AuthPalette.dark.ground);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });

  test('light is today: the palette equals AuthColors', () {
    const l = AuthPalette.light;
    expect(l.ink, const Color(0xFF111214));
    expect(l.ground, const Color(0xFFEEF1E8));
    expect(l.green, const Color(0xFF147A50));
    expect(l.muted, const Color(0xFF65716B));
  });
}

class _Screen {
  const _Screen(this.page, {this.settle});

  final Widget page;
  final Future<void> Function(WidgetTester t)? settle;
}

Future<void> _shot(WidgetTester t, String? dir, String name) async {
  if (dir == null) return;
  final render = t.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await t.runAsync(() async {
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

AuthController _auth() {
  final store = MemoryTokenStore();
  return AuthController(
    repository: AuthRepository(
      api: ApiClient(
        client: MockClient(
          (r) async => http.Response('{"code":"not_found","message":"x"}', 404),
        ),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: store,
      ),
      tokens: store,
    ),
  );
}

OtpChallenge _challenge() => OtpChallenge(
  sessionId: 's1',
  phone: '+46701234567',
  expiresAt: DateTime.now().add(const Duration(minutes: 5)),
  retryAfter: const Duration(seconds: 45),
  codeLength: 6,
);

Future<Widget> _gate() async {
  final tokens = MemoryTokenStore();
  await tokens.save(access: 'a', refresh: 'r');
  final api = ApiClient(
    client: MockClient(
      (request) async => request.url.path == DriverAccountRepository.profilePath
          ? http.Response(
              jsonEncode({'code': 'unavailable', 'message': 'x'}),
              503,
              headers: {'content-type': 'application/json'},
            )
          : http.Response('', 204),
    ),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: tokens,
  );
  return DriverSessionGate(
    auth: AuthController(
      repository: AuthRepository(api: api, tokens: tokens),
    ),
    homeBuilder: () => const Text('home'),
    signInBuilder: () => const Text('sign in'),
    account: DriverAccountSession(repository: DriverAccountRepository(api)),
  );
}
