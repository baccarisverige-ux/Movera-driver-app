import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:movera/core/logging/crash_reports.dart';
import 'package:movera/core/logging/sentry_extras.dart';
import 'package:movera/core/logging/sentry_start.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:movera/core/platform/periodic_on_screen.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// v0.18.196 (`contract.json#sentry`; owner 2026-12-02): starts Sentry (EU)
/// next to the crash catcher, only with the SENTRY_DSN define and the
/// server answering on. Sentry gets the internal id and the tag role=driver
/// only, on the scope too (native crashes); the id is read again at send
/// time, on every return to the front and every minute (sign-in, sign-out,
/// account switch). On return to the front and every minute the switch is
/// read again: off closes Sentry at once.
Future<void> startDriverSentry(CrashReportSink reports) async {
  final version = [reports.appVersion ?? 'dev', ?reports.build].join('+');
  if (sentryDsn.isEmpty) return;
  Future<String?> userId() async =>
      tokenSubject(await reports.accessToken?.call());
  // v0.18.201 (contract.json#sentryTest): one test event per new testId and,
  // only while the switch says netErrors, rate-limited handled network errors
  // (fixed text + one route-template breadcrumb; no ids, query or bodies).
  final tests = SentryTestSender(
    (message) => Sentry.captureMessage(message, level: SentryLevel.info),
  );
  final netErrors = SentryNetErrorReporter(
    // D-B: no-answer failures in the background are counted, not sent.
    inFront: appOnScreen,
    send: (msg, method, route, code) async {
      await Sentry.addBreadcrumb(
        Breadcrumb.http(
          url: Uri.parse(route),
          method: method,
          statusCode: code,
        ),
      );
      await Sentry.captureMessage(msg, level: SentryLevel.warning);
    },
  );
  TraceLog.instance.netErrorHook = netErrors.report;
  // D-B: back on screen, the failures held in the background become one
  // summary (Sentry, by bucket) and one bug-log line with the exact count.
  AppLifecycleListener(onResume: () => flushHeldNetErrors(netErrors));
  late final SentryStarter starter;
  starter = SentryStarter(
    dsn: sentryDsn,
    readSwitch: reports.readSentrySwitch,
    readAnswer: reports.readSentrySwitchAnswer,
    onAnswer: (answer) async {
      netErrors.enabled = starter.started && answer.netErrors;
      if (starter.started) await tests.maybeSend(answer.testId);
    },
    init: () async {
      await SentryFlutter.init(
        (o) => configureSentryOptions(
          o,
          dsn: sentryDsn,
          release: 'movera-driver@$version',
          role: 'driver',
          userId: userId,
        ),
      );
      await applySentryIdentity(await userId(), 'driver');
    },
    close: Sentry.close,
  );
  await starter.check();
  // Every minute: the switch again (off closes at once) and the signed-in id.
  // Hidden, no reads (battery and data): the switch is read on resume.
  periodicOnScreen(const Duration(minutes: 1), () async {
    await starter.check();
    if (starter.started) await applySentryIdentity(await userId(), 'driver');
  });
  WidgetsBinding.instance.addObserver(
    _SentryResume(() async {
      await starter.check();
      if (starter.started) await applySentryIdentity(await userId(), 'driver');
    }),
  );
}

class _SentryResume with WidgetsBindingObserver {
  _SentryResume(this.onResume);
  final Future<void> Function() onResume;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(onResume().catchError((Object _) {}));
    }
  }
}

/// D-B: the held count and its age go to the bug log (allow-listed fields
/// result, count, ms), then the Sentry summary is tried. True when sent.
bool flushHeldNetErrors(
  SentryNetErrorReporter netErrors, {
  DateTime Function()? now,
  TraceLog? trace,
}) {
  final count = netErrors.heldInBackground;
  if (count == 0) return false;
  final since = netErrors.heldSince;
  final sent = netErrors.flushHeld();
  if (sent) {
    (trace ?? TraceLog.instance).record('net', 'error', {
      'result': 'held_background',
      'count': count,
      if (since != null)
        'ms': (now ?? DateTime.now)().difference(since).inMilliseconds,
    });
  }
  return sent;
}
