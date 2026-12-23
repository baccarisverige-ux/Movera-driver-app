// Rest of L-BUTTON-HEIGHT-54 and L-SIGNIN-LARGE-OVERFLOW: small boxes of
// the driver app that still cut or overflowed at large text. en, sv, fr on
// 320x568 and 390x844, text 1.0, 2.0 and 3.12.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/presentation/driver/accept%20ride/pickup_pin_sheet.dart';
import 'package:movera/presentation/driver/account/driver_details_screen.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_language_button.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import 'large_text_live_pages.dart';
import 'large_text_pages.dart';
import 'large_text_sweep.dart';

Widget _pin(PickupPinResult? first) => Scaffold(
  body: SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: PickupPinField(
      submit: (_) async => const PickupPinOutcome.ok(),
      onDone: () {},
      first: first == null
          ? null
          : PickupPinOutcome(
              first,
              attemptsLeft: 3,
              lockedFor: const Duration(minutes: 5),
            ),
    ),
  ),
);

/// (page, the words or the file whose texts must be whole; null: nothing
/// overflows). At text 1.0 only a cut counts: nothing changes there.
final _pages = <String, (Widget Function(), String?)>{
  'a fleet\'s cars': (livePages['MyFleet']!, null),
  'earnings and history': (demoPages['RideHistory']!, null),
  'the rider\'s code': (() => _pin(null), 'pickup_pin_sheet.dart'),
  for (final result in const [
    PickupPinResult.wrong,
    PickupPinResult.locked,
    PickupPinResult.blocked,
    PickupPinResult.notNow,
    PickupPinResult.failed,
  ])
    'the rider\'s code, ${result.name}': (
      () => _pin(result),
      'pickup_pin_sheet.dart',
    ),
  'a payout week': (
    () => PayoutWeekScreen(
      index: 0,
      weeks: [
        for (final day in const [30, 23])
          DriverPayout(
            amount: const Money(minorUnits: 123400, currency: 'SEK'),
            paid: true,
            periodStart: DateTime(2026, 11, day),
            periodEnd: DateTime(2026, 11, day + 7),
            tripCount: 12,
          ),
      ],
    ),
    'payout_week.dart',
  ),
  'the confirmed phone': (
    () => DriverDetailsScreen(
      account: liveSession(),
      onDone: (_) {},
      phone: '+46701234567',
      clock: () => DateTime(2026, 12, 1),
    ),
    '+46 70 123 45 67',
  ),
};

void main() {
  setUpAll(() async {
    await loadRealFonts();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    for (final text in const [1.0, 2.0, 3.12]) {
      final at = '${size.width.toInt()}x${size.height.toInt()} text $text';
      for (final MapEntry(key: name, value: (page, file)) in _pages.entries) {
        testWidgets('$name, $at', (t) async {
          final found = <String>[];
          for (final language in const ['en', 'sv', 'fr']) {
            for (final cut in await walk(
              t,
              page,
              language: language,
              size: size,
              text: text,
            )) {
              final lost =
                  cut.startsWith('cut ') ||
                  (text > 1 && cut.startsWith('dots '));
              if (cut.startsWith('stripes') ||
                  (file != null && lost && cut.contains(file))) {
                found.add('$language $cut');
              }
            }
          }
          expect(found, isEmpty);
        });
      }

      testWidgets('sign-in: air between "1 / 3" and the globe, $at', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(text)),
              child: child!,
            ),
            home: const DriverSignIn(),
          ),
        );
        await t.pump(const Duration(seconds: 7));
        final globe = find
            .descendant(
              of: find.byType(AuthLanguageButton),
              matching: find.byType(CustomPaint),
            )
            .last;
        expect(
          t.getRect(globe).left - t.getRect(find.text('1 / 3')).right,
          greaterThanOrEqualTo(4),
        );
      });
    }
  }
}
