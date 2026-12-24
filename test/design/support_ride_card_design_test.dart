// Owner 24 Dec (whelp1): the ride card in Support, as built, in en / sv /
// fr; 320 wide, large text and the keyboard up. Real server answers (the
// Trip details read), no demo data. Pictures with
// --dart-define=DESIGN_SHOTS=<dir>.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audit/support_ride_card_test.dart'
    show SupportRideServer, supportRidePicker;
import 'design_pages_harness.dart';

Finder _key(String name) => find.byKey(ValueKey<String>(name));

Future<GlobalKey> _form(
  WidgetTester t,
  SupportRideServer server,
  String language,
) async {
  DriverLanguage.choose(language);
  final key = await pumpDesignPage(
    t,
    LiveSupportInbox(tickets: server.tickets, tripPicker: supportRidePicker),
  );
  await t.pumpAndSettle();
  await t.ensureVisible(_key('support-topic-ride_dispute'));
  await t.tap(_key('support-topic-ride_dispute'));
  await t.pumpAndSettle();
  await t.tap(_key('fake-choose'));
  await t.pumpAndSettle();
  return key;
}

void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverLanguage.choose('en'));

  for (final language in ['en', 'sv', 'fr']) {
    testWidgets('whelp1 form and sent chat, $language', (t) async {
      final server = SupportRideServer();
      final key = await _form(t, server, language);
      expect(_key('support-ride-card'), findsOneWidget);
      await t.enterText(_key('live-ticket-subject'), 'Wrong drop-off address');
      await t.enterText(
        _key('live-ticket-message'),
        'The rider changed the address in the car. The price was wrong.',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await designShot(t, key, 'whelp1-built-form-$language');
      await t.pumpWidget(const SizedBox.shrink());
      final chat = await pumpDesignPage(
        t,
        LiveSupportInbox(tickets: server.tickets, openTicketId: 'tkt_9'),
      );
      await t.pumpAndSettle();
      expect(_key('support-ride-card'), findsOneWidget);
      await designShot(t, chat, 'whelp1-built-chat-$language');
      expect(t.takeException(), isNull);
    });
  }

  for (final (size, text, keyboard) in const [
    (Size(320, 568), 1.0, false),
    (Size(320, 568), 2.0, false),
    (Size(390, 844), 3.12, false),
    (Size(390, 844), 1.0, true),
    (Size(320, 568), 2.0, true),
  ]) {
    for (final language in ['en', 'sv', 'fr']) {
      final name =
          '${size.width.toInt()}x${size.height.toInt()} text $text'
          '${keyboard ? ' keyboard' : ''} $language';
      testWidgets('the card stays whole, $name', (t) async {
        DriverLanguage.choose(language);
        final server = SupportRideServer();
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(text)),
              child: child!,
            ),
            home: LiveSupportInbox(
              tickets: server.tickets,
              tripPicker: supportRidePicker,
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          _key('support-topic-ride_dispute'),
          80,
          scrollable: find.byType(Scrollable).first,
        );
        await t.tap(_key('support-topic-ride_dispute'));
        await t.pumpAndSettle();
        await t.tap(_key('fake-choose'));
        await t.pumpAndSettle();
        if (keyboard) {
          // He types the message: the keyboard comes up over the form.
          // The form builds what is in view: scroll down to the message.
          await t.scrollUntilVisible(
            _key('live-ticket-message'),
            80,
            scrollable: find.byType(Scrollable).last,
          );
          await t.pumpAndSettle();
          await t.tap(_key('live-ticket-message'));
          t.view.viewInsets = const FakeViewPadding(bottom: 300);
          await t.pumpAndSettle();
          // What he types stays in sight over the keyboard (Send stays at
          // the bottom under the keyboard, as today's form does).
          final box = t.getRect(_key('live-ticket-message'));
          expect(box.top, lessThan(size.height - 300 - 24));
          expect(box.bottom, greaterThan(80));
          // ... and the card is above it, a short scroll up.
          await t.scrollUntilVisible(
            _key('support-ride-card'),
            -80,
            // The form's list, not the text box's own scroller.
            scrollable: find
                .ancestor(
                  of: _key('live-ticket-message'),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        final card = _key('support-ride-card');
        expect(card, findsOneWidget);
        expect(t.getRect(card).width, lessThanOrEqualTo(size.width));
        // Every fact is there and Send can be reached.
        for (final text in [
          tr.supportRideTrip('MV-48213'),
          'Klockarvägen',
          'Centralvägen',
        ]) {
          expect(
            find.descendant(of: card, matching: find.text(text)),
            findsOneWidget,
            reason: text,
          );
        }
        if (!keyboard) {
          expect(_key('live-ticket-send').hitTestable(), findsOneWidget);
        }
        expect(t.takeException(), isNull);
      });
    }
  }
}
