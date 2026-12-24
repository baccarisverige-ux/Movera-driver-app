import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/support/support_inbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../large_text_walk/large_text_sweep.dart';

/// Night jobs 2026-12-24, row 3B (owner: "no button may run off the
/// edge"): the demo Support's "write a local ticket" button stayed one
/// line at large text and ran past both sides of a 320 or 360 wide phone
/// (sv "Skriv ett lokalt ärende", fr "Rédiger une demande locale").
void main() {
  setUpAll(loadRealFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final size in const [Size(320, 568), Size(360, 740)]) {
    for (final text in const [1.0, 2.0, 3.12]) {
      for (final language in const ['sv', 'fr']) {
        final name = '${size.width.toInt()} wide, text $text, $language';
        testWidgets('$name: the button stays on the screen', (t) async {
          DriverAppTexts.language = language;
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(fontFamily: 'Roboto'),
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(text)),
                child: child!,
              ),
              home: ScreenUtilInit(
                designSize: const Size(390, 844),
                builder: (_, _) => const SupportInboxScreen(),
              ),
            ),
          );
          for (var i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          final label = find.text(tr.supportDraftLocalTicket);
          expect(label, findsOneWidget);
          final words = t.getRect(label);
          expect(words.left, greaterThanOrEqualTo(0), reason: name);
          expect(words.right, lessThanOrEqualTo(size.width), reason: name);
          final button = t.getRect(
            find.ancestor(of: label, matching: find.byType(Material)).first,
          );
          expect(button.left, greaterThanOrEqualTo(0), reason: name);
          expect(button.right, lessThanOrEqualTo(size.width), reason: name);
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
