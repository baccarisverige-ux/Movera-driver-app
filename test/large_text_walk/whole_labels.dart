// Row L-BUTTON-HEIGHT-54, the buttons that only another test's setup opens:
// that test opens the page, then this looks at its button on both phones,
// at text 1.0, 2.0 and 3.12, in en, sv and fr.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';

import 'large_text_sweep.dart';

/// No label of [button] is cut, loses words or breaks inside a word, and
/// nothing on the page overflows.
Future<void> expectWholeLabels(
  WidgetTester t,
  Finder button, {
  List<double> texts = const [1.0, 2.0, 3.12],
}) async {
  await t.runAsync(loadRealFonts);
  final language = DriverAppTexts.language;
  final found = <String>[];
  final previous = FlutterError.onError;
  var at = '';
  FlutterError.onError = (details) {
    final message = details.exceptionAsString();
    if (!message.contains('overflowed')) return previous?.call(details);
    found.add('$at ${message.split('\n').first}');
  };
  for (final size in const [Size(320, 568), Size(390, 844)]) {
    for (final text in texts) {
      for (final code in const ['en', 'sv', 'fr']) {
        at = '${size.width.toInt()} $text $code';
        DriverAppTexts.language = code;
        await t.binding.setSurfaceSize(null);
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = text;
        // The open page in the other language, as the app root redraws it.
        t.binding.buildOwner!.reassemble(t.binding.rootElement!);
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(button, findsWidgets, reason: at);
        final labels = {
          for (final e
              in find
                  .descendant(of: button, matching: find.byType(RichText))
                  .evaluate())
            (e.widget as RichText).text.toPlainText(),
        };
        for (final cut in cutsNow(t)) {
          if (labels.contains(cut.text)) found.add('$at $cut');
        }
      }
    }
  }
  FlutterError.onError = previous;
  t.platformDispatcher.clearTextScaleFactorTestValue();
  t.view.reset();
  DriverAppTexts.language = language;
  expect(found, isEmpty);
}
