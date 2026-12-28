import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/my%20bank/bank_details_form.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bank_fake_server.dart';

/// The owner, 26 Dec 2026: a company's driver has the same bank page; only a
/// tap on the bank says that he is connected to his fleet's bank. The moment
/// he leaves, or has his own company, he can type his bank again.
void main() {
  late BankServer server;

  final edit = find.byKey(const ValueKey<String>('bank-edit'));
  final pill = find.byKey(const ValueKey<String>('bank-pill'));
  final note = find.byKey(const ValueKey<String>('bank-note'));
  final form = find.byType(BankDetailsForm);
  const said = "You are connected to your fleet's bank.";

  Map<String, Object?> bank(String state) => {
    'state': state,
    if (state != 'none') ...{'last4': '7466', 'bankName': 'SEB'},
    'waitingPayouts': [BankServer.money(38000)],
  };

  Future<void> open(WidgetTester t, String? role) =>
      openBank(t, server, const MyBank(), profile: driverProfile(role));

  Future<void> tapBank(WidgetTester t, [Finder? where]) async {
    await t.tap(where ?? edit);
    await t.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    server = BankServer()
      ..bank = bank('none')
      ..weeks = [
        BankServer.week('2026-12-14', 20000),
        BankServer.week('2026-12-07', 18000),
      ];
    bankZone(typedZone);
  });
  tearDown(() {
    bankZone({'mode': 'stripe'});
    DriverAppTexts.language = 'en';
  });

  testWidgets('a company\'s driver sees the very page of a driver without '
      'one', (t) async {
    await open(t, null);
    final alone = shownTexts(t);
    expect(alone, contains('Add'));
    await t.pumpWidget(const SizedBox());
    server.profile = null;
    await open(t, 'member');
    expect(shownTexts(t), alone);
    expect(pill, findsOneWidget);
    expect(note, findsNothing);
  });

  for (final (language, words) in const [
    ('en', said),
    ('fr', 'Vous êtes connecté à la banque de votre flotte.'),
    ('sv', 'Du är kopplad till ditt åkeris bank.'),
  ]) {
    testWidgets('a tap says his sentence and opens no form ($language)', (
      t,
    ) async {
      DriverAppTexts.language = language;
      await open(t, 'member');
      await tapBank(t);
      expect(form, findsNothing);
      expect(t.widget<Text>(note).data, words);
      expect(server.puts, isEmpty);
    });
  }

  testWidgets('a tap on the word "Add" says the same', (t) async {
    await open(t, 'member');
    await tapBank(t, find.text('Add'));
    expect(form, findsNothing);
    expect(find.text(said), findsOneWidget);
  });

  testWidgets('also when his bank has no word to tap', (t) async {
    server.bank = bank('in_review');
    await open(t, 'member');
    await tapBank(t, find.text('Bank account'));
    expect(form, findsNothing);
    expect(find.text(said), findsOneWidget);
  });

  testWidgets('the owner of a company types his bank', (t) async {
    await open(t, 'owner');
    await tapBank(t);
    expect(form, findsOneWidget);
  });

  // Who he became, and how the page learns it.
  for (final now in const [null, 'owner']) {
    final who = now == null ? 'left the company' : 'has his own company';
    testWidgets('$who, back in the app: he can type', (t) async {
      await open(t, 'member');
      await tapBank(t);
      expect(find.text(said), findsOneWidget);
      server.profile = driverProfile(now);
      await backToFront(t);
      expect(note, findsNothing);
      await tapBank(t);
      expect(form, findsOneWidget);
    });

    testWidgets('$who, the page opened again: he can type', (t) async {
      server.profile = driverProfile(now);
      await open(t, 'member');
      await tapBank(t);
      expect(form, findsOneWidget);
    });

    testWidgets('$who while the page is open: the next tap opens the form', (
      t,
    ) async {
      await open(t, 'member');
      await tapBank(t);
      expect(find.text(said), findsOneWidget);
      server.profile = driverProfile(now);
      await tapBank(t);
      expect(note, findsNothing);
      expect(form, findsOneWidget);
    });
  }

  testWidgets('removed while the page is open: the bank he typed before shows '
      'its real state', (t) async {
    await open(t, 'member');
    server
      ..profile = driverProfile(null)
      ..bank = bank('in_review');
    await tapBank(t);
    // In review there is nothing to change: no form, as for everyone.
    expect(form, findsNothing);
    expect(note, findsNothing);
    expect(find.text('In review'), findsOneWidget);
    expect(find.textContaining('7466'), findsOneWidget);
    server.bank = bank('refused');
    await backToFront(t);
    await tapBank(t);
    expect(form, findsOneWidget);
  });

  testWidgets('an owner who joined another fleet: his sentence', (t) async {
    await open(t, 'owner');
    server.profile = driverProfile('member');
    await backToFront(t);
    await tapBank(t);
    expect(form, findsNothing);
    expect(find.text(said), findsOneWidget);
  });

  testWidgets('joined a fleet while the form was open: the save is refused '
      'with his sentence; then the page knows', (t) async {
    await open(t, null);
    await tapBank(t);
    server
      ..profile = driverProfile('member')
      ..refuse = (409, 'conflict', 'company_driver_no_bank');
    await t.enterText(
      find.byKey(const ValueKey<String>('bank-field-holder')),
      'Test Driver',
    );
    await t.enterText(
      find.byKey(const ValueKey<String>('bank-field-iban')),
      'SE45 5000 0000 0583 9825 7466',
    );
    await t.pump();
    await t.tap(find.byKey(const ValueKey<String>('bank-save')));
    await t.pumpAndSettle();
    expect(form, findsOneWidget);
    expect(t.widget<Text>(note).data, said);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(form, findsNothing);
    await tapBank(t);
    expect(form, findsNothing);
    expect(find.text(said), findsOneWidget);
  });

  testWidgets('who he is cannot be read: a member on the phone gets his '
      'sentence, never the form', (t) async {
    server.broken.add('/driver/profile');
    await open(t, 'member');
    await tapBank(t);
    expect(form, findsNothing);
    expect(find.text(said), findsOneWidget);
  });

  testWidgets('no answer at all about who he is: his sentence after a few '
      'seconds', (t) async {
    await open(t, 'member');
    server.slow = const Duration(minutes: 1);
    await t.tap(edit);
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    expect(form, findsNothing);
    expect(find.text(said), findsOneWidget);
    await t.pump(const Duration(minutes: 2));
    await t.pumpAndSettle();
  });

  testWidgets('offline: no row and no form, only "Try again"', (t) async {
    server.broken.addAll(['/driver/profile', '/driver/bank-details']);
    await open(t, 'member');
    expect(edit, findsNothing);
    expect(find.byKey(const ValueKey<String>('bank-retry')), findsOneWidget);
  });

  group('whose weeks', () {
    final company = find.text('200,00 kr');
    final own = find.text('180,00 kr');
    final below = find.text('−50,00 kr');
    final old = find.text('70,00 kr');

    setUp(
      () => server.weeks = [
        // He left in the middle of this week: a part of the company, his own.
        BankServer.week('2026-12-14', 20000, payee: 'company'),
        BankServer.week('2026-12-14', 18000, payee: 'driver'),
        BankServer.week('2026-12-07', -5000, payee: 'driver'),
        BankServer.week('2026-11-30', 7000),
      ],
    );

    for (final role in const [null, 'owner']) {
      testWidgets('${role ?? 'no company'}: only what is paid to him, also '
          'below 0 and without a mark', (t) async {
        await open(t, role);
        expect(company, findsNothing);
        expect(own, findsOneWidget);
        expect(below, findsOneWidget);
        expect(old, findsOneWidget);
        // The number is the server's, never the sum of the rows.
        expect(
          t
              .widget<Text>(find.byKey(const ValueKey<String>('bank-total')))
              .textSpan!
              .toPlainText(),
          '380,00 kr',
        );
      });
    }

    testWidgets('a company\'s driver: every week', (t) async {
      await open(t, 'member');
      for (final week in [company, own, below, old]) {
        expect(week, findsOneWidget);
      }
    });

    testWidgets('he left: the company\'s weeks go with the next read', (
      t,
    ) async {
      await open(t, 'member');
      expect(company, findsOneWidget);
      server.profile = driverProfile(null);
      await backToFront(t);
      expect(company, findsNothing);
      expect(own, findsOneWidget);
    });
  });

  testWidgets('another kind of zone: a company\'s driver as before', (t) async {
    bankZone({'mode': 'stripe'});
    await open(t, 'member');
    expect(edit, findsNothing);
    expect(
      find.byKey(const ValueKey<String>('payout-to-fleet')),
      findsOneWidget,
    );
  });
}
