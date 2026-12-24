import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/finish_soon_sheet.dart';
import 'package:movera/widgets/movera_page.dart';

import '../harness/iphone_interceptor.dart';
import '../large_text_walk/large_text_sweep.dart';

/// FINISH SO SOON POP-UP, approved 12:01 UTC 24 Dec (wsoon1.png, soon1.cjs):
/// the Collect cash sheet's parts (white head with the grip and the title,
/// light grey middle with a white card, white foot with two round
/// buttons), today's words and rules.
Future<List<bool?>> _open(WidgetTester tester, {int minutes = 1}) async {
  final answers = <bool?>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => answers.add(
                await showFinishSoonSheet(context, minutesSincePickup: minutes),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return answers;
}

Color _fill(WidgetTester tester, String key) => tester
    .widget<FilledButton>(
      find.descendant(
        of: find.byKey(ValueKey<String>(key)),
        matching: find.byType(FilledButton),
      ),
    )
    .style!
    .backgroundColor!
    .resolve(<WidgetState>{})!;

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('the Collect cash parts: head, grey middle, card, foot', (
    tester,
  ) async {
    await _open(tester);
    final sheet = find.byKey(const ValueKey('short-trip-finish-sheet'));
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.byType(RideQuestionSheet)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.byType(RideQuestionGrip)),
      findsOneWidget,
    );
    // Title alone in the head, in the middle; today's words.
    final title = find.text('Finish so soon?');
    expect(title, findsOneWidget);
    expect(tester.widget<Text>(title).textAlign, TextAlign.center);
    expect(
      find.text(
        'You picked up the rider 1 min ago. Finish only if the trip really '
        'ended.',
      ),
      findsOneWidget,
    );
    // Two round buttons from the same parts: grey Back, blue Finish.
    for (final key in ['finish-soon-back', 'finish-soon-finish']) {
      expect(
        tester.widget(find.byKey(ValueKey<String>(key))),
        isA<RideQuestionPill>(),
        reason: key,
      );
    }
    // The clock: Solar's bold one, blue, in its grey circle.
    final clock = tester.widget<MoveraPageIcon>(
      find.descendant(
        of: find.byKey(const ValueKey('finish-soon-icon')),
        matching: find.byType(MoveraPageIcon),
      ),
    );
    expect(clock.icon, MoveraIcon.clockCircle);
    expect(clock.color, const Color(0xFF058CFF));
    expect(_fill(tester, 'finish-soon-back'), const Color(0xFFEFF0F5));
    expect(_fill(tester, 'finish-soon-finish'), const Color(0xFF058CFF));
    expect(tester.takeException(), isNull);
  });

  testWidgets('today\'s rules: Back answers false, Finish true; 0 min = 1', (
    tester,
  ) async {
    var answers = await _open(tester, minutes: 0);
    expect(find.textContaining('1 min ago'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('finish-soon-back')));
    await tester.pumpAndSettle();
    expect(answers, [false]);
    answers = await _open(tester, minutes: 3);
    await tester.tap(find.byKey(const ValueKey('finish-soon-finish')));
    await tester.pumpAndSettle();
    expect(answers, [true]);
  });

  testWidgets('Swedish and French: today\'s words', (tester) async {
    DriverAppTexts.language = 'sv';
    await _open(tester);
    expect(find.text('Avsluta så snart?'), findsOneWidget);
    expect(find.text('Tillbaka till resan'), findsOneWidget);
    expect(find.text('Avsluta resan'), findsOneWidget);
  });

  group('whole at every size (real letters, iPhone wrapper)', () {
    setUpAll(loadRealFonts);
    for (final size in const [Size(320, 568), Size(402, 874)]) {
      for (final text in const [1.0, 1.5, 2.0, 3.12]) {
        testWidgets('${size.width.toInt()} text $text, en sv fr', (t) async {
          final found = <String>[];
          IPhoneSizes.clear();
          for (final language in const ['en', 'sv', 'fr']) {
            for (final cut in await walk(
              t,
              () => Scaffold(
                backgroundColor: Colors.black,
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: FinishSoonSheet(
                    minutesSincePickup: 12,
                    onBack: () {},
                    onFinish: () {},
                  ),
                ),
              ),
              language: language,
              size: size,
              text: text,
            )) {
              if (cut.startsWith('stripes') ||
                  cut.startsWith('cut ') ||
                  cut.startsWith('split ') ||
                  (text > 1 && cut.startsWith('dots '))) {
                found.add('$language $cut');
              }
            }
          }
          expect(found, isEmpty);
          expect(IPhoneSizes.smaller, isEmpty);
        });
      }
    }
  });
}
