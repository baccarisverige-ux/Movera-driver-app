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
import 'package:movera/core/contracts/driver_config_parts.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contract `driverBankDetails` (draft 0.18.281): in a zone whose
/// `DriverAppConfig.bankDetails.mode` is `typed` the driver types his bank in
/// the app (`PUT /driver/bank-details`); the app shows the bank's name and the
/// last 4 only. Every other zone keeps the Stripe button. A fake server; the
/// numbers are made-up test numbers.
class _Server {
  Map<String, Object?> saved = {'status': 'none'};
  final List<http.Request> puts = [];
  final List<String> asked = [];

  /// The next save is refused with this status, code and reason.
  (int, String, String)? refuse;

  /// The refusal's `details`.
  List<String> details = const [];

  /// The next save's answer is lost on its way.
  bool lose = false;

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> answer(http.Request r) async {
    asked.add('${r.method} ${r.url.path}');
    if (r.url.path.endsWith('/driver/bank-details')) {
      if (r.method == 'GET') return _json(saved);
      puts.add(r);
      if (lose) {
        lose = false;
        throw http.ClientException('lost');
      }
      if (refuse case (final status, final code, final reason)) {
        return _json({
          'code': code,
          'reason': reason,
          'message': 'server words',
          'requestId': 'r1',
          'retryable': false,
          if (details.isNotEmpty) 'details': details,
        }, status);
      }
      saved = {
        'status': 'saved',
        'kind': 'se',
        'country': 'SE',
        'last4': '7890',
        'bankName': 'SEB',
        'changedAt': '2026-12-25T10:00:00Z',
      };
      return _json(saved);
    }
    if (r.url.path.endsWith('/driver/payout-account')) {
      return _json({
        'status': 'none',
        'heldBalance': {'amountMinor': 0, 'currency': 'SEK'},
        'nextPayoutAt': null,
      });
    }
    if (r.url.path.endsWith('/driver/earnings')) {
      return _json({
        'currency': 'SEK',
        'currencies': ['SEK'],
        'periods': <Object>[],
      });
    }
    return _json({'items': <Object>[], 'nextCursor': null});
  }
}

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _stripe = find.byKey(const ValueKey<String>('payout-add-bank-button'));
final _add = find.byKey(const ValueKey<String>('bank-details-edit'));
final _saveKey = find.byKey(const ValueKey<String>('bank-save'));
final _note = find.byKey(const ValueKey<String>('bank-note'));
Finder _field(String label) =>
    find.byKey(ValueKey<String>('bank-field-$label'));

void _zone(Object? bankDetails) => DriverConfigParts.fromJson({
  if (bankDetails != null) 'bankDetails': bankDetails,
}, 'SEK').apply();

void main() {
  late _Server server;
  LiveDriverServices? live;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = _Server();
  });
  tearDown(() async {
    _zone({'mode': 'stripe'});
    LiveDriverServices.instance = null;
    await live?.dispose();
    live = null;
  });

  Future<void> open(
    WidgetTester t, [
    Widget page = const MyBank(),
    Map<String, Object?>? profile,
  ]) async {
    t.view.physicalSize = const Size(430, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final client = MockClient(server.answer);
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final origin = Uri.parse('https://api.test.movera.se');
    LiveDriverServices.instance = live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    final app = MaterialApp(home: page);
    if (profile == null) {
      await t.pumpWidget(app);
    } else {
      final session = DriverSessionController();
      addTearDown(session.dispose);
      await t.pumpWidget(
        DriverRuntimeScope(
          session: session,
          homeBuilder: () => const SizedBox(),
          account: DriverAccountSession(
            repository: DriverAccountRepository(
              ApiClient(client: client, baseUri: origin, tokens: tokens),
            ),
          )..replace(DriverAccount.fromJson(profile)),
          child: app,
        ),
      );
    }
    await t.pumpAndSettle();
  }

  Future<void> fillSwedish(WidgetTester t) async {
    await t.tap(_add);
    await t.pumpAndSettle();
    await t.enterText(_field('Holder'), 'Test Driver');
    await t.enterText(_field('Clearing'), '5000');
    await t.enterText(_field('Account'), '123 456 789-0');
    await t.pump();
  }

  Future<void> save(WidgetTester t) async {
    await t.tap(_saveKey);
    await t.pumpAndSettle();
  }

  testWidgets('typed zone, no bank yet: he types it, the server stores it, the '
      'bank and the last 4 are shown', (t) async {
    _zone({'mode': 'typed'});
    await open(t);
    expect(_stripe, findsNothing);
    expect(server.asked, isNot(contains('GET /api/v1/driver/payout-account')));

    await fillSwedish(t);
    // No demo words on a form that saves.
    expect(find.textContaining('Demo'), findsNothing);
    await save(t);

    expect(jsonDecode(server.puts.single.body), {
      'holderName': 'Test Driver',
      'kind': 'se',
      'se': {'clearingNumber': '5000', 'accountNumber': '1234567890'},
    });
    expect(server.puts.single.headers['Idempotency-Key'], isNotEmpty);
    expect(find.text('SEB'), findsOneWidget);
    expect(find.textContaining('7890'), findsOneWidget);
    expect(find.textContaining('123'), findsNothing);
    expect(find.text('Test Driver'), findsNothing);
  });

  testWidgets('a French IBAN without BIC is sent; a German one is not', (
    t,
  ) async {
    _zone({'mode': 'typed'});
    await open(t);
    await t.tap(_add);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey<String>('bank-tab-International')));
    await t.pumpAndSettle();
    await t.enterText(_field('Holder'), 'Test Driver');
    await t.enterText(_field('IBAN'), 'DE89 3704 0044 0532 0130 00');
    await t.pump();
    await save(t);
    expect(server.puts, isEmpty);
    expect(t.widget<Text>(_note).data, contains('France'));

    await t.enterText(_field('IBAN'), 'FR14 2004 1010 0505 0001 3M02 606');
    await t.pump();
    await save(t);
    expect(jsonDecode(server.puts.single.body), {
      'holderName': 'Test Driver',
      'kind': 'iban',
      'iban': {'iban': 'FR1420041010050500013M02606'},
    });
  });

  testWidgets('saved with a pause: the bank, the last 4 and until when', (
    t,
  ) async {
    _zone({'mode': 'typed'});
    server.saved = {
      'status': 'saved',
      'kind': 'iban',
      'country': 'FR',
      'last4': '2606',
      'holdUntil': '2026-12-28T10:00:00Z',
    };
    await open(t);
    expect(find.textContaining('2606'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('payout-bank-hold')),
      findsOneWidget,
    );
    expect(_add, findsOneWidget);
  });

  for (final (status, code, reason, words) in const [
    (403, 'forbidden', 'reauth_required', 'Sign in again'),
    (409, 'conflict', 'recent_contact_change', 'phone number or e-mail'),
    (409, 'conflict', 'company_driver_no_bank', 'fleet'),
    (409, 'conflict', 'bank_country_not_supported', 'your country'),
    (400, 'invalid_request', 'iban_country_not_supported', 'France'),
    (400, 'invalid_request', 'invalid_clearing', 'clearing number'),
    (400, 'invalid_request', 'invalid_account', '6 to 10 digits'),
    (503, 'unavailable', 'bank_storage_unavailable', 'Could not save'),
    (409, 'conflict', 'something_new', 'Could not save'),
  ]) {
    testWidgets('refused ($reason): why, in his words; what he typed stays', (
      t,
    ) async {
      _zone({'mode': 'typed'});
      server.refuse = (status, code, reason);
      await open(t);
      await fillSwedish(t);
      await save(t);
      expect(t.widget<Text>(_note).data, contains(words));
      expect(find.textContaining('server words'), findsNothing);
      expect(find.text('Test Driver'), findsOneWidget);
    });
  }

  // Contract `driverBankDetails.holderName` / `refusalTexts`, word for word
  // (PROPOSED: the owner decides them; the typed mode is off in every zone).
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
    testWidgets('another name ($whose, $language): whose name it must be; what '
        'he typed stays; the corrected name is a new save', (t) async {
      _zone({'mode': 'typed'});
      server
        ..refuse = (400, 'invalid_request', 'holder_name_differs')
        ..details = ['whose:$whose', 'first:Alex', 'last:Exempel'];
      await open(t);
      await fillSwedish(t);
      DriverAppTexts.language = language;
      addTearDown(() => DriverAppTexts.language = 'en');
      await save(t);
      expect(t.widget<Text>(_note).data, words);
      expect(find.text('Test Driver'), findsOneWidget);

      server.refuse = null;
      await t.enterText(find.byType(TextField).first, 'Alex Exempel');
      await t.pump();
      expect(find.text(words), findsNothing);
      await save(t);
      expect(server.puts, hasLength(2));
      expect(
        server.puts.first.headers['Idempotency-Key'],
        isNot(server.puts.last.headers['Idempotency-Key']),
      );
    });
  }

  for (final details in const <List<String>>[
    [],
    ['whose:own', 'first:', 'last:'],
    ['whose:someone', 'first:Alex', 'last:Exempel'],
    ['whose:own', 'first:Alex'],
  ]) {
    testWidgets('another name, but the server does not say whose ($details): '
        'not saved, never half a sentence', (t) async {
      _zone({'mode': 'typed'});
      server
        ..refuse = (400, 'invalid_request', 'holder_name_differs')
        ..details = details;
      await open(t);
      await fillSwedish(t);
      await save(t);
      expect(
        t.widget<Text>(_note).data,
        'Could not save your bank account. Try again.',
      );
    });
  }

  // Contract `ownerOpen.q18_names` A (answered 2026-12-25): only the owner of
  // a company adds the company's account; no form is opened for its others.
  for (final (role, type, forms) in const [
    ('member', 'driver', false),
    ('owner', 'fleet', true),
  ]) {
    for (final saved in const [false, true]) {
      testWidgets('company $role (saved bank: $saved): the form is '
          '${forms ? 'there' : 'not offered, only who to ask'}', (t) async {
        _zone({'mode': 'typed'});
        if (saved) {
          server.saved = {
            'status': 'saved',
            'kind': 'se',
            'country': 'SE',
            'last4': '7890',
            'bankName': 'SEB',
          };
        }
        await open(t, const MyBank(), {
          'driverId': 'drv_1',
          'version': 1,
          'accountType': type,
          'fleet': {'fleetId': 'f1', 'name': 'Test Company', 'role': role},
        });
        expect(_add, forms ? findsOneWidget : findsNothing);
        expect(
          find.textContaining('You drive for a fleet'),
          forms ? findsNothing : findsOneWidget,
        );
        expect(
          find.textContaining('7890'),
          forms && saved ? findsOneWidget : findsNothing,
        );
      });
    }
  }

  testWidgets('the answer was lost: the next try is the same save', (t) async {
    _zone({'mode': 'typed'});
    server.lose = true;
    await open(t);
    await fillSwedish(t);
    await save(t);
    expect(t.widget<Text>(_note).data, contains('Could not save'));
    await save(t);
    expect(server.puts, hasLength(2));
    expect(
      server.puts.first.headers['Idempotency-Key'],
      server.puts.last.headers['Idempotency-Key'],
    );
    expect(find.textContaining('7890'), findsOneWidget);
  });

  testWidgets('the Wallet row says what is true of the typed bank, also right '
      'after he saved it', (t) async {
    _zone({'mode': 'typed'});
    await open(t, const WalletScreen());
    final state = find.byKey(const ValueKey<String>('wallet-bank-state'));
    expect(t.widget<Text>(state).data, 'No payout account connected');
    await t.tap(find.text('Payout account'));
    await t.pumpAndSettle();
    await fillSwedish(t);
    await save(t);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(t.widget<Text>(state).data, 'Bank added');
  });

  for (final mode in <Object?>[
    null,
    {'mode': 'stripe'},
    {'mode': 'later'},
    'typed',
  ]) {
    testWidgets('zone says $mode: the Stripe button as today', (t) async {
      _zone(mode);
      await open(t);
      expect(_stripe, findsOneWidget);
      expect(_add, findsNothing);
      expect(server.asked, isNot(contains('GET /api/v1/driver/bank-details')));
    });
  }
}
