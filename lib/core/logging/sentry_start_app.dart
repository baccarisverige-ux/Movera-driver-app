import 'package:movera/core/logging/crash_reports.dart';
import 'package:movera/core/logging/sentry_start.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v0.18.196 (`contract.json#sentry`; owner 2026-12-02): starts Sentry (EU)
/// next to the crash catcher, only with the SENTRY_DSN define and the
/// server switch on. Sentry gets the driver's internal id and the tag
/// role=driver only.
Future<void> startDriverSentry(CrashReportSink reports) async {
  if (sentryDsn.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  const key = 'movera.sentry.on';
  final version = [reports.appVersion ?? 'dev', ?reports.build].join('+');
  final starter = SentryStarter(
    dsn: sentryDsn,
    readSwitch: reports.readSentrySwitch,
    readCached: () async => prefs.getBool(key),
    writeCached: (on) => prefs.setBool(key, on),
    init: () => SentryFlutter.init(
      (o) => configureSentryOptions(
        o,
        dsn: sentryDsn,
        release: 'movera-driver@$version',
        role: 'driver',
      ),
    ),
    close: Sentry.close,
  );
  await starter.start();
  if (!starter.started) return;
  final id = tokenSubject(await reports.accessToken?.call());
  if (id != null) await Sentry.configureScope((s) => s.setUser(SentryUser(id: id)));
}
