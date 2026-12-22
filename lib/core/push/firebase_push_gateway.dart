import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:movera/core/push/native_push_platform.dart';
import 'package:movera/core/push/push_config.dart';
import 'package:movera/core/push/push_platform.dart';

/// BQ-V43: the real [NativePushGateway] (FlutterFire). Started only from
/// the server's public settings, never from a file in the app.
class FirebasePushGateway implements NativePushGateway {
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Future<void> start(PushWebConfig settings) async {
    if (Firebase.apps.isNotEmpty) return;
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: settings.apiKey,
        appId: settings.appId,
        messagingSenderId: settings.messagingSenderId,
        projectId: settings.projectId,
        iosBundleId: settings.iosBundleId,
      ),
    );
    // v0.18.193 (contract.json#diagnosticTrace, area push): every push that
    // comes while the app is open (type and sound name only).
    FirebaseMessaging.onMessage.listen((m) {
      TraceLog.instance.push(
        'received',
        type: _kind(m),
        sound:
            m.notification?.apple?.sound?.name ??
            m.notification?.android?.sound,
      );
      // Job 4 step 6c/6d: the bell reads its count again (and an important
      // notice plays its short tone).
      ForegroundNotices.instance.received(m.data);
    }, onError: (Object _) {});
    if (_isIos) {
      // v0.18.156: a push that comes while the app is open is not shown
      // (the offer stream and the bell list show it), as on Android.
      await _messaging.setForegroundNotificationPresentationOptions();
    }
  }

  static bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// v0.18.156: on iOS FCM gives a token only once APNs gave this phone
  /// its own token (right after the permission); wait for it up to 5 s.
  /// False: not yet (the registrar tries again when the app comes back).
  Future<bool> _apnsReady() async {
    if (!_isIos) return true;
    for (var i = 0; i < 10; i++) {
      if (await _messaging.getAPNSToken() != null) return true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return false;
  }

  @override
  Future<String> permission() async =>
      _status((await _messaging.getNotificationSettings()).authorizationStatus);

  @override
  Future<bool> requestPermission() async {
    // iOS: alert, sound and badge (the defaults); Android 13+: the system
    // notification permission.
    final settings = await _messaging.requestPermission();
    final granted = _status(settings.authorizationStatus) == 'granted';
    TraceLog.instance.record('perm', 'permission', {
      'type': 'push',
      'granted': granted,
    });
    return granted;
  }

  static String _status(AuthorizationStatus status) => switch (status) {
    AuthorizationStatus.authorized ||
    AuthorizationStatus.provisional => 'granted',
    AuthorizationStatus.denied ||
    AuthorizationStatus.deniedPermanently => 'denied',
    AuthorizationStatus.notDetermined => 'default',
  };

  @override
  Future<String?> token() async {
    if (!await _apnsReady()) return null;
    final token = await _messaging.getToken();
    return token == null || token.isEmpty ? null : token;
  }

  @override
  Future<PushOpen?> initialOpen() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _open(message);
  }

  /// The push kind from its data (`kind` or `type`), for the trace only.
  static String? _kind(RemoteMessage m) {
    final kind = m.data['kind'] ?? m.data['type'];
    return kind is String ? kind : null;
  }

  @override
  Stream<PushOpen> get onOpened => FirebaseMessaging.onMessageOpenedApp
      .map((m) {
        TraceLog.instance.push('opened', type: _kind(m));
        return m;
      })
      .map(_open)
      .where((open) => open != null)
      .cast<PushOpen>();

  @override
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  /// Contract `auth.devices.sending.data` / `driverOffers.push.data`.
  static PushOpen? _open(RemoteMessage message) {
    final id = message.data['notificationId'];
    if (id is! String || id.isEmpty) return null;
    final link = message.data['deepLink'];
    return PushOpen(
      notificationId: id,
      deepLink: PushOpen.linkOf(
        link is String && link.isNotEmpty ? link : null,
        kind: message.data['kind'],
      ),
    );
  }
}
