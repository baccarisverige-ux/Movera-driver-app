// Job 35: the walk itself; prints one line per page, size, language and
// text size with every real cut. A measuring tool, not a check: it runs
// only when asked (about a minute):
//   flutter test test/large_text_walk/large_text_walk_test.dart \
//     --dart-define=WALK=true [--dart-define=PAGE=Wallet]
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'large_text_live_pages.dart';
import 'large_text_pages.dart';
import 'large_text_sweep.dart';
import '../../integration_test/headless_map_platform.dart';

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

  const only = String.fromEnvironment('PAGE');
  if (!const bool.fromEnvironment('WALK')) return;
  for (final entry in {...demoPages, ...livePages}.entries) {
    if (only.isNotEmpty && entry.key != only) continue;
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      for (final text in const [1.0, 1.5, 1.6, 2.0, 3.12]) {
        testWidgets('${entry.key} ${size.width.toInt()}x'
            '${size.height.toInt()} $text', (t) async {
          for (final language in const ['sv', 'fr', 'en']) {
            final cuts = await walk(
              t,
              entry.value,
              language: language,
              size: size,
              text: text,
            );
            for (final c in cuts) {
              // ignore: avoid_print
              print(
                'CUT\t${entry.key}\t${size.width.toInt()}x'
                '${size.height.toInt()}\t$text\t$language\t$c',
              );
            }
          }
        });
      }
    }
  }
}
