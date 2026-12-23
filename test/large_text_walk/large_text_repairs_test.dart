// Job 35 (owner 2026-12-22): the texts the walk found really cut from
// text 1.6 on the pages a driver uses, on 320x568 and 390x844, text 1.6,
// 2.0 and 3.12, sv, fr and en. None of them may be cut any more:
//   cut    a fixed height lower than its words (row L-BUTTON-HEIGHT-54),
//   split  a word broken inside (row L-DETAILS-LABEL-BREAKS),
// each named by the file that draws it and the words.
// At 1.0 and 1.5 nothing changes: same_below_1_6_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import 'large_text_live_pages.dart';
import 'large_text_pages.dart';
import 'large_text_sweep.dart';

/// (page, kind, file that draws the text).
const _targets = <(String, String, String)>[
  // Fixed heights (L-BUTTON-HEIGHT-54).
  ('MyFleet', 'cut', 'account/account_style.dart'),
  ('MyFleetNoFleet', 'cut', 'account/account_style.dart'),
  ('JoinFleet', 'cut', 'account/account_style.dart'),
  ('Wallet', 'cut', 'my wallet/wallet.dart'),
  ('Vehicles', 'cut', 'vehicles/vehicles.dart'),
  ('SignIn', 'cut', 'auth/widgets/auth_controls.dart'),
  ('AddCar', 'cut', 'account/car_picker.dart'),
  ('RideHistory', 'cut', 'ride history/ride_history.dart'),
  ('TripDetails', 'cut', 'history detail/trip_details_map.dart'),
  ('TripDetails', 'cut', 'history detail/trip_details_page.dart'),
  // H2 (answer 2026-12-23 00:50): the route pill runs off both sides, and
  // a stop row breaks inside a word or loses its end.
  ('TripDetails', 'clipped', 'history detail/trip_details_map.dart'),
  ('TripDetails', 'split', 'history detail/trip_details_page.dart'),
  ('TripDetails', 'dots', 'history detail/trip_details_page.dart'),
  ('SideMenu', 'cut', 'side menu/side_menu.dart'),
  // Words broken inside (L-DETAILS-LABEL-BREAKS and the same on the
  // pages' titles and rows).
  ('TripDetails', 'split', 'history detail/trip_details_summary.dart'),
  ('Wallet', 'split', 'my wallet/wallet.dart'),
  ('RideHistory', 'split', 'ride history/ride_history.dart'),
  ('MyFleet', 'split', 'account/my_fleet_screen.dart'),
  ('Profile', 'split', 'profile/profile.dart'),
  ('LiveDocuments', 'split', 'documents/live_documents_screen.dart'),
  ('ScheduledRides', 'split', 'scheduled rides/scheduled_rides.dart'),
  ('SideMenu', 'split', 'side menu/side_menu.dart'),
  // 3A, owner 2026-12-23 19:25 (item 3, largest text, 320 wide): what the
  // walk still finds on the pages a driver uses, from 1.6 on.
  ('ScheduledRides', 'dots', 'scheduled rides/scheduled_rides_cards.dart'),
  ('ScheduledRides', 'dots', 'widgets/offer_badges.dart'),
  ('SideMenu', 'dots', 'side menu/side_menu.dart'),
  ('Preferences', 'dots', 'preferences/preferences.dart'),
  // Not here, owner question (REPORT 3A): the app bar titles of Settings
  // and Emergency contacts (a bar of fixed height) and the floating
  // "Write to Movera" button of Support (fixed height) would need a taller
  // bar or button, a new look.
];

void main() {
  setUpAll(() async {
    await loadRealFonts();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    DriverAppTexts.language = 'en';
    ScheduledRideStore.reset();
  });

  final pages = {...demoPages, ...livePages};

  // Answer 2026-12-23 00:19: the account buttons (French words cut at 1.5)
  // are repaired from 1.5 too.
  for (final page in const ['MyFleet', 'MyFleetNoFleet', 'JoinFleet']) {
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      testWidgets('$page ${size.width.toInt()}x${size.height.toInt()} text '
          '1.5: account buttons never cut', (t) async {
        final found = <String>[];
        for (final language in const ['sv', 'fr', 'en']) {
          for (final cut in await walk(
            t,
            pages[page]!,
            language: language,
            size: size,
            text: 1.5,
          )) {
            if (cut.startsWith('cut ') &&
                cut.contains('account/account_style.dart:')) {
              found.add('$language $cut');
            }
          }
        }
        expect(found, isEmpty);
      });
    }
  }
  final byPage = <String, List<(String, String)>>{};
  for (final (page, kind, file) in _targets) {
    (byPage[page] ??= []).add((kind, file));
  }
  for (final MapEntry(key: page, value: targets) in byPage.entries) {
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      for (final text in const [1.6, 2.0, 3.12]) {
        testWidgets('$page ${size.width.toInt()}x${size.height.toInt()} '
            'text $text: ${targets.map((t) => '${t.$1} ${t.$2}').join(', ')}'
            ' never', (t) async {
          final found = <String>[];
          for (final language in const ['sv', 'fr', 'en']) {
            final cuts = await walk(
              t,
              pages[page]!,
              language: language,
              size: size,
              text: text,
            );
            for (final cut in cuts) {
              // A cut on this page that no app file made: the check could
              // not look, so it fails (answer 2026-12-23 00:55).
              if (cut.contains(noAppFile)) found.add('$language $cut');
              for (final (kind, file) in targets) {
                if (cut.startsWith('$kind ') && cut.contains('$file:')) {
                  found.add('$language $cut');
                }
              }
            }
          }
          expect(found, isEmpty);
        });
      }
    }
  }
}
