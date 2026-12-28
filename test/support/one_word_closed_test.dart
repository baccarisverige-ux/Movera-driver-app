// He reads one word for both ended states, resolved and closed: "Closed".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/support_inbox_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_chat_fixture.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final (lang, word, foot) in [
    ('en', 'Closed', 'This conversation is closed. '),
    ('sv', 'Stängt', 'Den här konversationen är stängd. '),
    ('fr', 'Fermé', 'Cette conversation est fermée. '),
  ]) {
    for (final status in ['resolved', 'closed']) {
      testWidgets('$lang, $status: "$word" in the list and in the '
          'conversation, with the same foot text and the stars', (t) async {
        DriverAppTexts.language = lang;
        await t.pumpWidget(
          MaterialApp(
            home: SupportInboxPage(
              tickets: Future.value([
                ServerTicket(
                  id: 'one',
                  subject: 'Help',
                  category: 'help',
                  status: status,
                ),
              ]),
              topics: Future.value(const []),
              onWrite: () {},
              onTopic: (_) {},
              onRetry: () {},
              onTicket: (_) {},
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text(word), findsOneWidget);

        await openChat(t, ChatDesk()..status = status);
        expect(find.text(word), findsOneWidget);
        expect(
          find.text(tr.supportTicketClosedWhere(tr.supportWriteToMovera)),
          findsOneWidget,
        );
        expect(find.textContaining(foot), findsOneWidget);
        expect(byName('live-ticket-star-5'), findsOneWidget);
      });
    }
  }
}
