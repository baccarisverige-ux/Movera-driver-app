// L-SOS-DIALOG-SCROLL-REST (3A's follow-up of L-SOS-DIALOG-SCROLL): Home's
// dialogs at 320x568, text 3.12, sv / fr / en: the message is never cut and
// every button is on the screen and can be tapped. Go offline already
// scrolls (job 35); "saved trip cannot be read" (moved out of home.dart)
// did not.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/home/components/radar_hold_off.dart';
import 'package:movera/presentation/driver/home/components/trip_problem_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../large_text_walk/large_text_sweep.dart';

final _dialogs = <String, void Function(BuildContext)>{
  'saved trip cannot be read': (c) => askCloseUnreadableTrip(c),
  'go offline': (c) => showGoOfflineConfirm(c),
};

void main() {
  setUpAll(loadRealFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final MapEntry(key: name, value: open) in _dialogs.entries) {
    for (final language in const ['sv', 'fr', 'en']) {
      testWidgets('$name, 320x568, text 3.12, $language: whole message, '
          'every button on the screen and tappable', (t) async {
        // tr follows DriverAppTexts, not MaterialApp's locale.
        DriverAppTexts.language = language;
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(fontFamily: 'Roboto'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(3.12)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    key: const ValueKey('open'),
                    onPressed: () => open(context),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.byKey(const ValueKey('open')));
        await t.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        expect(dialog, findsOneWidget);
        // Every text of the dialog: as high as its words need.
        for (final element
            in find
                .descendant(of: dialog, matching: find.byType(RichText))
                .evaluate()) {
          final p = element.renderObject! as RenderParagraph;
          expect(
            p.size.height + 0.5,
            greaterThanOrEqualTo(p.getMaxIntrinsicHeight(p.size.width)),
            reason: 'cut: ${p.text.toPlainText()}',
          );
        }
        final buttons = find.descendant(
          of: dialog,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        expect(buttons, findsNWidgets(2));
        for (final button in buttons.evaluate()) {
          final finder = find.byWidget(button.widget);
          final rect = t.getRect(finder);
          expect(rect.top >= 0 && rect.bottom <= 568, isTrue, reason: '$rect');
          // Tappable: the hit at its centre lands on the button itself.
          final hits = t.hitTestOnBinding(rect.center);
          expect(
            hits.path.any((e) => e.target == t.renderObject(finder)),
            isTrue,
            reason: 'not tappable at ${rect.center}',
          );
        }
      });
    }
  }
}
