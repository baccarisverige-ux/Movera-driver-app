import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';

/// L-INVITE-NUMBER-TELLS (Fable 3, 2026-12-22): every number gives the fleet
/// owner the same text and the same row: waiting, then expired, never why.
void main() {
  tearDown(DriverAppTexts.reset);

  const owner = {
    'driverId': 'drv_9',
    'accountStatus': 'active',
    'firstName': 'Eva',
    'accountType': 'fleet',
    'version': 1,
    'fleet': {
      'fleetId': 'f1',
      'name': 'Nord AB',
      'role': 'owner',
      'status': 'approved',
    },
  };

  Map<String, Object?> invite(String id, String status, {Object? more}) => {
    'invitationId': id,
    'fleetId': 'f1',
    'fleetName': 'Nord AB',
    'direction': 'owner_invite',
    'phone': '+46701740608',
    'status': status,
    'createdAt': '2026-12-15T10:00:00Z',
    'expiresAt': '2026-12-22T10:00:00Z',
    'version': 1,
    // What a server may never send the owner; the app shows none of it.
    if (more != null) ...{
      'cannotAccept': more,
      'driverId': 'drv_5',
      'driverName': 'Nils Berg',
    },
  };

  Future<void> open(
    WidgetTester t,
    List<Map<String, Object?>> Function() invitations,
  ) async {
    t.view.physicalSize = const Size(390, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final client = MockClient((r) async {
      final path = r.url.path;
      final Object body = path.endsWith('/fleet/invite')
          ? invite('inv_new', 'pending')
          : path.contains('/fleet')
          ? {
              'fleet': {
                'fleetId': 'f1',
                'name': 'Nord AB',
                'country': 'SE',
                'ownerDriverId': 'drv_9',
                'status': 'approved',
                'version': 1,
              },
              'drivers': <Object>[],
              'vehicles': <Object>[],
              'invitations': invitations(),
            }
          : owner;
      return http.Response(
        jsonEncode(body),
        path.endsWith('/fleet/invite') ? 201 : 200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final session = DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: client,
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    )..replace(DriverAccount.fromJson(owner));
    await t.pumpWidget(MaterialApp(home: MyFleetScreen(account: session)));
    await t.pumpAndSettle();
  }

  Set<String> wordsOf(WidgetTester t, String id) => {
    for (final e
        in find
            .descendant(
              of: find.byKey(ValueKey('invitation-$id')),
              matching: find.byType(Text),
            )
            .evaluate())
      (e.widget as Text).data!,
  };

  for (final (language, waiting, expired) in const [
    (
      'en',
      'Invited. Waiting for the driver’s answer.',
      'This invitation has expired.',
    ),
    ('sv', 'Inbjuden. Väntar på förarens svar.', 'Inbjudan har gått ut.'),
    (
      'fr',
      'Invité. En attente de la réponse du chauffeur.',
      'Cette invitation a expiré.',
    ),
  ]) {
    testWidgets('the list: waiting, then expired, for every number the same '
        '($language)', (t) async {
      DriverAppTexts.language = language;
      await open(
        t,
        () => [
          invite('old', 'expired'),
          invite('old_other', 'expired', more: 'other_fleet'),
          invite('wait', 'pending'),
          invite('wait_other', 'pending', more: 'fleet_account'),
        ],
      );
      expect(wordsOf(t, 'wait'), contains(waiting));
      expect(wordsOf(t, 'wait_other'), wordsOf(t, 'wait'));
      expect(wordsOf(t, 'old'), contains(expired));
      expect(wordsOf(t, 'old_other'), wordsOf(t, 'old'));
      expect(find.textContaining('Nils'), findsNothing);
      // Only an open one can be taken back; the open ones stand first.
      expect(find.byKey(const ValueKey('invitation-cancel-wait')), findsOne);
      expect(find.byKey(const ValueKey('invitation-cancel-old')), findsNothing);
      expect(
        t.getTopLeft(find.byKey(const ValueKey('invitation-wait'))).dy,
        lessThan(t.getTopLeft(find.byKey(const ValueKey('invitation-old'))).dy),
      );
    });
  }

  testWidgets('after every invite one text, with the number only', (t) async {
    var sent = false;
    await open(t, () => [if (sent) invite('inv_new', 'pending')]);
    await t.tap(find.byKey(const ValueKey('fleet-invite-driver')));
    await t.pumpAndSettle();
    await t.enterText(
      find.byKey(const ValueKey('invite-phone')),
      '+46701740608',
    );
    await t.pump();
    sent = true;
    await t.tap(find.byKey(const ValueKey('invite-send')));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('Invitation sent to +46 70 174 06 08.'),
      ),
      findsOneWidget,
    );
  });
}
