// Job 35: the driver pages walked at large text. The demo build's pages
// (no server needed); the live-only pages are in the second list.
import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/analytics/acceptance%20rate/acceptance_rate.dart';
import 'package:movera/presentation/driver/analytics/analytics.dart';
import 'package:movera/presentation/driver/analytics/cancelation%20rate/cancelation_rate.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/documents/documents.dart';
import 'package:movera/presentation/driver/driving%20logs/driving_logs.dart';
import 'package:movera/presentation/driver/earning%20stats/earning_stats.dart';
import 'package:movera/presentation/driver/my%20bank/add%20new%20account/add_new_account.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/pin%20verification/pin_verification.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/promotions/promotions.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/presentation/driver/support/support_inbox.dart';
import 'package:movera/presentation/driver/vehicles/vehicles.dart';

final demoPages = <String, Widget Function()>{
  'SideMenu': () => const Scaffold(body: DriverSideMenu(isOnline: true)),
  'Profile': () => const DriverProfile(),
  'Wallet': () => const WalletScreen(),
  'RideHistory': () => DriverRideHistory(loadHistory: () async => const []),
  'EarningStats': () => const EarningStatsScreen(),
  'Analytics': () => const Analytics(),
  'AcceptanceRate': () => const AcceptanceRate(),
  'CancelationRate': () => const CancelationRate(),
  'MyBank': () => const MyBank(),
  'AddNewAccount': () => const AddNewAccount(),
  'Promotions': () => const Promotions(),
  'DrivingLogs': () => const DrivingLogs(),
  'Preferences': () => const Preferences(),
  'Settings': () => const Settings(),
  'Accessibility': () => const Accessibility(),
  'SoundAndVoice': () => const SoundAndVoice(),
  'EmergencyContacts': () => const EmergencyContactsScreen(),
  'PinVerification': () => const PinVerification(),
  'Notifications': () => ServerNotificationsScreen(source: DemoNoticeSource()),
  'Documents': () => const DriverDocuments(),
  'Vehicles': () => const DriverVehicles(),
  'SupportInbox': () => const SupportInboxScreen(),
  'ScheduledRides': () => const ScheduledRidesScreen(),
  'SignIn': () => const DriverSignIn(),
};
