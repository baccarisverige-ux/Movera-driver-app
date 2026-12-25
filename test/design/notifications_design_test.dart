import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/documents/onboarding_refresh.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/widgets/movera_page.dart';

import '../notifications/notice_fake_server.dart';
import 'design_pages_harness.dart';

/// Notifications in the new design (approved picture wnot1): the same rows
/// and chips; a tap still marks the row read. L-DM4-BELL-READS: closing the
/// screen reads the badges once, at once, wherever it was opened from.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => homeBadgesMissing = false);

  const badges = '/api/v1/driver/home-badges';

  FakeNoticeServer filled() {
    final server = FakeNoticeServer();
    final now = DateTime.now().toUtc();
    void add(
      String id,
      String kind,
      String? group,
      String title,
      String body,
      Duration ago, {
      bool read = false,
    }) => server.rows.add(
      FakeNoticeServer.row(
        id,
        kind: kind,
        group: group,
        title: title,
        body: body,
        read: read,
        at: now.subtract(ago),
      ),
    );
    add(
      'a',
      'support_reply',
      null,
      'Movera Support',
      'We answered your message about the missing payout.',
      const Duration(minutes: 5),
    );
    add(
      'b',
      'reservation_new',
      'trips',
      'New booked ride',
      'Tomorrow 06:40 from Example Street 1 to the airport, Terminal 5.',
      const Duration(minutes: 20),
    );
    add(
      'c',
      'payout_sent',
      'money',
      'Your payout is on its way',
      '1 000,00 kr for 14 – 20 Dec.',
      const Duration(hours: 2),
    );
    add(
      'd',
      'document_approved',
      'account',
      'Document approved',
      'Your driving licence is approved.',
      const Duration(days: 1),
      read: true,
    );
    add(
      'e',
      'fleet_invitation',
      'account',
      'Fleet invitation',
      'Example Fleet invited you to drive for them.',
      const Duration(days: 3),
      read: true,
    );
    server.counts = {
      'total': 5,
      'important': 0,
      'byGroup': {'trips': 1, 'money': 1, 'account': 0, 'messages': 2},
      'ungrouped': 1,
    };
    return server;
  }

  testWidgets('the picture (393 x 852, en)', (t) async {
    final key = await pumpDesignPage(
      t,
      ServerNotificationsScreen(account: filled().session()),
    );
    await t.pumpAndSettle();
    expect(find.byType(MoveraPage), findsOneWidget);
    expect(find.text('5 min ago'), findsOneWidget);
    // wnot1: chips 11.7 pt under the header, the first band 115 + 77.3 pt.
    final chip = find.byKey(const ValueKey('notifications-chip-all'));
    expect(t.getTopLeft(chip).dx, closeTo(15.64, .1));
    expect(
      t.getTopLeft(find.byKey(const ValueKey('notification-a'))).dy,
      closeTo(594 / 3.069, 2),
    );
    await designShot(t, key, 'wnot1-built');
  });

  for (final (language, subject, mine, theirs) in const [
    (
      'en',
      'Wrong drop-off address',
      'The rider changed the address in the car. The price was wrong.',
      'Hi! We are checking it now and will answer here tonight.',
    ),
    (
      'sv',
      'Fel adress vid avlämning',
      'Resenären ändrade adressen i bilen. Priset blev fel.',
      'Hej! Vi kollar på det nu och svarar här i kväll.',
    ),
    (
      'fr',
      'Mauvaise adresse d’arrivée',
      'Le passager a changé l’adresse dans la voiture. Le prix était faux.',
      'Bonjour ! Nous vérifions et répondons ici ce soir.',
    ),
  ]) {
    for (final answered in [false, true]) {
      testWidgets('wnot2 $language, answered: $answered', (t) async {
        DriverAppTexts.language = language;
        addTearDown(() => DriverAppTexts.language = 'en');
        final now = DateTime.now().toUtc();
        final server = FakeNoticeServer()
          ..rows.add(
            FakeNoticeServer.row(
              'old',
              kind: 'movera_message',
              group: 'messages',
              title: 'Movera Support',
              body: 'Your payout is sent. It is in your account tomorrow.',
              read: true,
              at: now.subtract(const Duration(days: 3)),
              data: {'ticketId': 'old'},
            ),
          )
          ..tickets = [
            FakeNoticeServer.ticket(
              'T1',
              subject: subject,
              unread: answered,
              at: now,
              last: {
                'messageId': 'm',
                'from': answered ? 'support' : 'driver',
                'text': answered ? theirs : mine,
                'at': now.toIso8601String(),
              },
            ),
          ]
          ..counts = {
            'total': answered ? 1 : 0,
            'important': 0,
            'byGroup': {'messages': answered ? 1 : 0},
            'ungrouped': 0,
          };
        final key = await pumpDesignPage(
          t,
          ServerNotificationsScreen(
            account: server.session(),
            tickets: server.support(),
          ),
        );
        await t.pumpAndSettle();
        final chip = find.byKey(const ValueKey('notifications-chip-messages'));
        await t.ensureVisible(chip);
        await t.pumpAndSettle();
        await t.tap(chip);
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notification-unread-ticket-T1')),
          answered ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const ValueKey('notifications-chip-badge-messages')),
          answered ? findsOneWidget : findsNothing,
        );
        expect(find.byKey(const ValueKey('notification-old')), findsOneWidget);
        expect(t.takeException(), isNull);
        await designShot(
          t,
          key,
          'wnot2-$language-${answered ? 'answered' : 'sent'}',
        );
      });
    }
  }

  Future<(FakeNoticeServer, DriverAccountSession)> openFromMenu(
    WidgetTester t,
  ) async {
    final server = filled();
    final session = server.session();
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => MoveraPage(
                  title: 'Menu',
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ServerNotificationsScreen(account: session),
                      ),
                    ),
                    child: const Text('notifications'),
                  ),
                ),
              ),
            ),
            child: const Text('home'),
          ),
        ),
      ),
    );
    await t.tap(find.text('home'));
    await t.pumpAndSettle();
    await t.tap(find.text('notifications'));
    await t.pumpAndSettle();
    expect(find.byType(ServerNotificationsScreen), findsOneWidget);
    return (server, session);
  }

  testWidgets('Back to the menu reads the badges once, at once', (t) async {
    final (server, _) = await openFromMenu(t);
    expect(server.count('GET', badges), 0);
    await t.tap(find.byTooltip('Back'));
    await t.pump();
    expect(server.count('GET', badges), 1);
    await t.pumpAndSettle();
    expect(find.text('Menu'), findsOneWidget);
    expect(server.count('GET', badges), 1);
  });

  testWidgets('the X (down to Home) reads them once too, shared with a read '
      'of Home itself', (t) async {
    final (server, session) = await openFromMenu(t);
    await t.tap(find.byKey(const ValueKey('movera-page-close')));
    refreshHomeBadges(session).ignore();
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(server.count('GET', badges), 1);
  });

  testWidgets('leaving with a row open over it reads nothing: only the close '
      'counts', (t) async {
    final (server, _) = await openFromMenu(t);
    await t.tap(find.byKey(const ValueKey('notification-b')));
    await t.pumpAndSettle();
    expect(server.count('POST', '/api/v1/notifications/b/read'), 1);
    expect(server.count('GET', badges), 0);
  });
}
