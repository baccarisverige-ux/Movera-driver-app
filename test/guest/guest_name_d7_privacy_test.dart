import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/logging/crash_reports.dart';
import 'package:movera/core/logging/sentry_scrub.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/prefs_active_ride_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '_guest_fixtures.dart';

/// D7 (guest booking, v0.18.205 `guestBooking.privacy`): the guest name is
/// third-party personal data. Never in crash reports or Sentry; stored on
/// the phone only beside riderName and wiped with it at sign-out.
void main() {
  test('crash reports never send a guest name (guestName or guest key)', () {
    final text = CrashReports.scrubText(
      'state {"guestName":"Ali Omar","guest":"Ali Omar","tripId":"t1"}',
    );
    expect(text, isNot(contains('Ali')));
    expect(text, contains('"tripId":"t1"'));
  });

  test('Sentry redacts guestName (risky key "name")', () {
    expect(sentryRiskyKey('guestName'), isTrue);
    expect(sentryRiskyKey('guest_name'), isTrue);
    expect(
      scrubSentryText('{"guestName":"Ali Omar","tripId":"t1"}'),
      isNot(contains('Ali')),
    );
  });

  test('sign-out wipes the guest name with riderName', () async {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    final active = PrefsActiveRideRepository();
    await active.save(
      const PersistedActiveRide(
        tripId: 'trp_active',
        stage: ActiveRideStage.onTrip,
        riderName: 'Maria',
        guestName: 'Ali Omar',
      ),
    );
    await CompletionJournal(
      active: MemoryActiveRideRepository(),
    ).finish(guestWaybill());
    final prefs = await SharedPreferences.getInstance();
    String everything() =>
        jsonEncode({for (final key in prefs.getKeys()) key: prefs.get(key)});
    expect(everything(), contains('Ali Omar'), reason: 'stored before');
    await clearLocalUserData();
    await prefs.reload();
    expect(everything(), isNot(contains('Ali Omar')));
    expect(everything(), isNot(contains('Maria')));
  });
}
