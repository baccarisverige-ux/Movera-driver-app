import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/auth/biometric/biometric_platform_web.dart' as web;
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens_web.dart'
    as web_screens;

import 'biometric_sign_in_v0_18_189_test.dart' show World;

/// Fable round 5 decision (web bundle budget): the web build gets stubs in place of the Face ID platform and screens
/// (conditional exports), so no Face ID code ships on the web. They say "not available" everywhere: no method, no
/// scan, no token, the sign-in screen as today, no settings row, no choice screen.
void main() {
  test('platform stub: no method, no scan, no token, no prefs', () async {
    expect(await web.LocalAuthDevice().method(ios: true), isNull);
    expect(await web.LocalAuthDevice().confirm('x'), isFalse);
    expect(await web.AndroidKeystoreVault().confirmStrong('x'), isFalse);
    await expectLater(
      web.AndroidKeystoreVault().read(reason: 'x'),
      throwsA(
        isA<BiometricCancelled>().having((e) => e.kind, 'kind', 'unavailable'),
      ),
    );
    await expectLater(
      web.SecureBiometricVault().write('t', reason: 'x'),
      throwsA(
        isA<BiometricCancelled>().having((e) => e.kind, 'kind', 'unavailable'),
      ),
    );
    await web.SecureBiometricVault().delete();
    await web.AndroidKeystoreVault.dropLegacy();
    final prefs = web.SecureBiometricPrefs();
    await prefs.write('k', 'v');
    expect(await prefs.read('k'), isNull);
    expect(await prefs.readOrThrow('k'), isNull);
  });

  testWidgets(
    'screens stub: today\'s sign-in screen, no row, no choice screen',
    (tester) async {
      final w = World();
      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              web_screens.BiometricUnlockGate(
                auth: w.auth,
                signIn: (quick) => Text(quick == null ? 'TODAY' : 'FACE ID'),
              ),
              const web_screens.BiometricAskOnOpen(child: Text('HOME')),
              const web_screens.BiometricSettingRow(),
            ],
          ),
        ),
      );
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('FACE ID'), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      final context = tester.element(find.text('HOME'));
      expect(await web_screens.openBiometricChoiceFromPush(context), isFalse);
      await web_screens.offerBiometricSignIn(context, phone: '+46701234567');
      await tester.pump();
      expect(find.byType(Dialog), findsNothing);
    },
  );
}
