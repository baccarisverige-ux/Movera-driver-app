// Job 35 (owner 2026-12-22): the repairs start at text 1.6; at 1.0 and 1.5
// every page stays EXACTLY as before. The places of every text on every
// walked page (each swipe), in sv, fr and en, on 320x568 and 390x844, were
// recorded on driver 16a5b951 (before the repairs) as one checksum each;
// they must not change. Record again only on purpose:
//   flutter test test/large_text_walk/same_below_1_6_test.dart \
//     --dart-define=RECORD=true
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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

const _file = 'test/large_text_walk/places_1_0_and_1_5.json';
const _record = bool.fromEnvironment('RECORD');

void main() {
  final recorded = <String, String>{};
  final before = _record
      ? <String, dynamic>{}
      : jsonDecode(File(_file).readAsStringSync()) as Map<String, dynamic>;

  setUpAll(() async {
    await loadRealFonts();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    DriverAppTexts.language = 'en';
    ScheduledRideStore.reset();
  });
  tearDownAll(() {
    if (!_record) return;
    final sorted = Map.fromEntries(
      recorded.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
    File(_file).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(sorted)}\n',
    );
  });

  for (final entry in {...demoPages, ...livePages}.entries) {
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      for (final text in const [1.0, 1.5]) {
        final name =
            '${entry.key} ${size.width.toInt()}x${size.height.toInt()} $text';
        testWidgets('$name: every text where it was', (t) async {
          for (final language in const ['sv', 'fr', 'en']) {
            final places = <String>[];
            await walk(
              t,
              entry.value,
              language: language,
              size: size,
              text: text,
              places: places,
            );
            final key = '$name $language';
            final sum = sha1.convert(utf8.encode(places.join('\n'))).toString();
            if (_record) {
              recorded[key] = sum;
            } else {
              expect(sum, before[key], reason: key);
            }
          }
        });
      }
    }
  }
}
