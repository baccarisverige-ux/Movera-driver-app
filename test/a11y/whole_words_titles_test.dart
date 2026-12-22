// Job 39: at 320 wide with text 3.12, titles broke inside a word
// ("Connectio / n lost"). Dialog titles (24 px) have about 192 px there, so
// a word of 6 letters no longer fits. From 1.6 a title's own text size goes
// down just so far that its longest word fits; 1.0 to 1.5 stay as today.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';

/// Every word that a line break cuts in two, in all text on screen.
List<String> brokenWords(WidgetTester tester, {Finder? within}) {
  final broken = <String>[];
  final letter = RegExp(r'[\p{L}\p{N}]', unicode: true);
  final texts = within == null
      ? find.byType(RichText)
      : find.descendant(of: within, matching: find.byType(RichText));
  for (final element in texts.evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText();
    for (var i = 1; i < text.length; i++) {
      if (!letter.hasMatch(text[i - 1]) || !letter.hasMatch(text[i])) continue;
      final a = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: i - 1, extentOffset: i),
      );
      final b = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
      );
      if (a.isEmpty || b.isEmpty) continue;
      if ((b.first.top - a.first.top).abs() > 1) {
        broken.add('${text.substring(0, i)} / ${text.substring(i)}');
      }
    }
  }
  return broken;
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/var/tmp/fl/flutter';
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold']) {
    final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    if (file.existsSync()) {
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
  }
  await loader.load();
}

/// The dialog titles of the driver app (every AlertDialog title).
List<String> _titles(String lang) {
  final t = lookupAppLocalizations(Locale(lang));
  return [
    t.nextTripPopupTitle,
    t.acctLeaveSignUpQ,
    t.goOfflineQuestion,
    t.outsideAreaTitle,
    t.unresolvedTrip,
    t.savedTripCannotBeRead,
    t.pushAskTitle,
    t.schedKeepTitle,
    t.hearing,
  ];
}

Future<void> _openConfirm(
  WidgetTester tester, {
  required String lang,
  required double scale,
  required String title,
}) async {
  // Only the width counts here; the height at 3.12 (long French dialogs are
  // taller than 568) is part of the large-text walk, job 35.
  tester.view.physicalSize = const Size(320, 1400);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.light(useMaterial3: true).copyWith(
        textTheme: ThemeData.light().textTheme.apply(fontFamily: 'Roboto'),
      ),
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showMoveraConfirm(
              context,
              title: title,
              body: 'x',
              cancel: 'x',
              confirm: 'x',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_fonts);
  tearDown(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  for (final lang in ['sv', 'fr', 'en']) {
    testWidgets('$lang: at 320 wide and text 3.12 no dialog title breaks '
        'inside a word', (tester) async {
      final found = <String>[];
      for (final title in _titles(lang)) {
        await _openConfirm(tester, lang: lang, scale: 3.12, title: title);
        found.addAll(brokenWords(tester, within: find.byType(AlertDialog)));
      }
      expect(found, isEmpty);
    });
  }

  testWidgets('1.0 to 1.5 stay exactly as today', (tester) async {
    for (final scale in [1.0, 1.3, 1.5]) {
      await _openConfirm(
        tester,
        lang: 'sv',
        scale: scale,
        title: lookupAppLocalizations(const Locale('sv')).outsideAreaTitle,
      );
      final title = tester.widget<RichText>(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(RichText),
            )
            .first,
      );
      expect(title.textScaler, TextScaler.linear(scale));
    }
  });

  test('every AlertDialog title in the app keeps its words whole', () {
    final plain = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('AlertDialog(')) continue;
        for (var j = i + 1; j < lines.length && j < i + 8; j++) {
          if (RegExp(r'^\s*title: (const )?Text\(').hasMatch(lines[j])) {
            plain.add('${file.path}:${j + 1}');
          }
        }
      }
    }
    expect(plain, isEmpty, reason: 'use WholeWordsText for a dialog title');
  });

  test('profile titles exist (ptr)', () => expect(ptr.logOutQ, isNotEmpty));
}
