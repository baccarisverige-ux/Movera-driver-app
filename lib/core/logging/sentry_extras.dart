import 'dart:async';

import 'package:flutter/widgets.dart';

/// Contract v0.18.201 (`contract.json#sentryTest`; owner 2026-12-04, Rules
/// plan/sentry-check-2026-12-04.md): the admin's one-shot Sentry test event
/// and the opt-in handled network errors, both behind the same Sentry switch.
/// Only fixed texts are sent (they are in `contract.json#sentry.allow
/// .messages`); never a URL with ids or a query, headers, bodies or the error
/// text.
const sentryTestMessage = 'Movera Sentry test';

/// `contract.json#sentryTest.netErrors.kinds`: kind -> the fixed message.
const sentryNetErrorMessages = <String, String>{
  'timeout': 'Network error: timeout',
  'connection': 'Network error: connection',
  'tls': 'Network error: tls',
  'server': 'Network error: server',
  'other': 'Network error: other',
};

/// D-B (Fable review 2026-12-12): failures held in the background are not
/// invisible. When the app is next on screen (or right before the next event
/// in front) one fixed message says how many, by bucket. Needs the matching
/// note in contract.json#sentryTest.netErrors and sentry.allow.messages.
const sentryNetHeldMessages = <String>[
  'Network errors held in background: 1-9',
  'Network errors held in background: 10-99',
  'Network errors held in background: 100+',
];

/// The fixed text for [count] held failures.
String sentryNetHeldMessage(int count) => count >= 100
    ? sentryNetHeldMessages[2]
    : count >= 10
    ? sentryNetHeldMessages[1]
    : sentryNetHeldMessages[0];

final _testId = RegExp(r'^[0-9a-f]{16}$');

/// GET /telemetry/sentry-switch: { on, netErrors?, testId? }.
class SentrySwitchAnswer {
  const SentrySwitchAnswer({
    required this.on,
    this.netErrors = false,
    this.testId,
  });

  final bool on;

  /// True only while on AND the admin setting "Send network errors" is on.
  final bool netErrors;

  /// The newest unexpired test request (16 lowercase hex), or null.
  final String? testId;

  /// null = not an answer (the caller keeps things as they are).
  static SentrySwitchAnswer? fromJson(Object? map) {
    if (map is! Map) return null;
    final on = map['on'] == true;
    final id = map['testId'];
    return SentrySwitchAnswer(
      on: on,
      netErrors: on && map['netErrors'] == true,
      testId: on && id is String && _testId.hasMatch(id) ? id : null,
    );
  }
}

/// Sends exactly ONE test event per new testId; the sent ids are kept in
/// memory, so the every-minute check never sends the same test twice.
class SentryTestSender {
  SentryTestSender(this.send);

  final Future<void> Function(String message) send;
  final Set<String> _sent = <String>{};

  /// true = a test event was sent now.
  Future<bool> maybeSend(String? testId) async {
    if (testId == null || !_testId.hasMatch(testId) || _sent.contains(testId)) {
      return false;
    }
    _sent.add(testId);
    try {
      await send(sentryTestMessage);
    } catch (_) {
      // Never fatal; the admin card simply shows no arrival.
    }
    return true;
  }
}

/// `contract.json#sentryTest.netErrors.kindRule`: the kind of a failed call,
/// or null when it is not sent (any answer below 500, a cancelled call).
/// [status] is the HTTP status (int) or the bug log's result text
/// ('timeout', 'offline', ...); [error] the caught error, read by its type
/// name only (never its text, which can hold a URL).
String? sentryNetErrorKind(Object? status, [Object? error]) {
  if (status is int) return status >= 500 && status <= 599 ? 'server' : null;
  final type = error == null ? '' : error.runtimeType.toString().toLowerCase();
  final result = status is String ? status.toLowerCase() : '';
  if (result.contains('cancel') || type.contains('cancel')) return null;
  if (result == 'timeout' || type.contains('timeout')) return 'timeout';
  if (type.contains('handshake') ||
      type.contains('tls') ||
      type.contains('certificate')) {
    return 'tls';
  }
  if (type.contains('socket') ||
      type.contains('clientexception') ||
      type.contains('connection') ||
      (error == null && result == 'offline')) {
    return 'connection';
  }
  return 'other';
}

/// Whether the app is on screen (resumed); true without a binding (tests,
/// tools) or before the first lifecycle state.
bool appOnScreen() {
  try {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  } catch (_) {
    return true;
  }
}

/// Adds the http breadcrumb and sends the fixed message [msg] (level warning).
typedef SentryNetErrorSend =
    Future<void> Function(String msg, String method, String route, int? code);

/// The network-error sender with the client-side limits of
/// `contract.json#sentryTest.netErrors.rateLimit`: at most 1 event per kind
/// per 5 minutes and 10 per hour; everything over the limit is dropped.
class SentryNetErrorReporter {
  SentryNetErrorReporter({
    required this.send,
    DateTime Function()? clock,
    bool Function()? inFront,
  }) : _clock = clock ?? DateTime.now,
       _inFront = inFront ?? (() => true);

  /// Adds one http breadcrumb (method, status, route template) and sends the
  /// fixed message at level warning.
  final SentryNetErrorSend send;
  final DateTime Function() _clock;
  final bool Function() _inFront;

  /// D-B (Sentry MOVERA-DRIVER-1/-3, 2026-12-12): 63 "connection" and 3
  /// "timeout" events from one iPhone, all with the app in the background,
  /// where iOS cuts or suspends a backgrounded app's network (expected, not a
  /// fault). A call that got no answer (connection, timeout) while the app is
  /// not on screen is counted here and not sent. An answer (5xx) proves the
  /// network was there and is still sent; so is every failure in front.
  int heldInBackground = 0;

  /// When the first failure of [heldInBackground] was held.
  DateTime? heldSince;

  /// The last held call (method, route template) for the summary's one
  /// breadcrumb.
  ({String method, String route})? _heldLast;

  static const _noAnswer = {'connection', 'timeout'};

  /// On only while Sentry is started AND the switch answered netErrors true.
  bool enabled = false;

  static const perKind = Duration(minutes: 5);
  static const perHour = 10;

  final Map<String, DateTime> _lastByKind = <String, DateTime>{};
  final List<DateTime> _sent = <DateTime>[];

  /// [route] must already be a route template (no host, query or ids).
  /// true = an event was sent.
  bool report(String method, String route, Object? status, [Object? error]) {
    if (!enabled) return false;
    final kind = sentryNetErrorKind(status, error);
    if (kind == null) return false;
    if (_noAnswer.contains(kind) && !_inFront()) {
      heldInBackground++;
      heldSince ??= _clock();
      _heldLast = (
        method: method.toUpperCase(),
        route: route.split('?').first.split('#').first,
      );
      return false;
    }
    // In front: the held summary goes first (rate-limited like the rest).
    flushHeld();
    final now = _clock();
    if (!_allow(kind, now)) return false;
    final path = route.split('?').first.split('#').first;
    unawaited(
      send(
        sentryNetErrorMessages[kind]!,
        method.toUpperCase(),
        path,
        status is int ? status : null,
      ).catchError((Object _) {}),
    );
    return true;
  }

  /// The client-side limits of contract.json#sentryTest.netErrors.rateLimit.
  bool _allow(String kind, DateTime now) {
    final last = _lastByKind[kind];
    if (last != null && now.difference(last) < perKind) return false;
    _sent.removeWhere((t) => now.difference(t) >= const Duration(hours: 1));
    if (_sent.length >= perHour) return false;
    _lastByKind[kind] = now;
    _sent.add(now);
    return true;
  }

  /// The app is on screen: one fixed message for the failures held in the
  /// background ([sentryNetHeldMessage], one http breadcrumb of the last
  /// held call), within the same limits. True when it was sent; the count
  /// then starts again. Over the limit the count keeps growing.
  bool flushHeld() {
    final count = heldInBackground;
    final last = _heldLast;
    if (!enabled || count == 0 || last == null || !_inFront()) return false;
    if (!_allow('held', _clock())) return false;
    heldInBackground = 0;
    heldSince = null;
    _heldLast = null;
    unawaited(
      send(
        sentryNetHeldMessage(count),
        last.method,
        last.route,
        null,
      ).catchError((Object _) {}),
    );
    return true;
  }
}
