import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/token_store.dart';

/// Job 19 (D11, driver): a 403 account_suspended that arrives just after
/// sign-out belongs to the driver who left. It must not mark the next
/// sign-in as Suspended (the rider app guards the same way).
void main() {
  late MemoryTokenStore tokens;
  late Completer<void> hold;
  late int told;
  late ApiClient api;

  setUp(() async {
    tokens = MemoryTokenStore();
    await tokens.save(access: 'a1', refresh: 'r1');
    hold = Completer<void>();
    told = 0;
    api = ApiClient(
      client: MockClient((request) async {
        await hold.future;
        return http.Response(
          jsonEncode({
            'code': 'forbidden',
            'reason': 'account_suspended',
            'message': 'x',
          }),
          403,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    )..onAccountSuspended = () => told++;
  });

  Future<void> refused(Future<Object?> call) =>
      expectLater(call, throwsA(isA<ApiError>()));

  test('signed in all along: Suspended, once', () async {
    hold.complete();
    await refused(api.get('/driver/home-badges'));
    expect(told, 1);
  });

  test('signed out before the answer: nobody is marked', () async {
    final late = api.get('/driver/home-badges');
    await Future<void>.delayed(Duration.zero);
    await tokens.clear();
    hold.complete();
    await refused(late);
    expect(told, 0);
  });

  test('another driver signed in before the answer: not marked', () async {
    final late = api.get('/driver/home-badges');
    await Future<void>.delayed(Duration.zero);
    await tokens.clear();
    await tokens.save(access: 'b1', refresh: 'r2');
    hold.complete();
    await refused(late);
    expect(told, 0);
  });
}
