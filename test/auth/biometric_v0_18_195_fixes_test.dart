import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/core/auth/signed_out_notice.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens.dart';

import 'biometric_sign_in_v0_18_189_test.dart' show World;

/// Contract v0.18.195 (job 0.18.189, `contract.json#biometricSignIn`):
/// written before the code.
/// - Revoke fix 2 (owner 2026-12-02, `apps.endedByMovera`): on the branch a
///   session ended by Movera still started the Face ID scan (the server then
///   refused it), and a 429 on the refresh deleted the token.
/// - Owner 2026-11-30 (`apps.askSignedIn`): a driver already signed in was
///   never asked; now "Använd Face ID?" once on open, Ja / Inte nu, no body.
void main() {
  setUp(() {
    DriverAppTexts.language = 'sv';
    SignedOutNotice.clear();
  });
  tearDown(() {
    DriverAppTexts.language = 'en';
    SignedOutNotice.clear();
  });

  Widget host(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  group('revoke fix 2: a session ended by Movera goes straight to SMS', () {
    for (final reason in [
      'signed_out_by_movera',
      'session_ended',
      'refresh_token_reused',
      'signed_in_elsewhere',
      null,
    ]) {
      testWidgets('401 $reason: no scan, the token goes, the SMS sign-in', (
        tester,
      ) async {
        final w = World();
        await tester.runAsync(() => w.bio.enable(reason: 'x'));
        SignedOutNotice.sessionRefused(reason);
        await tester.pumpWidget(
          host(
            BiometricUnlockGate(
              auth: w.auth,
              service: w.bio,
              signIn: () => const Text('SMS SIGN IN'),
              onSignedIn: (_) async {},
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        expect(w.vault.reads, 0, reason: 'never a scan the server refuses');
        expect(find.text('SMS SIGN IN'), findsOneWidget);
        expect(await tester.runAsync(w.bio.isOn), isFalse);
        expect(w.vault.token, isNull);
      });
    }

    testWidgets('401 session_expired: the scan starts (Face ID, no SMS)', (
      tester,
    ) async {
      final w = World();
      await tester.runAsync(() => w.bio.enable(reason: 'x'));
      SignedOutNotice.sessionRefused('session_expired');
      var entered = 0;
      await tester.pumpWidget(
        host(
          BiometricUnlockGate(
            auth: w.auth,
            service: w.bio,
            signIn: () => const Text('SMS SIGN IN'),
            onSignedIn: (_) async => entered++,
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(w.vault.reads, 1);
      expect(entered, 1);
    });

    for (final status in [408, 429]) {
      test('refresh $status is not a refusal: the token stays', () async {
        final w = World(refreshStatus: status, refreshReason: 'busy');
        await w.bio.enable(reason: 'x');
        final result = await w.bio.unlock(reason: 'x', save: (s) async => s);
        expect(result.state, BiometricUnlockState.offline);
        expect(await w.bio.isOn(), isTrue);
      });
    }

    for (final status in [401, 403, 404, 410]) {
      test('refresh $status: final, the token goes', () async {
        final w = World(
          refreshStatus: status,
          refreshReason: 'biometric_revoked',
        );
        await w.bio.enable(reason: 'x');
        final result = await w.bio.unlock(reason: 'x', save: (s) async => s);
        expect(result.state, BiometricUnlockState.refused);
        expect(await w.bio.isOn(), isFalse);
      });
    }
  });

  group('owner 2026-11-30: "Använd Face ID?" once on open', () {
    Future<void> openHome(WidgetTester tester, World w) async {
      await tester.pumpWidget(
        host(
          BiometricAskOnOpen(
            service: w.bio,
            child: const Scaffold(body: Text('HOME')),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the title, Ja and Inte nu; no body text; asked only once', (
      tester,
    ) async {
      final w = World();
      await openHome(tester, w);
      expect(find.byKey(const ValueKey('bio-ask-on-open')), findsOneWidget);
      expect(find.text('Använd Face ID?'), findsOneWidget);
      expect(find.text('Ja'), findsOneWidget);
      expect(find.text('Inte nu'), findsOneWidget);
      expect(find.text('Logga in utan SMS-kod.'), findsNothing);
      expect(find.text('Använd Face ID nästa gång?'), findsNothing);
      await tester.tap(find.text('Inte nu'));
      await tester.pumpAndSettle();
      expect(find.text('HOME'), findsOneWidget);
      expect(w.prefs.values['movera_bio_offers'], '1');
      // the next open: not again
      await tester.pumpWidget(const SizedBox());
      await openHome(tester, w);
      expect(find.text('Använd Face ID?'), findsNothing);
    });

    testWidgets('Ja turns Face ID on', (tester) async {
      final w = World();
      await openHome(tester, w);
      await tester.runAsync(() async {
        await tester.tap(find.text('Ja'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(await tester.runAsync(w.bio.isOn), isTrue);
    });

    test(
      'at most 2 offers in all: one after SMS + one on open, then never',
      () async {
        final w = World();
        await w.bio.offered(); // the sheet after an SMS sign-in, Inte nu
        expect(await w.bio.shouldAskOnOpen(), isTrue);
        await w.bio.askedOnOpen();
        expect(await w.bio.shouldAskOnOpen(), isFalse);
        expect(await w.bio.shouldOffer(), isFalse, reason: '2 offers used');
      },
    );

    test(
      'not asked when 2 offers are used, when it is on, or with no biometrics',
      () async {
        final a = World();
        await a.bio.offered();
        await a.bio.offered();
        expect(await a.bio.shouldAskOnOpen(), isFalse);
        final b = World();
        await b.bio.enable(reason: 'x');
        expect(await b.bio.shouldAskOnOpen(), isFalse);
        final c = World();
        c.device.has = null;
        expect(await c.bio.shouldAskOnOpen(), isFalse);
      },
    );

    test('not asked on open right after an SMS sign-in in this run', () async {
      final w = World();
      await w.bio.afterSmsSignIn();
      expect(await w.bio.shouldAskOnOpen(), isFalse);
    });

    test('askTitle is the contract\'s, in sv / fr / en', () {
      final contract =
          jsonDecode(File('contracts/contract.json').readAsStringSync())
              as Map<String, dynamic>;
      final ask =
          ((contract['biometricSignIn'] as Map)['texts'] as Map)['askTitle']
              as Map;
      for (final lang in ['sv', 'fr', 'en']) {
        DriverAppTexts.language = lang;
        expect(
          tr.bioAskTitle('Face ID'),
          (ask[lang] as String).replaceAll('{method}', 'Face ID'),
        );
      }
      expect(ask['sv'], 'Använd {method}?');
    });
  });
}
