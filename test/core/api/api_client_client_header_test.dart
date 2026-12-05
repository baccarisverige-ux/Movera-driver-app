import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';

/// Contract v0.18.202 (movera-contracts#237 at 7369102, X-Movera-Client):
/// the app and the phone's system, nothing personal; never on the web.
void main() {
  test('the value: MoveraDriver/<x.y.z|dev> (iOS <ver> | Android)', () {
    expect(
      ApiClient.clientHeaderValue(
        platform: 'ios',
        appVersion: '1.4.0+12',
        osVersion: 'Version 26.1 (Build 23B85)',
      ),
      'MoveraDriver/1.4.0 (iOS 26.1)',
    );
    expect(
      ApiClient.clientHeaderValue(
        platform: 'android',
        appVersion: 'dev',
        osVersion: null,
      ),
      'MoveraDriver/dev (Android)',
    );
    expect(
      ApiClient.clientHeaderValue(
        platform: null,
        appVersion: '1.0.0',
        osVersion: null,
      ),
      isNull,
      reason: 'web: never sent',
    );
  });

  test('sent beside the other headers; not sent when null', () async {
    final seen = <http.Request>[];
    ApiClient api() => ApiClient(
      client: MockClient((r) async {
        seen.add(r);
        return http.Response(
          jsonEncode({}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
    final before = ApiClient.moveraClient;
    addTearDown(() => ApiClient.moveraClient = before);
    ApiClient.moveraClient = 'MoveraDriver/1.4.0 (Android)';
    await api().get('/api/v1/x');
    await api().post('/api/v1/y');
    for (final r in seen) {
      expect(r.headers['X-Movera-Client'], 'MoveraDriver/1.4.0 (Android)');
    }
    ApiClient.moveraClient = null;
    seen.clear();
    await api().get('/api/v1/x');
    expect(seen.single.headers.containsKey('X-Movera-Client'), isFalse);
  });
}
