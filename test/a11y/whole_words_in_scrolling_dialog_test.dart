import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/whole_words_text.dart';

/// Tapping machine fault 1 (seeds 0, 4, 11, 21, 29, 38, 57, 153, 169):
/// from text size 1.6 a dialog scrolls (job 35) and its title keeps whole
/// words (job 39). The scrolling dialog asks the title for its intrinsic
/// size, which the title's LayoutBuilder could not answer: an exception,
/// on the SOS question among others.
void main() {
  for (final scale in <double>[1.6, 2.0, 3.12]) {
    testWidgets('a scrolling dialog with a whole-words title at $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            textScaler: TextScaler.linear(scale),
          ),
          child: MaterialApp(
            home: Builder(
              builder: (context) => const Scaffold(
                body: AlertDialog(
                  scrollable: true,
                  title: WholeWordsText(
                    'Send SOS? Extraordinarilylongword',
                    style: TextStyle(fontSize: 19),
                  ),
                  content: Text('Movera gets your position.'),
                  actions: [TextButton(onPressed: null, child: Text('Send'))],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final title = find.byType(WholeWordsText);
      expect(tester.getSize(title).width, greaterThan(0));
      expect(tester.getSize(title).height, greaterThan(0));
      // The longest word still fits whole inside the dialog.
      final dialog = tester.getRect(find.byType(AlertDialog));
      expect(tester.getRect(title).right, lessThanOrEqualTo(dialog.right));
    });
  }
}
