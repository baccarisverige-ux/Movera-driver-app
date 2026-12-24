// Owner 2026-12-24: French "Recherche en cours"; the three moving dots after
// the words are the only dots, in every language.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/island_waiting.dart';

import '../ride_sheet/ride_sheet_harness.dart' show shoot;
import 'home_top_harness.dart' show pumpTop, endTop;

void main() {
  for (final (language, words) in [
    ('fr', 'Recherche en cours'),
    ('sv', 'Söker resor'),
    ('en', 'Finding trips'),
  ]) {
    testWidgets('$language: "$words", without dots of its own', (tester) async {
      await pumpTop(
        tester,
        home: const ColoredBox(
          color: Colors.black,
          child: Center(
            child: SizedBox(
              height: 48,
              width: 260,
              child: DigitalWaitingFace.finding(),
            ),
          ),
        ),
        size: const Size(320, 568),
        language: language,
      );
      expect(DigitalWaitingFace.findingTitle, words);
      expect(find.textContaining('…'), findsNothing);
      expect(find.text(words), findsOneWidget);
      await shoot(tester, 'words/$language');
      expect(tester.takeException(), isNull);
      await endTop(tester);
    });
  }
}
