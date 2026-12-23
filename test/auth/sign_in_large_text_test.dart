// Row L-SIGNIN-LARGE-OVERFLOW: both sign-in steps at large text, in en, sv
// and fr, on 320x568 and 390x844. Nothing may overflow, be cut, lose words
// or break inside a word, the logo stays one mark above the word "Driver",
// and the number the driver types is never cut.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/auth/otp_challenge.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/auth/phone_verify.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/auth/widgets/movera_wordmark.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../large_text_walk/large_text_sweep.dart';

final _pages = <String, Widget Function()>{
  'phone': () => const DriverSignIn(),
  'code': () => DriverPhoneVerification(
    challenge: OtpChallenge(
      sessionId: 's1',
      phone: '+46701234567',
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      retryAfter: const Duration(seconds: 45),
      codeLength: 6,
    ),
  ),
};

void main() {
  setUpAll(loadRealFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final size in const [Size(320, 568), Size(390, 844)]) {
    final screen = '${size.width.toInt()}x${size.height.toInt()}';
    for (final text in const [1.0, 2.0, 3.12]) {
      for (final page in _pages.entries) {
        testWidgets('${page.key} step, $screen, text $text: every word whole', (
          t,
        ) async {
          final found = <String>[];
          for (final language in const ['en', 'sv', 'fr']) {
            for (final cut in await walk(
              t,
              page.value,
              language: language,
              size: size,
              text: text,
            )) {
              found.add('$language $cut');
            }
          }
          expect(found, isEmpty);
        });
      }

      testWidgets('phone step, $screen, text $text: the logo is one mark '
          'above the word Driver', (t) async {
        for (final language in const ['en', 'sv', 'fr']) {
          await _open(t, language, size, text);
          final logo = t.getRect(find.byType(MoveraWordmark));
          for (final part
              in find
                  .descendant(
                    of: find.byType(MoveraWordmark),
                    matching: find.byType(RichText),
                  )
                  .evaluate()) {
            final box = part.renderObject! as RenderBox;
            final rect = box.localToGlobal(Offset.zero) & box.size;
            expect(rect.right, lessThanOrEqualTo(logo.right + 1));
            expect(rect.bottom, lessThanOrEqualTo(logo.bottom + 1));
          }
          final word = t.getRect(
            find.byKey(const ValueKey('auth-driver-word')),
          );
          expect(word.top, greaterThanOrEqualTo(logo.bottom));
        }
      });

      testWidgets('phone step, $screen, text $text: a typed number is whole', (
        t,
      ) async {
        await _open(t, 'sv', size, text);
        final field = find.byKey(const ValueKey('auth-phone-field'));
        await t.enterText(field, '70 123 45 67');
        await t.pump();
        final line = t
            .state<EditableTextState>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            )
            .renderEditable;
        expect(
          line.size.height,
          greaterThanOrEqualTo(line.preferredLineHeight),
        );
        expect(line.maxScrollExtent, 0, reason: 'all digits are in view');
      });
    }
  }
}

Future<void> _open(
  WidgetTester t,
  String language,
  Size size,
  double text,
) async {
  DriverAppTexts.language = language;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  // The overflow itself is the other test's; here only the places count.
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!details.exceptionAsString().contains('overflowed')) {
      previous?.call(details);
    }
  };
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: const DriverSignIn(),
    ),
  );
  await t.pump(const Duration(seconds: 6));
  await t.pump(const Duration(seconds: 1));
  FlutterError.onError = previous;
}
