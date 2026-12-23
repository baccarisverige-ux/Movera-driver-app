// The rest of L-DETAILS-LABEL-BREAKS: at large text no word on any walked
// page breaks inside ("kommand/e"). Every page of the walk, en, sv and fr,
// 320x568 and 390x844, text 1.6, 2.0 and 3.12. The sheets of a trip are in
// large_text_buttons_test.dart.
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

  for (final page in {...demoPages, ...livePages}.entries) {
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      testWidgets('${page.key} ${size.width.toInt()}x${size.height.toInt()}: '
          'no word is broken', (t) async {
        final found = <String>{};
        for (final text in const [1.6, 2.0, 3.12]) {
          for (final language in const ['en', 'sv', 'fr']) {
            for (final cut in await walk(
              t,
              page.value,
              language: language,
              size: size,
              text: text,
            )) {
              if (cut.startsWith('split ')) found.add('$text $language $cut');
            }
          }
        }
        expect(found, isEmpty);
      });
    }
  }
}
