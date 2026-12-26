import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bank_fake_server.dart';

/// The one bank form (Titulaire, IBAN, Enregistrer) and the rules of a save.
/// The numbers are made-up test numbers.
void main() {
  late BankServer server;

  final edit = find.byKey(const ValueKey<String>('bank-edit'));
  final holder = find.byKey(const ValueKey<String>('bank-field-holder'));
  final iban = find.byKey(const ValueKey<String>('bank-field-iban'));
  final save = find.byKey(const ValueKey<String>('bank-save'));
  final note = find.byKey(const ValueKey<String>('bank-note'));
  final pill = find.byKey(const ValueKey<String>('bank-pill'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = BankServer();
    bankZone(typedZone);
  });
  tearDown(() {
    bankZone({'mode': 'stripe'});
    DriverAppTexts.language = 'en';
  });

  Future<void> tapSave(WidgetTester t) async {
    await t.tap(save);
    await t.pumpAndSettle();
  }

  Future<void> fill(WidgetTester t) async {
    await t.tap(edit);
    await t.pumpAndSettle();
    await t.enterText(holder, 'Test Driver');
    await t.enterText(iban, 'se4550000000058398257466');
    await t.pump();
  }

  String key(int i) => server.puts[i].headers['Idempotency-Key']!;

  testWidgets('one form: the holder and the IBAN, nothing else', (t) async {
    DriverAppTexts.language = 'fr';
    await openBank(t, server, const MyBank());
    await t.tap(edit);
    await t.pumpAndSettle();
    expect(find.byType(EditableText), findsNWidgets(2));
    expect(find.text('Titulaire'), findsOneWidget);
    expect(find.text('IBAN'), findsOneWidget);
    expect(find.text('Enregistrer'), findsOneWidget);
    expect(find.text('Compte bancaire'), findsOneWidget);
    for (final gone in const ['BIC', 'Clearing', 'Suède', 'Relevé', 'Démo']) {
      expect(find.textContaining(gone), findsNothing);
    }
  });

  testWidgets('he types it, the server stores it, the page reads the state '
      'again', (t) async {
    await openBank(t, server, const MyBank());
    await fill(t);
    expect(find.text('SE45 5000 0000 0583 9825 7466'), findsOneWidget);
    server.asked.clear();
    await tapSave(t);

    expect(jsonDecode(server.puts.single.body), {
      'holderName': 'Test Driver',
      'kind': 'iban',
      'iban': {'iban': 'SE4550000000058398257466'},
    });
    expect(key(0), isNotEmpty);
    expect(server.asked.take(2), [
      'PUT /api/v1/driver/bank-details',
      'GET /api/v1/driver/bank-details',
    ]);
    expect(save, findsNothing);
    expect(
      find.descendant(of: pill, matching: find.text('In review')),
      findsOneWidget,
    );
    expect(find.text('SEB  •••• 7466'), findsOneWidget);
    expect(find.textContaining('5000'), findsNothing);
    expect(find.text('Test Driver'), findsNothing);
  });

  testWidgets('a change after approval: never "Approved" from memory', (
    t,
  ) async {
    server.bank = {...server.afterSave, 'state': 'approved'};
    await openBank(t, server, const MyBank());
    expect(find.text('Approved'), findsOneWidget);
    await fill(t);
    // The state cannot be read after the save.
    server.broken.add('/driver/bank-details');
    await tapSave(t);
    expect(find.text('Approved'), findsNothing);
    server.broken.clear();
    await t.tap(find.byKey(const ValueKey<String>('bank-retry')));
    await t.pumpAndSettle();
    expect(find.text('In review'), findsOneWidget);
  });

  testWidgets('right after the save the answer of the save is shown, while the '
      'page is read again', (t) async {
    server
      ..bank = {...server.afterSave, 'state': 'approved'}
      ..nextPayoutLocal = '2026-12-29T08:00'
      ..weeks = [BankServer.week('2026-12-14', 20000)];
    await openBank(t, server, const MyBank());
    expect(find.text('Payout on 29 Dec'), findsOneWidget);
    await fill(t);
    server
      ..nextPayoutLocal = null
      ..slow = const Duration(seconds: 3);
    await t.tap(save);
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('In review'), findsOneWidget);
    expect(find.text('Approved'), findsNothing);
    expect(find.text('Payout on 29 Dec'), findsNothing);
    expect(find.text('Waiting for review'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('In review'), findsOneWidget);
  });

  testWidgets('no name, or an IBAN that cannot be right: said, not sent', (
    t,
  ) async {
    await openBank(t, server, const MyBank());
    await t.tap(edit);
    await t.pumpAndSettle();
    await tapSave(t);
    expect(find.text('Add the account holder’s name.'), findsOneWidget);
    await t.enterText(holder, 'Test Driver');
    await t.enterText(iban, 'SE45 5000 0000 0583 9825 7467');
    await t.pump();
    await tapSave(t);
    expect(find.textContaining('Check the IBAN'), findsOneWidget);
    expect(server.puts, isEmpty);
  });

  for (final (status, code, reason, words) in const [
    (403, 'forbidden', 'reauth_required', 'Sign in again'),
    (409, 'conflict', 'recent_contact_change', 'phone number or e-mail'),
    (409, 'conflict', 'company_driver_no_bank', 'connected to your fleet'),
    (409, 'conflict', 'bank_country_not_supported', 'your country'),
    (400, 'invalid_request', 'iban_country_not_supported', 'France'),
    (400, 'invalid_request', 'holder_missing', 'holder’s name'),
    (400, 'invalid_request', 'invalid_iban', 'Check the IBAN'),
    (503, 'unavailable', 'bank_storage_unavailable', 'Could not save'),
    (409, 'conflict', 'bank_details_mode_stripe', 'Could not save'),
    (409, 'conflict', 'something_new', 'Could not save'),
  ]) {
    testWidgets('refused ($reason): said in his words; what he typed stays; '
        'the next try is a new save', (t) async {
      server.refuse = (status, code, reason);
      await openBank(t, server, const MyBank());
      await fill(t);
      await tapSave(t);
      expect(t.widget<Text>(note).data, contains(words));
      expect(find.textContaining('server words'), findsNothing);
      expect(find.text('Test Driver'), findsOneWidget);
      server.refuse = null;
      await tapSave(t);
      expect(server.puts, hasLength(2));
      expect(key(0), isNot(key(1)));
    });
  }

  // Contract `driverBankDetails.refusalTexts`, word for word (PROPOSED: the
  // owner decides them; the typed mode is off in every zone).
  for (final (whose, language, words) in const [
    (
      'own',
      'en',
      "The account holder's name must be your own name, Alex Exempel. Check the name and try again.",
    ),
    (
      'own',
      'sv',
      'Kontoinnehavarens namn måste vara ditt eget namn, Alex Exempel. Kontrollera namnet och försök igen.',
    ),
    (
      'own',
      'fr',
      'Le nom du titulaire du compte doit être le vôtre, Alex Exempel. Vérifiez le nom et réessayez.',
    ),
    (
      'company',
      'en',
      "The account holder's name must be the company owner's name, Alex Exempel. Check the name and try again.",
    ),
    (
      'company',
      'sv',
      'Kontoinnehavarens namn måste vara företagsägarens namn, Alex Exempel. Kontrollera namnet och försök igen.',
    ),
    (
      'company',
      'fr',
      'Le nom du titulaire du compte doit être celui du propriétaire de l’entreprise, Alex Exempel. Vérifiez le nom et réessayez.',
    ),
  ]) {
    testWidgets('another name ($whose, $language): whose name it must be; the '
        'corrected name is a new save', (t) async {
      DriverAppTexts.language = language;
      server
        ..refuse = (400, 'invalid_request', 'holder_name_differs')
        ..details = ['whose:$whose', 'first:Alex', 'last:Exempel'];
      await openBank(t, server, const MyBank());
      await fill(t);
      await tapSave(t);
      expect(t.widget<Text>(note).data, words);

      server.refuse = null;
      await t.enterText(holder, 'Alex Exempel');
      await t.pump();
      expect(find.text(words), findsNothing);
      await tapSave(t);
      expect(server.puts, hasLength(2));
      expect(key(0), isNot(key(1)));
    });
  }

  for (final details in const <List<String>>[
    [],
    ['whose:own', 'first:', 'last:'],
    ['whose:someone', 'first:Alex', 'last:Exempel'],
    ['whose:own', 'first:Alex'],
  ]) {
    testWidgets('another name, but the server does not say whose ($details): '
        'never half a sentence', (t) async {
      server
        ..refuse = (400, 'invalid_request', 'holder_name_differs')
        ..details = details;
      await openBank(t, server, const MyBank());
      await fill(t);
      await tapSave(t);
      expect(
        t.widget<Text>(note).data,
        'Could not save your bank account. Try again.',
      );
    });
  }

  testWidgets('the answer was lost: the next try is the same save', (t) async {
    server.lose = true;
    await openBank(t, server, const MyBank());
    await fill(t);
    await tapSave(t);
    expect(t.widget<Text>(note).data, contains('Could not save'));
    await tapSave(t);
    expect(server.puts, hasLength(2));
    expect(key(0), key(1));
    expect(find.text('In review'), findsOneWidget);
  });

  for (final status in const [502, 504]) {
    testWidgets('a gateway answered $status, not the server: the next try is '
        'the same save', (t) async {
      server.refuse = (status, 'unavailable', 'bad_gateway');
      await openBank(t, server, const MyBank());
      await fill(t);
      await tapSave(t);
      server.refuse = null;
      await tapSave(t);
      expect(server.puts, hasLength(2));
      expect(key(0), key(1));
    });
  }

  testWidgets('the answer was lost, he goes back: the page reads what the '
      'server has', (t) async {
    server.lose = true;
    await openBank(t, server, const MyBank());
    await fill(t);
    await tapSave(t);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('In review'), findsOneWidget);
  });

  testWidgets('the answer was lost, then another IBAN: a new save', (t) async {
    server.lose = true;
    await openBank(t, server, const MyBank());
    await fill(t);
    await tapSave(t);
    await t.enterText(iban, 'FR14 2004 1010 0505 0001 3M02 606');
    await t.pump();
    await tapSave(t);
    expect(key(0), isNot(key(1)));
    expect(jsonDecode(server.puts.last.body)['iban'], {
      'iban': 'FR1420041010050500013M02606',
    });
  });

  testWidgets('the Wallet row says what is true of the bank, also right '
      'after he saved it', (t) async {
    await openBank(t, server, const WalletScreen());
    final state = find.byKey(const ValueKey<String>('wallet-bank-state'));
    expect(t.widget<Text>(state).data, 'No payout account connected');
    await t.tap(find.text('Payout account'));
    await t.pumpAndSettle();
    await fill(t);
    await tapSave(t);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(t.widget<Text>(state).data, 'Bank added');
  });
}
