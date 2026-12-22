import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/account/fleet_invitations.dart';

/// An open invitation waits for an answer, not for an approval (words:
/// Fable 3, 2026-12-22): the owner's invite and the driver's own request.
void main() {
  tearDown(DriverAppTexts.reset);

  for (final (language, words, old) in const [
    ('en', 'Waiting for answer', 'Waiting for approval'),
    ('sv', 'Väntar på svar', 'Väntar på godkännande'),
    ('fr', 'En attente de réponse', 'En attente d’approbation'),
  ]) {
    for (final (direction, owner) in const [
      ('owner_invite', true),
      ('driver_request', false),
    ]) {
      testWidgets('$direction, $language: also at 320 with the largest text', (
        t,
      ) async {
        DriverAppTexts.language = language;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        // The test font is twice as wide as the phone's: 390 at normal size.
        for (final (width, text) in const [(390.0, 1.0), (320.0, 3.12)]) {
          t.view.physicalSize = Size(width, 568);
          await t.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(text)),
                child: child!,
              ),
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    FleetInvitationCard(
                      invitation: FleetInvitation.fromJson({
                        'invitationId': 'i1',
                        'fleetName': 'Nord AB',
                        'direction': direction,
                        'phone': '+46701740608',
                        'status': 'pending',
                      }),
                      owner: owner,
                      busy: false,
                    ),
                  ],
                ),
              ),
            ),
          );
          expect(find.text(words), findsOneWidget);
          expect(find.text(old), findsNothing);
          expect(t.takeException(), isNull, reason: 'text x$text');
        }
      });
    }
  }
}
