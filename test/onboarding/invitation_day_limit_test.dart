// Row L-INVITE-DAY-LIMIT (contract driverOnboarding.fleetInvitations
// .dailyLimit): a fleet that sent the most invitations allowed in 24 hours
// said "Too many tries. Wait about an hour", which is not true. The sheet
// says what the server answered: how many, and from when the next one can
// be sent. The number always comes from the server.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/account/fleet_invitations.dart';
import 'package:movera/widgets/movera_page.dart';

/// Whether every word of the last error line was on the screen.
bool _whole = true;

/// Opens the sheet, sends one invitation, and returns the error line the owner reads.
Future<String> _said(
  WidgetTester tester, {
  String reason = 'fleet_invite_limit',
  List<String> details = const ['max=35'],
  Duration? wait,
}) async {
  final client = MockClient(
    (request) async => http.Response(
      jsonEncode({
        'code': 'rate_limited',
        'message': 'x',
        'reason': reason,
        'details': details,
      }),
      429,
      headers: {
        'content-type': 'application/json',
        if (wait != null) 'retry-after': '${wait.inSeconds}',
      },
    ),
  );
  final account = DriverAccountSession(
    repository: DriverAccountRepository(
      ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    ),
  );
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showInviteDriverSheet(
              context,
              account: account,
              fleetCountry: 'SE',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('invite-phone')),
    '+46 70 174 06 08',
  );
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('invite-send')));
  await tester.pumpAndSettle();
  final said = tester
      .widget<MoveraField>(find.byKey(const ValueKey('invite-phone')))
      .errorText;
  _whole = !tester
      .renderObject<RenderParagraph>(find.text(said!))
      .didExceedMaxLines;
  await tester.pumpWidget(const SizedBox.shrink());
  return said;
}

void main() {
  tearDown(DriverAppTexts.reset);

  for (final (language, sent, after, noTime, noNumber) in const [
    (
      'en',
      'Your fleet has sent 35 invitations in the last 24 hours.',
      'Try again after ',
      'Your fleet has sent 35 invitations in the last 24 hours. Try again later.',
      'Your fleet has sent the most invitations allowed in 24 hours. Try again later.',
    ),
    (
      'sv',
      'Ditt åkeri har skickat 35 inbjudningar det senaste dygnet.',
      'Försök igen efter ',
      'Ditt åkeri har skickat 35 inbjudningar det senaste dygnet. Försök igen senare.',
      'Ditt åkeri har skickat så många inbjudningar som går på ett dygn. Försök igen senare.',
    ),
    (
      'fr',
      'Votre flotte a envoyé 35 invitations au cours des dernières 24 heures.',
      'Réessayez après ',
      'Votre flotte a envoyé 35 invitations au cours des dernières 24 heures. Réessayez plus tard.',
      'Votre flotte a envoyé le nombre maximal d’invitations autorisé en 24 heures. Réessayez plus tard.',
    ),
  ]) {
    testWidgets('$language: with the time, without it, without the number', (
      tester,
    ) async {
      DriverAppTexts.language = language;
      expect(
        await _said(tester, wait: const Duration(hours: 2)),
        matches('^${RegExp.escape('$sent $after')}.*\\d\\d:\\d\\d\\.\$'),
      );
      expect(await _said(tester), noTime);
      expect(await _said(tester, details: const []), noNumber);
      expect(await _said(tester, details: const ['max=x']), noNumber);
    });

    testWidgets('$language: every word is on a small screen', (tester) async {
      DriverAppTexts.language = language;
      await _said(tester, details: const []);
      expect(_whole, isTrue);
    });
  }

  for (final (language, today, tomorrow) in const [
    ('en', 'Try again after 16:31.', 'Try again after Wed 08:01.'),
    ('sv', 'Försök igen efter 16:31.', 'Försök igen efter ons 08:01.'),
    ('fr', 'Réessayez après 16:31.', 'Réessayez après mer. 08:01.'),
  ]) {
    test('$language: the time is never too early, with the day when it is '
        'not today', () {
      DriverAppTexts.language = language;
      String said(Duration wait) => accountErrorMessage(
        ApiError(
          code: 'rate_limited',
          reason: 'fleet_invite_limit',
          message: 'x',
          statusCode: 429,
          details: const ['max=35'],
          retryAfter: wait,
        ),
        fallback: 'try again',
        // Tuesday.
        now: DateTime(2026, 10, 6, 14, 0, 20),
      );
      expect(said(const Duration(hours: 2, minutes: 30)), endsWith(today));
      expect(said(const Duration(hours: 18)), endsWith(tomorrow));
    });
  }

  testWidgets('another limit keeps its own words', (tester) async {
    expect(
      await _said(
        tester,
        reason: 'fleet_join_limit',
        wait: const Duration(hours: 1),
      ),
      'Too many tries. Wait about an hour and try again.',
    );
  });
}
