// L-SUPPORT-RATING-DRIVER (job 14): the end of a solved conversation.
// 1. The note said "Open a new ticket" where there is no such button: it now
//    names the button that exists, "Write to Movera" on the Support list, in
//    sv, fr and en (its own words, not a copy).
// 2. Send with no star and no text did nothing: it is off until there is a
//    star or a text.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/support/support_rating_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:movera/l10n/app_localizations.dart';

const _send = ValueKey<String>('live-ticket-comment-send');

Future<TextEditingController> _pump(WidgetTester t, {int stars = 0}) async {
  final comment = TextEditingController();
  addTearDown(comment.dispose);
  var shown = stars;
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) => SupportRatingPanel(
              ticket: const ServerTicket(
                id: 'tkt_1',
                subject: 'Trip',
                category: 'trip',
                status: 'resolved',
              ),
              comment: comment,
              stars: shown,
              onStars: (n) => setState(() => shown = n),
              onSend: () {},
            ),
          ),
        ),
      ),
    ),
  );
  return comment;
}

bool _sendOn(WidgetTester t) =>
    t.widget<FilledButton>(find.byKey(_send)).enabled;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async {
    SharedPreferences.setMockInitialValues({});
    await DriverLanguage.choose('en');
  });

  for (final lang in const ['sv', 'fr', 'en']) {
    testWidgets('$lang: the note names the button that exists', (t) async {
      await DriverLanguage.choose(lang);
      await _pump(t);
      final button = tr.supportWriteToMovera;
      expect(find.textContaining(button), findsOneWidget, reason: lang);
      expect(find.text(tr.supportTicketClosedNote), findsNothing);
    });
  }

  testWidgets('Send is off with no star and no text', (t) async {
    final comment = await _pump(t);
    expect(_sendOn(t), isFalse);
    // Only spaces are no text.
    await t.enterText(find.byKey(const ValueKey('live-ticket-comment')), '  ');
    await t.pump();
    expect(_sendOn(t), isFalse);
    comment.clear();
    await t.pump();
    expect(_sendOn(t), isFalse);
  });

  testWidgets('a star turns Send on', (t) async {
    await _pump(t);
    await t.tap(find.byKey(const ValueKey('live-ticket-star-4')));
    await t.pump();
    expect(_sendOn(t), isTrue);
  });

  testWidgets('a text without a star turns Send on, and off again when '
      'emptied', (t) async {
    await _pump(t);
    await t.enterText(find.byKey(const ValueKey('live-ticket-comment')), 'Bra');
    await t.pump();
    expect(_sendOn(t), isTrue);
    await t.enterText(find.byKey(const ValueKey('live-ticket-comment')), '');
    await t.pump();
    expect(_sendOn(t), isFalse);
  });

  test(
    'French « {button} » keeps its spaces together (no-break spaces)',
    () async {
      final fr = await AppLocalizations.delegate.load(const Locale('fr'));
      final note = fr.supportTicketClosedWhere(fr.supportWriteToMovera);
      expect(note, contains('«\u00a0${fr.supportWriteToMovera}\u00a0»'));
      expect(note, isNot(contains('« ')));
      expect(note, isNot(contains(' »')));
    },
  );
}
