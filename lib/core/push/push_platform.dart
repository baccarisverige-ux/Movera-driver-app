import 'package:movera/core/push/push_config.dart';
import 'package:movera/core/push/push_platform_io.dart'
    if (dart.library.js_interop) 'package:movera/core/push/push_platform_web.dart';

/// What a push tap carries (contract v0.18.3 `auth.devices.sending.data`).
class PushOpen {
  const PushOpen({required this.notificationId, this.deepLink});

  /// A new message in the ride's chat (kind `trip_message`, the app was away)
  /// carries the ride's own link, so an older app opens the ride. This app
  /// opens the chat: the link gets `/chat` here (web: the service worker).
  static String? linkOf(String? link, {Object? kind}) =>
      kind == 'trip_message' && link != null && _tripLink.hasMatch(link.trim())
      ? '${link.trim()}/chat'
      : link;

  static final RegExp _chatLink = RegExp(
    r'^movera-driver://trips?/([^/?#]+)/chat$',
  );

  /// The ride whose chat the tap opens ([linkOf]), else null.
  String? get chatTripId {
    final match = _chatLink.firstMatch(deepLink?.trim() ?? '');
    final id = match == null ? null : Uri.decodeComponent(match.group(1)!);
    return id == null || id.isEmpty ? null : id;
  }

  final String notificationId;
  final String? deepLink;

  static final RegExp _offerLink = RegExp(
    r'^movera-driver://offers/([^/?#]+)$',
  );

  /// G4 decision 1 (contract v0.18.6 `driverOffers.push`): the offer of a
  /// `new_offer` push (`movera-driver://offers/{offerId}`), else null. Its
  /// `notificationId` is not a bell notice (never marked read).
  String? get offerId {
    final match = _offerLink.firstMatch(deepLink?.trim() ?? '');
    final id = match == null ? null : Uri.decodeComponent(match.group(1)!);
    return id == null || id.isEmpty ? null : id;
  }

  static final RegExp _tripLink = RegExp(r'^movera-driver://trips?/([^/?#]+)$');

  /// The trip of a trip push, else null. The tap brings back the trip
  /// screen (no bell list over it):
  /// - contract v0.18.14 `onTrip.routeChange.driverPush` (kind
  ///   `route_change`, bell false): `movera-driver://trips/{tripId}`;
  /// - finder A1 (2026-11-07): `onTrip.rideCheck.push` (kind `ride_check`,
  ///   bell false) and `pickupWaiting.headingCheck.notHeadingNotice` use
  ///   the singular `movera-driver://trip/{tripId}`.
  String? get routeChangeTripId {
    final match = _tripLink.firstMatch(deepLink?.trim() ?? '');
    final id = match == null ? null : Uri.decodeComponent(match.group(1)!);
    return id == null || id.isEmpty ? null : id;
  }

  static final RegExp _callLink = RegExp(
    r'^movera-driver://trips/([^/?#]+)/call$',
  );

  /// Contract v0.18.56 §78 `inAppCalls.push` (owner Q79): the trip of a
  /// `call_ringing` push (`movera-driver://trips/{tripId}/call`), else
  /// null. The tap brings back the trip screen; its stream brings the
  /// incoming-call sheet while the call still rings (a call that no
  /// longer rings shows nothing).
  String? get callTripId {
    final match = _callLink.firstMatch(deepLink?.trim() ?? '');
    final id = match == null ? null : Uri.decodeComponent(match.group(1)!);
    return id == null || id.isEmpty ? null : id;
  }

  /// v0.18.195 (`contract.json#biometricSignIn.invitePush`): the one-time
  /// Face ID push (`movera-driver://face-id`) opens the Face ID screen.
  bool get faceIdInvite => deepLink?.trim() == 'movera-driver://face-id';

  static final RegExp _supportLink = RegExp(
    r'^movera-driver://support/([^/?#]+)$',
  );

  /// Contract v0.18.53 §75 `support.answerPush` (owner Q39): the ticket of
  /// a `support_reply` push (`movera-driver://support/{ticketId}`), else
  /// null. The tap opens that ticket in Support (its answer is there).
  String? get supportTicketId {
    final match = _supportLink.firstMatch(deepLink?.trim() ?? '');
    final id = match == null ? null : Uri.decodeComponent(match.group(1)!);
    return id == null || id.isEmpty ? null : id;
  }
}

/// The device side of push: the permission, the FCM token and taps.
///
/// The web build (what is live) uses Firebase Cloud Messaging through
/// `web/movera_push.js` and the service worker `web/firebase-messaging-sw.js`,
/// both started from [PushConfig] at run time. Android (BQ-V43, contract
/// v0.18.105) starts Firebase from the server's public Android settings
/// (`native_push_platform.dart`). iOS (v0.18.156) does the same from the
/// server's public iOS settings (`iosConfig`).
abstract class PushPlatform {
  bool get supported;

  /// True once push can read the permission here (web: when supported;
  /// Android: after [prepare] started Firebase).
  bool get ready;

  /// This platform's settings in the server's answer, or null (push off).
  PushWebConfig? settingsFrom(PushConfig config);

  /// Starts push with [settings]; false when it cannot (push stays off).
  Future<bool> prepare(PushWebConfig settings);

  /// Called when the push service gives this device a new token.
  void onTokenRefresh(void Function(String token) handler);

  /// `granted`, `denied` or `default` (not asked yet).
  Future<String> permission();

  /// Asks the system once; true when allowed.
  Future<bool> requestPermission();

  /// The FCM token, or null when there is none.
  Future<String?> token(PushWebConfig config);

  /// `web`, `android` or `ios`.
  String get platformName;

  /// The push the app was opened from, once.
  PushOpen? takeLaunchOpen();

  /// Called on every tap on a push while the app runs.
  void onOpen(void Function(PushOpen open) handler);

  /// G4-E6: tells the push side (the web service worker) whether an offer
  /// push may vibrate: only while the driver's own Vibrate setting is on.
  void setOfferAlerts({required bool vibrate});
}

PushPlatform createPushPlatform() => createPlatformPush();
