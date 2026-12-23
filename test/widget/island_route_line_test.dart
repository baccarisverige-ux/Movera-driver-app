// Row L-DRIVER-ROUTE-LINE-CUT: on the smallest phone the island's line
// "Route unavailable - retry" lost its end. Every route line of the island
// is whole, in en, sv and fr, at normal and large text, and the island is
// not higher than before, so nothing more of the map is covered.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/trip_island.dart';

import '../large_text_walk/large_text_sweep.dart' show loadRealFonts;

void main() {
  setUpAll(loadRealFonts);
  tearDown(DriverAppTexts.reset);

  for (final language in const ['en', 'sv', 'fr']) {
    for (final phone in const [320.0, 390.0]) {
      for (final text in const [1.0, 1.3, 2.0, 3.12]) {
        testWidgets('$language, $phone wide, text $text: the line is whole', (
          t,
        ) async {
          DriverAppTexts.language = language;
          t.view.physicalSize = Size(phone, 568);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          for (final line in [
            for (final status in NavigationRouteStatus.values) status.text,
            tr.locationUpdatingEllipsis,
          ]) {
            await t.pumpWidget(_island(line, text));
            await t.pump(const Duration(milliseconds: 600));
            final words = find.text(line);
            final p = t.renderObject<RenderParagraph>(
              find.descendant(of: words, matching: find.byType(RichText)),
            );
            expect(p.didExceedMaxLines, isFalse, reason: line);
            final shell = t.getRect(
              find.byKey(const ValueKey('island-morph-shell')),
            );
            expect(shell.height, TripIslandGeometry.height, reason: line);
            final box = t.getRect(words);
            expect(box.top, greaterThanOrEqualTo(shell.top), reason: line);
            expect(box.bottom, lessThanOrEqualTo(shell.bottom), reason: line);
          }
        });
      }
    }
  }
}

Widget _island(String line, double text) => MaterialApp(
  theme: ThemeData(fontFamily: 'Roboto'),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
    child: child!,
  ),
  home: Scaffold(
    body: AdaptiveTripIsland(
      status: 'To pickup',
      address: 'Sveavägen 20',
      detail: 'Picking up Angelica',
      eta: '2 min',
      progress: .4,
      navigationStatus: line,
      waitingMessage: '',
      lastTripLabel: '120 kr',
      radarVisible: false,
      onRadar: () {},
      onMenu: () {},
      onSearch: () {},
      onHistory: () {},
      onRoute: () {},
      onSafety: () {},
      onWait: () {},
    ),
  ),
);
