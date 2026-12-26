import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bank_fake_server.dart';

/// The driver's bank page where he types his bank in the app (contract
/// `driverBankDetails`, owner 26 Dec 2026, pictures driver-bank-14 and 11).
/// Every other zone stays as it was.
void main() {
  late BankServer server;

  final add = find.byKey(const ValueKey<String>('bank-edit'));
  final pill = find.byKey(const ValueKey<String>('bank-pill'));
  final total = find.byKey(const ValueKey<String>('bank-total'));
  final label = find.byKey(const ValueKey<String>('bank-total-label'));
  final sentence = find.byKey(const ValueKey<String>('bank-total-sentence'));
  final weekLines = find.byKey(const ValueKey<String>('bank-week-line'));
  final stripe = find.byKey(const ValueKey<String>('payout-add-bank-button'));

  String text(WidgetTester t, Finder f) => t.widget<Text>(f).data!;

  /// The word on the pill, null without one.
  String? pillWord(WidgetTester t) => pill.evaluate().isEmpty
      ? null
      : text(t, find.descendant(of: pill, matching: find.byType(Text)));

  Map<String, Object?> bank(String state, {Map<String, Object?>? more}) => {
    'state': state,
    'status': state == 'none' ? 'none' : 'saved',
    if (state != 'none') ...{'last4': '7466', 'bankName': 'SEB'},
    'waitingPayouts': [BankServer.money(50000)],
    ...?more,
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'fr';
    server = BankServer()
      ..weeks = [
        BankServer.week('2026-12-14', 20000),
        BankServer.week('2026-12-07', 18000),
        BankServer.week('2026-11-30', 12000),
        BankServer.week('2026-11-23', 99000, paid: '2026-12-01'),
      ];
    bankZone(typedZone);
  });
  tearDown(() {
    bankZone({'mode': 'stripe'});
    DriverAppTexts.language = 'en';
  });

  for (final (state, button, word, top, line) in const [
    (
      'none',
      'Ajouter',
      'Requis',
      'En attente pour vous',
      'En attente des coordonnées bancaires',
    ),
    (
      'statement_missing',
      'Changer',
      'Requis',
      'En attente pour vous',
      'En attente des coordonnées bancaires',
    ),
    (
      'in_review',
      null,
      'En vérification',
      'En attente pour vous',
      'En attente de vérification',
    ),
    (
      'refused',
      'Changer',
      'Refusé',
      'En attente pour vous',
      'En attente des coordonnées bancaires',
    ),
    (
      'approved',
      'Changer',
      'Approuvé',
      'Prochain versement : 29 déc.',
      'Versement le 29 déc.',
    ),
  ]) {
    testWidgets('$state: the pill, the button, the total and a line under '
        'every waiting week', (t) async {
      server.bank = bank(state);
      if (state == 'approved') server.nextPayoutLocal = '2026-12-29T08:00';
      await openBank(t, server, const MyBank());

      expect(pillWord(t), word);
      expect(add, button == null ? findsNothing : findsOneWidget);
      if (button != null) expect(find.text(button), findsOneWidget);
      expect(text(t, label), top);
      expect(t.widget<Text>(total).textSpan!.toPlainText(), '500,00 kr');
      expect(
        text(t, sentence),
        state == 'approved'
            ? 'Toutes vos semaines en attente sont incluses.'
            : 'Vous recevrez ce total quand votre banque sera approuvée.',
      );
      expect(find.text('Compte bancaire'), findsOneWidget);
      expect(
        find.text('SEB  •••• 7466'),
        state == 'none' ? findsNothing : findsOneWidget,
      );
      expect(find.text('Versements'), findsOneWidget);
      for (final (dates, amount) in const [
        ('14 – 20 déc.', '200,00 kr'),
        ('7 – 13 déc.', '180,00 kr'),
        ('30 nov. – 6 déc.', '120,00 kr'),
      ]) {
        expect(find.text(dates), findsOneWidget);
        expect(find.text(amount), findsOneWidget);
      }
      expect([
        for (final w in t.widgetList<Text>(weekLines)) w.data,
      ], List.filled(3, line));
      // The paid week is not on this page.
      expect(find.text('990,00 kr'), findsNothing);
      expect(stripe, findsNothing);
    });
  }

  testWidgets('the total is the server\'s, also when the weeks do not add up '
      'to it', (t) async {
    server.bank = bank(
      'in_review',
      more: {
        'waitingPayouts': [BankServer.money(43210)],
      },
    );
    await openBank(t, server, const MyBank());
    expect(t.widget<Text>(total).textSpan!.toPlainText(), '432,10 kr');
    expect(find.textContaining('500,00'), findsNothing);
  });

  for (final (name, value) in <(String, Object?)>[
    ('missing', null),
    ('empty', <Object>[]),
    (
      'broken',
      [
        {'amountMinor': 'x', 'currency': 'SEK'},
      ],
    ),
  ]) {
    testWidgets('the server\'s total is $name: no number, never one of our '
        'own', (t) async {
      server.bank = bank('none', more: {'waitingPayouts': value});
      await openBank(t, server, const MyBank());
      expect(total, findsNothing);
      expect(sentence, findsNothing);
      expect(find.textContaining('500'), findsNothing);
      expect(pillWord(t), 'Requis');
      expect(weekLines, findsNWidgets(3));
    });
  }

  testWidgets('two currencies: his country\'s only, never added', (t) async {
    server.bank = bank(
      'none',
      more: {
        'waitingPayouts': [
          BankServer.money(43210),
          {'amountMinor': 1000, 'currency': 'EUR'},
        ],
      },
    );
    await openBank(t, server, const MyBank());
    expect(t.widget<Text>(total).textSpan!.toPlainText(), '432,10 kr');
    expect(find.textContaining('€'), findsNothing);
  });

  testWidgets('every waiting week is listed, also those on older pages', (
    t,
  ) async {
    server
      ..bank = bank('none')
      ..pageSize = 2
      ..weeks = [
        BankServer.week('2026-12-14', 20000),
        BankServer.week('2026-12-07', 18000, paid: '2026-12-15'),
        BankServer.week('2026-11-30', 12000),
        BankServer.week('2026-11-23', 11000),
        BankServer.week('2026-11-16', 10000),
      ];
    await openBank(t, server, const MyBank());
    expect(weekLines, findsNWidgets(4));
    expect(find.text('100,00 kr'), findsOneWidget);
  });

  testWidgets('no waiting week: no empty title', (t) async {
    server
      ..bank = bank(
        'none',
        more: {
          'waitingPayouts': [BankServer.money(0)],
        },
      )
      ..weeks = [];
    await openBank(t, server, const MyBank());
    expect(find.text('Versements'), findsNothing);
    expect(pillWord(t), 'Requis');
  });

  testWidgets('approved without a payout day: no made-up day', (t) async {
    server.bank = bank('approved');
    await openBank(t, server, const MyBank());
    expect(text(t, label), 'En attente pour vous');
    expect(weekLines, findsNothing);
    expect(find.textContaining('null'), findsNothing);
    expect(pillWord(t), 'Approuvé');
  });

  testWidgets('a refusal never shows why, also when the server sends a note', (
    t,
  ) async {
    server.bank = bank(
      'refused',
      more: {
        for (final key in const [
          'note',
          'reason',
          'reviewNote',
          'message',
          'refusedReason',
        ])
          key: 'SECRET WHY',
      },
    );
    await openBank(t, server, const MyBank());
    expect(pillWord(t), 'Refusé');
    expect(shownTexts(t).join('\n'), isNot(contains('SECRET')));
  });

  testWidgets('a state this app does not know: the bank, no pill, never the '
      'raw word', (t) async {
    server.bank = bank('sent_to_mars');
    await openBank(t, server, const MyBank());
    expect(t.takeException(), isNull);
    expect(pill, findsNothing);
    expect(find.text('SEB  •••• 7466'), findsOneWidget);
    expect(shownTexts(t).join('\n'), isNot(contains('mars')));
  });

  testWidgets('a pause after a bank change is said as today', (t) async {
    server.bank = bank(
      'approved',
      more: {
        'holdUntil': DateTime.now()
            .add(const Duration(hours: 60))
            .toUtc()
            .toIso8601String(),
      },
    );
    await openBank(t, server, const MyBank());
    expect(
      find.byKey(const ValueKey<String>('payout-bank-hold')),
      findsOneWidget,
    );
  });

  testWidgets('a pause that is over is not said', (t) async {
    server.bank = bank('approved', more: {'holdUntil': '2026-01-01T10:00:00Z'});
    await openBank(t, server, const MyBank());
    expect(
      find.byKey(const ValueKey<String>('payout-bank-hold')),
      findsNothing,
    );
  });

  testWidgets('nothing on the page removes the bank', (t) async {
    server.bank = bank('approved');
    await openBank(t, server, const MyBank());
    expect(find.byIcon(Icons.delete), findsNothing);
    for (final word in const ['Supprimer', 'Retirer', 'Enlever']) {
      expect(find.textContaining(word), findsNothing);
    }
    expect(server.asked.where((a) => a.startsWith('DELETE')), isEmpty);
  });

  for (final path in const ['/driver/bank-details', '/driver/payouts']) {
    testWidgets('$path cannot be read: said, and a new try reads it', (
      t,
    ) async {
      server
        ..bank = bank('in_review')
        ..broken.add(path);
      await openBank(t, server, const MyBank());
      expect(pill, findsNothing);
      expect(total, findsNothing);
      final retry = find.byKey(const ValueKey<String>('bank-retry'));
      expect(retry, findsOneWidget);
      server.broken.clear();
      await t.tap(retry);
      await t.pumpAndSettle();
      expect(pillWord(t), 'En vérification');
      expect(weekLines, findsNWidgets(3));
    });
  }

  testWidgets('back in the app the state is read again', (t) async {
    server.bank = bank('in_review');
    await openBank(t, server, const MyBank());
    server
      ..bank = bank('approved')
      ..nextPayoutLocal = '2026-12-29T08:00';
    t.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(pillWord(t), 'Approuvé');
  });

  // Only the owner of a company adds the company's account.
  for (final (role, type, forms) in const [
    ('member', 'driver', false),
    ('owner', 'fleet', true),
  ]) {
    testWidgets('company $role: '
        '${forms ? 'his page' : 'the sentence, no button, no pill'}', (
      t,
    ) async {
      server.bank = bank('approved');
      await openBank(
        t,
        server,
        const MyBank(),
        profile: {
          'driverId': 'drv_1',
          'version': 1,
          'accountType': type,
          'fleet': {'fleetId': 'f1', 'name': 'Test Company', 'role': role},
        },
      );
      expect(add, forms ? findsOneWidget : findsNothing);
      expect(pill, forms ? findsOneWidget : findsNothing);
      expect(
        find.byKey(const ValueKey<String>('payout-to-fleet')),
        forms ? findsNothing : findsOneWidget,
      );
      expect(
        find.textContaining('7466'),
        forms ? findsOneWidget : findsNothing,
      );
    });
  }

  group('the list Recent payouts', () {
    Future<void> openList(WidgetTester t) async {
      await openBank(t, server, const WalletScreen());
      await t.tap(
        find.byKey(const ValueKey<String>('wallet-see-more-payouts')),
      );
      await t.pumpAndSettle();
    }

    testWidgets('after approval: the paid weeks only, with the day', (t) async {
      server.bank = bank('approved');
      await openList(t);
      expect(find.text('Versé le 1 déc.'), findsOneWidget);
      expect(find.text('990,00 kr'), findsOneWidget);
      expect(find.text('200,00 kr'), findsNothing);
      expect(find.text('14 – 20 déc.'), findsNothing);
      // No status word beside the amount.
      expect(find.text('Payé'), findsNothing);
      expect(find.text('Versé'), findsNothing);
    });

    testWidgets('before approval: as today, every week', (t) async {
      server.bank = bank('in_review');
      await openList(t);
      expect(find.text('200,00 kr'), findsOneWidget);
      expect(find.text('990,00 kr'), findsOneWidget);
    });

    testWidgets('a Stripe zone: as today, and the bank is not asked', (
      t,
    ) async {
      bankZone({'mode': 'stripe'});
      server.bank = bank('approved');
      await openList(t);
      expect(find.text('200,00 kr'), findsOneWidget);
      expect(server.asked, isNot(contains('GET /api/v1/driver/bank-details')));
    });
  });

  for (final mode in <Object?>[
    null,
    {'mode': 'stripe'},
    {'mode': 'later'},
    'typed',
  ]) {
    testWidgets('zone says $mode: the Stripe button as today', (t) async {
      bankZone(mode);
      await openBank(t, server, const MyBank());
      expect(stripe, findsOneWidget);
      expect(add, findsNothing);
      expect(pill, findsNothing);
      expect(server.asked, isNot(contains('GET /api/v1/driver/bank-details')));
    });
  }
}
