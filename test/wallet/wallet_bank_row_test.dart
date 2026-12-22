import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wallet's "Payout account" row says "No payout account connected" to
/// everyone, also to a driver whose bank is active on the server
/// (GET /driver/payout-account), while My bank says "Bank added".
/// RED on purpose: the words are not decided yet.
void main() {
  LiveDriverServices? live;

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() async {
    DriverAppTexts.reset();
    LiveDriverServices.instance = null;
    Money.forgetZone();
    await live?.dispose();
    live = null;
  });

  Future<void> open(WidgetTester t, String status) async {
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final client = MockClient((r) async {
      final path = r.url.path;
      return http.Response(
        jsonEncode(
          path.endsWith('/driver/payout-account')
              ? {
                  'status': status,
                  'heldBalance': {'amountMinor': 0, 'currency': 'SEK'},
                  'nextPayoutAt': status == 'active'
                      ? '2026-12-28T07:00:00Z'
                      : null,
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
    LiveDriverServices.instance = live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    await t.pumpWidget(const MaterialApp(home: WalletScreen()));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('no bank: "No payout account connected" is true', (t) async {
    await open(t, 'none');
    expect(find.text('No payout account connected'), findsOneWidget);
  });

  testWidgets('bank active: the row does not say that there is none', (
    t,
  ) async {
    await open(t, 'active');
    expect(find.text('Payout account'), findsOneWidget);
    expect(find.text('No payout account connected'), findsNothing);
  });
}

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
