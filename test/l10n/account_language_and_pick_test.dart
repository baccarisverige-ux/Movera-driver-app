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

/// The account's language and the driver's own pick are two things: the
/// account's is only shown, and only a pick is saved to the account.
void main() {
  late Map<String, Object?> onServer;
  late List<Object?> saved;
  late DriverAccountSession session;

  /// The driver whose account the server answers with.
  void account(String id, String? language) =>
      onServer = {'driverId': id, 'version': 1, 'language': ?language};

  Future<void> signIn(String id, String? language) async {
    account(id, language);
    await session.refresh();
    await pumpEventQueue();
  }

  /// The app closed and opened again on this phone.
  Future<void> restart({String phone = 'en'}) async {
    DriverLanguage.resetForTest();
    DriverLanguage.applyDevice(phoneLanguage: phone);
    await DriverLanguage.restore();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    saved = [];
    session = DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient((request) async {
            if (request.method == 'PATCH') {
              final language = (jsonDecode(request.body) as Map)['language'];
              saved.add('${onServer['driverId']} $language');
              onServer = {
                ...onServer,
                'language': language,
                'version': (onServer['version']! as int) + 1,
              };
            }
            return http.Response(
              jsonEncode(onServer),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    );
    await restart();
    DriverLanguage.saveToAccount = session.saveLanguage;
  });
  tearDown(() {
    DriverLanguage.saveToAccount = null;
    DriverLanguage.resetForTest();
  });

  String shown() => DriverLanguage.current.value;

  test('the next driver on the phone sees his own language and his account '
      'is not changed', () async {
    await signIn('A', 'fr');
    expect(shown(), 'fr');
    session.clear();
    await signIn('B', 'sv');
    expect(shown(), 'sv');
    expect(saved, isEmpty);
    expect(onServer['language'], 'sv');
  });

  test(
    'the next driver has no language yet: the phone\'s, nothing saved',
    () async {
      await signIn('A', 'fr');
      session.clear();
      await signIn('B', null);
      expect(shown(), 'en');
      expect(saved, isEmpty);
    },
  );

  test('signed out: the phone\'s language again', () async {
    await signIn('A', 'fr');
    session.clear();
    expect(shown(), 'en');
    expect(DriverLanguage.choice, isNull);
  });

  test('the account\'s language is not a pick', () async {
    await signIn('A', 'fr');
    expect(shown(), 'fr');
    expect(DriverLanguage.choice, isNull);
    // The phone reports its own language late: the account's still stands.
    DriverLanguage.applyDevice(phoneLanguage: 'sv');
    expect(shown(), 'fr');
    // Changed on another phone: the next read shows it.
    await signIn('A', 'sv');
    expect(shown(), 'sv');
    expect(saved, isEmpty);
  });

  test(
    'a pick is saved, wins over the account and survives a restart',
    () async {
      await signIn('A', 'fr');
      await DriverLanguage.choose('sv');
      await pumpEventQueue();
      expect(shown(), 'sv');
      expect(saved, ['A sv']);
      await restart();
      expect(shown(), 'sv');
      await signIn('A', 'sv');
      expect(shown(), 'sv');
      expect(saved, ['A sv']);
    },
  );

  test('a pick made before the sign-in wins and is saved once', () async {
    await DriverLanguage.choose('sv');
    await signIn('A', 'fr');
    expect(shown(), 'sv');
    expect(saved, ['A sv']);
    await signIn('A', 'sv');
    expect(saved, ['A sv']);
  });

  // States what the app does; which of the two should win is not decided here.
  test('nothing picked, account sv on a phone in fr: sv once the account is '
      'read; after a restart fr until it is read again', () async {
    await restart(phone: 'fr');
    expect(shown(), 'fr');
    await signIn('A', 'sv');
    expect(shown(), 'sv');
    await restart(phone: 'fr');
    expect(shown(), 'fr');
    await signIn('A', 'sv');
    expect(shown(), 'sv');
    expect(saved, isEmpty);
  });
}
