// Row L-DRIVER-SMALL-CUTS: words that lost their end, or broke inside, on a
// small phone at NORMAL text size (and the date hint at large text). en, sv
// and fr, 320x568 and 390x844. The rows of the Home sheet are in
// test/widget/home_suite/home_sheet_small_cuts_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/account/driver_details_screen.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import 'large_text_live_pages.dart';
import 'large_text_pages.dart';
import 'large_text_sweep.dart';

const _normal = [1.0, 1.5];

/// Every month's first week: the long month names too.
Widget _payout(int month) => PayoutWeekScreen(
  index: 1,
  weeks: [
    for (final day in const [7, 0, -7])
      DriverPayout(
        amount: const Money(minorUnits: 123400, currency: 'SEK'),
        paid: true,
        periodStart: DateTime(2026, month, day),
        periodEnd: DateTime(2026, month, day + 7),
        tripCount: 12,
      ),
  ],
);

/// (page, text sizes, what the cut must name).
final _pages = <String, (Widget Function(), List<double>, String)>{
  'Acceptance rate, the fold-out titles': (
    demoPages['AcceptanceRate']!,
    const [1.0, 1.5, 2.0, 3.12],
    'expantion_tile.dart',
  ),
  'Cancellation rate, the fold-out titles': (
    demoPages['CancelationRate']!,
    const [1.0, 1.5, 2.0, 3.12],
    'expantion_tile.dart',
  ),
  // Their Swedish titles broke inside a word at 1.5 on 320.
  for (final page in const [
    'Analytics',
    'CancelationRate',
    'Promotions',
    'DrivingLogs',
  ])
    '$page, no word broken': (demoPages[page]!, _normal, 'split '),
  for (var month = 1; month <= 12; month++)
    'the payout week, month $month': (
      () => _payout(month),
      _normal,
      'payout_week.dart',
    ),
  'the date hint': (
    () => DriverDetailsScreen(
      account: liveSession(),
      onDone: (_) {},
      phone: '+46701234567',
      clock: () => DateTime(2026, 12),
    ),
    const [1.0, 1.5, 1.6, 2.0, 3.12],
    'YYYY-MM-DD',
  ),
};

void main() {
  setUpAll(() async {
    await loadRealFonts();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final MapEntry(key: name, value: (page, texts, what))
      in _pages.entries) {
    for (final size in const [Size(320, 568), Size(390, 844)]) {
      testWidgets('$name, ${size.width.toInt()} wide: whole', (t) async {
        final found = <String>{};
        for (final text in texts) {
          for (final language in const ['en', 'sv', 'fr']) {
            for (final cut in await walk(
              t,
              page,
              language: language,
              size: size,
              text: text,
            )) {
              if (cut.startsWith('stripes') || cut.contains(what)) {
                found.add('$text $language $cut');
              }
            }
          }
        }
        expect(found, isEmpty);
      });
    }
  }
}
