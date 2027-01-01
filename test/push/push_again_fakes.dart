// The phone, server and storage of the push_*_again tests, and the
// registrar between them.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/push/push_config.dart';
import 'package:movera/core/push/push_platform.dart';
import 'package:movera/core/push/push_registrar.dart';

const pushWeb = PushWebConfig(
  apiKey: 'k',
  appId: '1:42:web:driver',
  messagingSenderId: '42',
  projectId: 'p',
);

class AgainPlatform implements PushPlatform {
  String state = 'granted';
  int asked = 0;
  void Function(String token)? refreshed;

  @override
  bool get supported => true;
  @override
  bool get ready => true;
  @override
  String get platformName => 'web';
  @override
  PushWebConfig? settingsFrom(PushConfig config) => config.webConfig;
  @override
  Future<bool> prepare(PushWebConfig settings) async => true;
  @override
  void onTokenRefresh(void Function(String token) handler) =>
      refreshed = handler;
  @override
  Future<String> permission() async => state;
  @override
  Future<bool> requestPermission() async {
    asked++;
    state = 'granted';
    return true;
  }

  @override
  Future<String?> token(PushWebConfig config) async => 'fcm-1';
  @override
  PushOpen? takeLaunchOpen() => null;
  @override
  void onOpen(void Function(PushOpen open) handler) {}
  @override
  void setOfferAlerts({required bool vibrate}) {}
}

class AgainApi implements PushApi {
  Object? configFails;
  Object? registerFails;
  PushConfig answer = const PushConfig(enabled: true, webConfig: pushWeb);
  Completer<void>? hold;
  int reads = 0;
  final registered = <String>[];

  @override
  Future<PushConfig> config({String platform = 'web'}) async {
    reads++;
    final fails = configFails;
    await hold?.future;
    if (fails != null) throw fails;
    return answer;
  }

  @override
  Future<void> register(String token, String platform) async {
    final fails = registerFails;
    if (fails != null) throw fails;
    registered.add(token);
  }

  @override
  Future<void> unregister(String token) async {}
}

class AgainStore implements PushStore {
  bool told = true;
  String? saved;
  @override
  Future<bool> explained() async => told;
  @override
  Future<void> setExplained() async => told = true;
  @override
  Future<String?> token() async => saved;
  @override
  Future<void> setToken(String? token) async => saved = token;
}

/// The phone without a network.
final noNetwork = http.ClientException('no network');

/// The server's own no.
const refusedByServer = ApiError(
  code: 'forbidden',
  message: 'no',
  requestId: 'r',
  statusCode: 403,
);

class AgainPush {
  AgainPush() {
    registrar = PushRegistrar(
      platform: platform,
      api: api,
      store: store,
      explain: () async {
        sheets++;
        return true;
      },
      whenResumed: _waiting.add,
    );
  }

  final platform = AgainPlatform();
  final api = AgainApi();
  final store = AgainStore();
  int sheets = 0;
  final _waiting = <VoidCallback>[];
  late final PushRegistrar registrar;

  /// The app comes to the front.
  Future<void> resume() async {
    final now = [..._waiting];
    _waiting.clear();
    for (final callback in now) {
      callback();
    }
    await pumpEventQueue();
  }
}
