import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/admin/pickup_pay_config.dart';
import 'package:movera/core/admin/trip_rules_admin_config.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/claim_lock.dart';
import 'package:movera/core/dispatch/destination_mode_session.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/events/driver_events.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/ride/waiting_rules.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driving_time_clock.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import 'harness/iphone_interceptor.dart';

/// Widget tests run without GPS hardware, network routing or an activated
/// demo account. These are explicit test policies, not binding detection.
const testRuntimeConfig = DriverRuntimeConfig(
  simulatedArrival: true,
  externalRouting: false,
  skipAccountActivation: true,
  liveMapTicker: false,
  reservationPopup: false,
  islandHint: false,
  radarSound: false,
);

/// The scheduled-ride day follows the test's fake time: widget tests move
/// it with `pump`. Outside a widget test it stands still at the time the
/// fake clock starts from, so plain tests get the same day every run.
DateTime _testNow() {
  try {
    final binding = WidgetsBinding.instance;
    if (binding is AutomatedTestWidgetsFlutterBinding && binding.inTest) {
      return binding.clock.now();
    }
  } catch (_) {
    // No binding yet: a plain test.
  }
  return DateTime.utc(2015);
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  DriverRuntimeConfig.current = testRuntimeConfig;
  ScheduledClock.realNow = _testNow;
  // The app runs on the real clock and books its demo reservations from
  // now. Tests run the fast test day instead: 07:00 at the first reading,
  // 30 times faster, with the rides at 07:40, 08:05 and 09:30.
  ScheduledClock.instance = ScheduledClock.fastDay();
  DemoReservations.plan = DemoReservationPlan.testDay;
  // Every test starts the demo day again (07:00 at its first reading),
  // with cash rides on, no missed Exclusive offers and the zone's waiting
  // terms. The account is quiet: no driving time yet, no documents that
  // run out, no notifications, every allowed category on and the app's
  // own texts.
  setUp(() {
    // The iPhone's own wrapper, so that its sizes are what is tested.
    PointerInterceptorPlatform.instance = IPhonePointerInterceptor();
    IPhoneSizes.clear();
    // Job 3 / L12: each test starts in the home zone's currency (a config
    // applied by an earlier test never leaks into the next one).
    Money.zoneCurrency = 'SEK';
    ScheduledClock.instance.reset();
    DriverOfferPreferences.reset();
    ClaimLock.set(false);
    WaitingTerms.active = WaitingRules.current.base;
    DrivingTimeClock.instance.reset();
    DriverRemindersStore.instance.clear();
    OnboardingSettingsStore.instance.clear();
    DriverNotificationFeed.instance
      ..load(const <DriverNotice>[])
      ..arrivals = const [];
    DriverCategoryChoice.reset();
    DriverAppTexts.reset();
    // English, no zone and no saved language (Round 4).
    DriverLanguage.resetForTest();
    PickupPayConfig.current = const PickupPayConfig();
    DestinationModeRules.current = const DestinationModeRules();
    NextTripRules.current = const NextTripRules();
    DestinationModeSession.instance = DestinationModeSession();
    // G4-F6: no admin events left over from another test.
    DriverEvents.instance.clear();
    // No "You're offline" card left over from the test before.
    DriverSetOfflineNotice.instance.clear();
  });
  tearDown(() {
    final smaller = IPhoneSizes.smaller.toSet().toList();
    IPhoneSizes.clear();
    expect(smaller, isEmpty, reason: 'smaller on the iPhone than on Android');
  });
  await testMain();
}
