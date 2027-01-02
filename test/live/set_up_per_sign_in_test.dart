import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/push/push_config.dart';
import 'package:movera/core/push/push_platform.dart';
import 'package:movera/core/push/push_registrar.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/session/driver_session_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audit/phase5/live_fixture.dart';

/// The set-up of a session belongs to that sign-in: another one gets its
/// own, and the phone's push address moves to who is signed in now.
String _jwt(String driverId, String session) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.'
      '${part({'sub': driverId, 'sid': session})}.sig';
}

/// A phone that allowed notifications, with one push address.
class _Phone implements PushPlatform {
  @override
  bool get supported => true;
  @override
  bool get ready => true;
  @override
  String get platformName => 'android';
  @override
  PushWebConfig? settingsFrom(PushConfig config) => config.androidConfig;
  @override
  Future<bool> prepare(PushWebConfig settings) async => true;
  @override
  void onTokenRefresh(void Function(String token) handler) {}
  @override
  Future<String> permission() async => 'granted';
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<String?> token(PushWebConfig config) async => 'phone-1';
  @override
  PushOpen? takeLaunchOpen() => null;
  @override
  void onOpen(void Function(PushOpen open) handler) {}
  @override
  void setOfferAlerts({required bool vibrate}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Each call: the path and the bearer it came with.
  late List<(String, String?)> calls;
  late MemoryTokenStore tokens;
  late LiveDriverServices live;
  late DriverSessionController session;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    tokens = MemoryTokenStore();
    final client = MockClient.streaming((request, body) async {
      final path = request.url.path;
      calls.add((path, request.headers['Authorization']));
      if (path.endsWith('/stream')) {
        return http.StreamedResponse(StreamController<List<int>>().stream, 200);
      }
      final Object answer = switch (path) {
        '/api/v1/push/config' => {
          'enabled': true,
          'androidConfig': {
            'apiKey': 'public-key',
            'appId': '1:42:android:driver',
            'messagingSenderId': '42',
            'projectId': 'movera-test',
          },
        },
        '/api/v1/driver/profile' => {'onlineStatus': 'offline', 'version': 3},
        '/api/v1/driver/availability' => {
          'onlineStatus': 'online',
          'version': 4,
        },
        '/api/v1/driver/offers' => {'items': <Object>[]},
        _ => <String, Object>{},
      };
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(answer))),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final origin = Uri.parse('https://api.test.movera.se');
    final api = ApiClient(client: client, baseUri: origin, tokens: tokens);
    live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: api,
      location: FixedGps(),
      locationEvery: const Duration(hours: 1),
    );
    final push = PushRegistrar(
      platform: _Phone(),
      api: ApiPushApi(api, app: 'driver'),
      store: PrefsPushStore(),
      explain: () async => true,
    );
    live.afterSignedIn = () => unawaited(push.signedIn());
    session = DriverSessionController(
      repository: MemoryDriverSessionRepository(),
    );
    addTearDown(() async {
      await live.dispose();
      session.dispose();
    });
  });

  List<String?> bearersOf(String path) => [
    for (final (asked, bearer) in calls)
      if (asked == path) bearer,
  ];
  const register = '/api/v1/push/devices';
  const zones = '/api/v1/driver/zones';

  /// The app starts with a kept session of driver A.
  Future<String> keptSession() async {
    final kept = _jwt('drv_A', 'sid_1');
    await tokens.save(access: kept, refresh: 'r1');
    live.attach(session);
    await pumpEventQueue();
    expect(bearersOf(register), ['Bearer $kept']);
    expect(bearersOf(zones), ['Bearer $kept']);
    return kept;
  }

  for (final (who, next) in [
    ('another driver', 'drv_B'),
    ('the same driver again', 'drv_A'),
  ]) {
    test('$who signs in over a session that did not end: the push address is '
        'registered with his new session', () async {
      final kept = await keptSession();
      final fresh = _jwt(next, 'sid_2');
      await tokens.save(access: fresh, refresh: 'r2');
      live.signedIn(1);
      await pumpEventQueue();
      expect(bearersOf(register), ['Bearer $kept', 'Bearer $fresh']);
      expect(bearersOf(zones), ['Bearer $kept', 'Bearer $fresh']);
      expect(bearersOf('/api/v1/driver/config/stream').last, 'Bearer $fresh');
    });
  }

  test('Go online right after such a sign-in works', () async {
    await keptSession();
    final fresh = _jwt('drv_B', 'sid_2');
    await tokens.save(access: fresh, refresh: 'r2');
    live.signedIn(1);
    expect(await live.presence.goOnline(), isNull);
    session.setOnline(true);
    await pumpEventQueue();
    expect(live.presence.serverOnline, isTrue);
    expect(session.isOnline, isTrue);
    expect(bearersOf('/api/v1/driver/availability'), ['Bearer $fresh']);
    await live.presence.goOffline();
  });

  test('the same session twice is set up once', () async {
    final kept = await keptSession();
    live.signedIn();
    await pumpEventQueue();
    expect(bearersOf(register), ['Bearer $kept']);
    await tokens.save(access: _jwt('drv_B', 'sid_2'), refresh: 'r2');
    live
      ..signedIn(1)
      ..signedIn(1);
    await pumpEventQueue();
    expect(bearersOf(register), hasLength(2));
  });

  test('a kept session read late never takes the place of a sign-in', () async {
    final fresh = _jwt('drv_B', 'sid_2');
    await tokens.save(access: fresh, refresh: 'r2');
    live.signedIn(1);
    await pumpEventQueue();
    live.attach(session);
    await pumpEventQueue();
    expect(bearersOf(register), ['Bearer $fresh']);
    expect(bearersOf(zones), ['Bearer $fresh']);
  });
}
