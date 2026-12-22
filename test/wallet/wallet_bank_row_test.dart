import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wallet's "Payout account" row said "No payout account connected" to
/// everyone, also with an active bank (GET /driver/payout-account). Words:
/// Fable 3, 2026-12-22. Never the bank's name or number.
const _words = {
  'en': ('Bank added', 'Finish adding bank', 'No payout account connected'),
  'sv': (
    'Bank tillagd',
    'Slutför bankuppgifter',
    'Inget utbetalningskonto anslutet',
  ),
  'fr': (
    'Banque ajoutée',
    "Terminer l'ajout de la banque",
    'Aucun compte de versement connecté',
  ),
};

final _state = find.byKey(const ValueKey<String>('wallet-bank-state'));

void main() {
  LiveDriverServices? live;
  late String status;
  late bool down;
  late bool paused;
  late List<String> asked;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    status = 'active';
    down = paused = false;
    asked = [];
  });
  tearDown(() async {
    DriverAppTexts.reset();
    LiveDriverServices.instance = null;
    Money.forgetZone();
    await live?.dispose();
    live = null;
  });

  Future<void> open(
    WidgetTester t, {
    bool member = false,
    double text = 1,
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final client = MockClient((r) async {
      final path = r.url.path;
      asked.add(path);
      final account = path.endsWith('/driver/payout-account');
      if (account && down) return http.Response('{}', 500);
      return http.Response(
        jsonEncode(
          account
              ? {
                  'status': status,
                  'heldBalance': {'amountMinor': 0, 'currency': 'SEK'},
                  'nextPayoutAt': null,
                  if (paused)
                    'bankHold': {
                      'until': '2026-12-30T10:00:00Z',
                      'newLast4': '2222',
                    },
                }
              : path.endsWith('/driver/earnings')
              ? {
                  'currency': 'SEK',
                  'currencies': ['SEK'],
                  'periods': <Object>[],
                }
              : {'items': <Object>[], 'nextCursor': null},
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final origin = Uri.parse('https://api.test.movera.se');
    final api = ApiClient(client: client, baseUri: origin, tokens: tokens);
    await live?.dispose();
    LiveDriverServices.instance = live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: api,
      location: _NoGps(),
    );
    final account =
        DriverAccountSession(repository: DriverAccountRepository(api))..replace(
          DriverAccount.fromJson({
            'driverId': 'drv_1',
            'version': 1,
            'accountType': 'driver',
            if (member) ...{
              'fleet': {'fleetId': 'f1', 'name': 'Nord AB', 'role': 'member'},
              'payoutTo': 'fleet',
            },
          }),
        );
    final session = DriverSessionController();
    addTearDown(session.dispose);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        account: account,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => const WalletScreen(),
          ),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  String said(WidgetTester t) => t.widget<Text>(_state).data!;
  int reads() =>
      asked.where((p) => p.endsWith('/driver/payout-account')).length;

  for (final MapEntry(key: language, value: (added, finish, none))
      in _words.entries) {
    for (final (state, words) in [
      ('active', added),
      ('pending', finish),
      ('none', none),
    ]) {
      testWidgets('bank $state ($language)', (t) async {
        DriverAppTexts.language = language;
        status = state;
        await open(t);
        expect(said(t), words);
        expect(reads(), 1);

        await open(t, text: 3.12, size: const Size(320, 568));
        await t.ensureVisible(_state);
        await t.pump();
        final box = t.getRect(_state);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(320));
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('the read failed: no line', (t) async {
    down = true;
    await open(t);
    expect(find.text('Payout account'), findsOneWidget);
    expect(_state, findsNothing);
  });

  testWidgets('a fleet\'s driver: no line', (t) async {
    await open(t, member: true);
    expect(find.text('Payout account'), findsOneWidget);
    expect(_state, findsNothing);
  });

  testWidgets('a bank change pause: the bank\'s own state, the pause in its '
      'own place', (t) async {
    paused = true;
    await open(t);
    expect(said(t), 'Bank added');
    expect(find.byKey(const ValueKey('payout-bank-hold')), findsOneWidget);
  });

  testWidgets('back from My bank with a new bank: the row says so', (t) async {
    status = 'none';
    await open(t);
    expect(said(t), 'No payout account connected');
    status = 'active';
    await t.tap(find.text('Payout account'));
    await t.pumpAndSettle();
    expect(find.byType(MyBank), findsOneWidget);
    // One read for Wallet, one for My bank; none for the way back.
    expect(reads(), 2);
    Navigator.of(t.element(find.byType(MyBank))).pop();
    await t.pumpAndSettle();
    expect(said(t), 'Bank added');
    expect(reads(), 2);
  });

  // The card is taller than the screen: a list dropped it on the way down,
  // read the bank again and jumped back.
  testWidgets('My bank with the largest text scrolls to its end', (t) async {
    status = 'none';
    await open(t, text: 3.12, size: const Size(320, 568));
    unawaited(
      Navigator.of(
        t.element(find.byType(WalletScreen)),
      ).push(MaterialPageRoute<void>(builder: (_) => const MyBank())),
    );
    await t.pumpAndSettle();
    final before = reads();
    final position = t
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(MyBank),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    for (var i = 0; i < 2; i++) {
      position.jumpTo(position.maxScrollExtent);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(position.extentAfter, 0);
    final button = find.byKey(const ValueKey('payout-add-bank-button'));
    expect(t.getRect(button).bottom, lessThanOrEqualTo(568));
    expect(reads(), before);
    expect(t.takeException(), isNull);
  });
}

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
