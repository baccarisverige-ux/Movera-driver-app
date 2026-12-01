import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/l10n/app_localizations_profile.dart';
import 'package:movera/presentation/driver/auth/reactivated_welcome.dart';

/// Contract v0.18.188 (`contract.json#deletionFollowUp.reactivation`; owner
/// 2026-11-29 "a driver who deleted his account can REACTIVATE it within the
/// 30 days, for example by signing in again with SMS"): the delete screen and
/// the confirm step say it can be undone by signing in within 30 days, the
/// sign-in reads `reactivated`, and a one-time welcome-back message shows.
/// TEXTS ARE PROPOSED: the owner OKs them before merge.
void main() {
  test(
    'the delete texts say it can be undone within 30 days (sv / fr / en)',
    () {
      final sv = lookupProfileLocalizations(const Locale('sv'));
      final fr = lookupProfileLocalizations(const Locale('fr'));
      final en = lookupProfileLocalizations(const Locale('en'));
      expect(
        sv.acctDeleteBody,
        contains('logga in igen med ditt nummer inom 30 dagar'),
      );
      expect(sv.acctDeleteConfirmBody, contains('logga in igen inom 30 dagar'));
      expect(sv.acctDeleteConfirmBody, isNot(contains('inte att ångra')));
      expect(fr.acctDeleteBody, contains('dans les 30 jours'));
      expect(fr.acctDeleteConfirmBody, contains('dans les 30 jours'));
      expect(en.acctDeleteBody, contains('within 30 days'));
      expect(en.acctDeleteConfirmBody, contains('within 30 days'));
      expect(
        sv.acctReactivatedWelcome,
        'Välkommen tillbaka! Ditt konto är aktivt igen.',
      );
      expect(
        fr.acctReactivatedWelcome,
        'Bon retour ! Votre compte est de nouveau actif.',
      );
      expect(
        en.acctReactivatedWelcome,
        'Welcome back! Your account is active again.',
      );
    },
  );

  Future<AuthRepository> repo(Map<String, Object?> answer) async {
    final store = MemoryTokenStore();
    final api = ApiClient(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode(answer),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: store,
    );
    return AuthRepository(api: api, tokens: store);
  }

  test('the sign-in reads reactivated (absent = false)', () async {
    final tokens = {
      'accessToken': 'a',
      'refreshToken': 'r',
      'expiresIn': 900,
      'actor': 'driver',
      'isNewDriver': false,
    };
    final back = await (await repo({
      ...tokens,
      'reactivated': true,
    })).verify('+46700000000', 's', '1234');
    expect(back.reactivated, isTrue);
    final normal = await (await repo(
      tokens,
    )).verify('+46700000000', 's', '1234');
    expect(normal.reactivated, isFalse);
  });

  testWidgets(
    'the welcome-back message shows once after a reactivating sign-in',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: ProfileLocalizations.localizationsDelegates,
          supportedLocales: ProfileLocalizations.supportedLocales,
          locale: const Locale('sv'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showReactivatedWelcome(context),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(find.byKey(const ValueKey('reactivated-welcome')), findsOneWidget);
      // The app language (DriverLanguage) picks the text: here the default.
      expect(find.text(ptr.acctReactivatedWelcome), findsOneWidget);
    },
  );

  test(
    'enterDriverApp shows the welcome when the sign-in says reactivated',
    () {
      final src = File(
        'lib/presentation/driver/auth/auth_navigation.dart',
      ).readAsStringSync();
      expect(src, contains('signInResult?.reactivated'));
      expect(src, contains('showReactivatedWelcome'));
    },
  );
}
