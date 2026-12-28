import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `contract.json#noticeLanguage.appLanguage`: the server is told which
/// language the app shows, when its answer says another one.
void main() {
  /// The profile as the server holds it.
  late Map<String, Object?> onServer;

  /// The body of every profile save, in order.
  late List<Map<String, Object?>> sent;
  late List<String?> keys;
  late bool offline;
  Completer<void>? hold;
  late DriverAccountSession session;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  /// The server of the contract; without the key `appLanguage` it is one
  /// from before it, that refuses a save with no expectedVersion.
  Future<http.Response> server(http.Request request) async {
    if (request.method != 'PATCH') return json(200, onServer);
    final body = (jsonDecode(request.body) as Map).cast<String, Object?>();
    sent.add(body);
    keys.add(request.headers['Idempotency-Key']);
    await hold?.future;
    if (offline) throw http.ClientException('offline');
    final alone = body.length == 1 && body.containsKey('appLanguage');
    if (alone && !onServer.containsKey('appLanguage')) {
      return json(400, {'error': 'invalid_request'});
    }
    if (!alone && body['expectedVersion'] != onServer['version']) {
      return json(409, {'error': 'version_conflict'});
    }
    final emptied =
        body['language'] != null &&
        body['language'] != onServer['language'] &&
        !body.containsKey('appLanguage') &&
        onServer.containsKey('appLanguage');
    onServer = {
      ...onServer,
      if (emptied) 'appLanguage': null,
      'language': ?body['language'],
      'appLanguage': ?body['appLanguage'],
      if (!alone) 'version': (onServer['version']! as int) + 1,
    };
    return json(200, onServer);
  }

  Future<void> read() async {
    await session.refresh();
    await pumpEventQueue();
  }

  Map<String, Object?> driver({String? language, String? shown}) => {
    'driverId': 'A',
    'version': 1,
    'language': language,
    'appLanguage': shown,
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sent = [];
    keys = [];
    offline = false;
    hold = null;
    DriverLanguage.resetForTest();
    DriverLanguage.applyDevice(phoneLanguage: 'fr');
    session = DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient(server),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    );
    DriverLanguage.saveToAccount = session.saveLanguage;
  });
  tearDown(() {
    session.dispose();
    DriverLanguage.saveToAccount = null;
    DriverLanguage.resetForTest();
  });

  test('the profile says another language than the one shown: told once, '
      'alone, with a key', () async {
    onServer = driver();
    await read();
    expect(sent, [
      {'appLanguage': 'fr'},
    ]);
    expect(keys.single, isNotEmpty);
    expect(onServer['version'], 1);
    expect(onServer['language'], isNull, reason: 'the account is not touched');
    await read();
    expect(sent, hasLength(1), reason: 'the server knows it');
  });

  test('the server has it already: nothing is sent', () async {
    onServer = driver(language: 'sv', shown: 'sv');
    await read();
    expect(sent, isEmpty);
  });

  test('a server from before it: nothing is sent, a pick is saved as '
      'before', () async {
    onServer = {'driverId': 'A', 'version': 1, 'language': 'sv'};
    await read();
    expect(sent, isEmpty);
    await DriverLanguage.choose('en');
    await pumpEventQueue();
    expect(sent, [
      {'expectedVersion': 1, 'language': 'en'},
    ]);
  });

  test('a pick: one save with both', () async {
    onServer = driver(language: 'fr', shown: 'fr');
    await read();
    await DriverLanguage.choose('sv');
    await pumpEventQueue();
    expect(sent, [
      {'expectedVersion': 1, 'language': 'sv', 'appLanguage': 'sv'},
    ]);
    expect(onServer['appLanguage'], 'sv');
  });

  test('a pick from before the sign-in: one save with both', () async {
    await DriverLanguage.choose('sv');
    expect(sent, isEmpty);
    onServer = driver(language: 'fr');
    await read();
    expect(sent, [
      {'expectedVersion': 1, 'language': 'sv', 'appLanguage': 'sv'},
    ]);
  });

  test('a pick the account has already: only what is shown is told', () async {
    onServer = driver(language: 'sv', shown: 'sv');
    await read();
    onServer = {...onServer, 'appLanguage': 'en'};
    await DriverLanguage.choose('sv');
    await read();
    expect(sent, [
      {'appLanguage': 'sv'},
    ]);
  });

  test('the phone changes its language and the app with it: told', () async {
    onServer = driver(shown: 'fr');
    await read();
    DriverLanguage.applyDevice(phoneLanguage: 'en');
    await pumpEventQueue();
    expect(sent, [
      {'appLanguage': 'en'},
    ]);
  });

  test('changed again while it is being told: the last one is told', () async {
    onServer = driver(shown: 'sv');
    hold = Completer<void>();
    await read();
    DriverLanguage.applyDevice(phoneLanguage: 'en');
    await pumpEventQueue();
    expect(sent, hasLength(1));
    hold!.complete();
    hold = null;
    await pumpEventQueue();
    expect(sent, [
      {'appLanguage': 'fr'},
      {'appLanguage': 'en'},
    ]);
    expect(onServer['appLanguage'], 'en');
  });

  test('offline: quiet, no loop; the next profile read tells it', () async {
    onServer = driver();
    offline = true;
    await read();
    expect(sent, hasLength(1));
    offline = false;
    await read();
    expect(sent, hasLength(2));
    expect(onServer['appLanguage'], 'fr');
  });

  test('signed out: nothing is sent', () async {
    onServer = driver(shown: 'fr');
    await read();
    session.clear();
    DriverLanguage.applyDevice(phoneLanguage: 'en');
    await pumpEventQueue();
    expect(sent, isEmpty);
  });
}
