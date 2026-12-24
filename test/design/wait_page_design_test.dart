import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/waiting_rules.dart';
import 'package:movera/presentation/driver/accept ride/waiting_time_sheet.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../harness/iphone_interceptor.dart';
import 'design_pages_harness.dart';

/// The pickup wait page in the new design's blue (approved pictures wwait9
/// and wwait9b), on the iPhone's wrapper, in en, sv and fr, 320 wide and
/// with large text: whole, nothing cut, Close in sight.
const _terms = WaitingTerms(
  freeMinutes: 5,
  perMinute: Money(minorUnits: 1226, currency: 'SEK'),
  noShowAfterMinutes: 5,
  noShowFee: Money(minorUnits: 6500, currency: 'SEK'),
  driverShareNoShowPercent: 80,
);

void main() {
  setUpAll(() async {
    await loadDesignFonts();
    // The page draws in the app's default family: Inter in its place.
    final roboto = FontLoader('Roboto');
    for (final w in ['400', '500', '600']) {
      roboto.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await roboto.load();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    expect(
      PointerInterceptorPlatform.instance,
      isA<IPhonePointerInterceptor>(),
    );
  });

  for (final (name, seconds) in const [('wwait9', 265), ('wwait9b', 370)]) {
    for (final language in ['en', 'sv', 'fr']) {
      testWidgets('$name, $language', (t) async {
        await DriverLanguage.choose(language);
        final nav = GlobalKey<NavigatorState>();
        final key = await pumpDesignPage(
          t,
          Navigator(
            key: nav,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: SizedBox.expand()),
            ),
          ),
        );
        showWaitingTimeSheet(
          nav.currentContext!,
          readSeconds: () => seconds,
          terms: _terms,
          noShowDriverShare: const Money(minorUnits: 5200, currency: 'SEK'),
          onNoShow: () {},
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        final sheet = t.getRect(
          find.byKey(const ValueKey('waiting-time-sheet')),
        );
        expect(sheet.bottom, 852);
        expect(t.getRect(find.text(tr.close).last).bottom, lessThan(852));
        if (seconds >= 360) {
          expect(find.text(tr.riderDidnTShow), findsOneWidget);
        }
        expect(IPhoneSizes.smaller, isEmpty);
        expect(t.takeException(), isNull);
        await designShot(t, key, '$name-built-$language');
      });
    }
  }

  for (final (size, text) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(390, 844), 3.12),
  ]) {
    for (final language in ['en', 'sv', 'fr']) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()} text $text '
          '$language: Close and "Rider didn\'t show" in sight', (t) async {
        await DriverLanguage.choose(language);
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final nav = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(
            navigatorKey: nav,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(text)),
              child: child!,
            ),
            home: const Scaffold(body: SizedBox.expand()),
          ),
        );
        showWaitingTimeSheet(
          nav.currentContext!,
          readSeconds: () => 370,
          terms: _terms,
          onNoShow: () {},
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        for (final word in [tr.close, tr.riderDidnTShow]) {
          final r = t.getRect(find.text(word).last);
          expect(r.bottom, lessThanOrEqualTo(size.height), reason: word);
          expect(r.top, greaterThanOrEqualTo(0), reason: word);
        }
        expect(t.takeException(), isNull);
      });
    }
  }
}
