// Owner, 23 December 2026, 10:35 UTC, and again with two pictures 25 December:
// Safety stands on the map while the trip sheet is closed and inside the sheet
// while it is open. No floating one over an open sheet, however far he
// scrolls, in no frame of its way up, on no phone and at no text size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/widgets/map_control_button.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show endTop, topFrames;

final _map = byKey('active-ride-safety-button');
final _row = byKey('ride-sheet-safety');

/// Every round safety button but the map's own, whatever its key.
final _floating = find.byWidgetPredicate(
  (w) =>
      w is MapControlButton &&
      w.tooltip == tr.safetyToolkit &&
      w.key != const ValueKey<String>('active-ride-safety-button'),
);

void main() {
  for (final (size, text) in const [
    (Size(402, 874), 1.0),
    (Size(402, 874), 3.12),
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(320, 568), 3.12),
  ]) {
    for (final stage in ActiveRideStage.values) {
      testWidgets('${size.width.toInt()} wide, text $text, ${stage.name}: '
          'none floats over the open sheet', (tester) async {
        final old = FlutterError.onError;
        FlutterError.onError = (details) {
          // Not what this test is about (see large_text_walk).
          if (!details.exceptionAsString().contains('overflowed')) {
            old?.call(details);
          }
        };
        addTearDown(() => FlutterError.onError = old);
        await pumpSheet(
          tester,
          (_) => sheetRide(stage: stage, justAccepted: false),
          size: size,
          text: text,
          top: 20,
        );
        if (sheetAt(tester) > .002) {
          sheetPanel(tester).controller!.close();
          await topFrames(tester, 12);
        }
        expect(_map.hitTestable(), findsOneWidget, reason: 'closed: the map');

        // The finger takes it from closed to its highest place.
        final finger = await tester.startGesture(
          Offset(90, sheetTop(tester) + 20),
        );
        for (var i = 0; i < 60 && sheetAt(tester) < .999; i++) {
          await finger.moveBy(const Offset(0, -12));
          await tester.pump(const Duration(milliseconds: 16));
          expect(_floating, findsNothing, reason: 'at ${sheetAt(tester)}');
        }
        await finger.up();
        for (var i = 0; i < 20; i++) {
          await topFrames(tester, 1);
          expect(_floating, findsNothing, reason: 'at ${sheetAt(tester)}');
        }
        expect(sheetAt(tester), greaterThan(.9));

        // To the end of what is in it, and back.
        final scroll = Scrollable.of(tester.element(_row)).position;
        final end = scroll.maxScrollExtent;
        for (final part in const [.1, .25, .5, .75, 1.0]) {
          scroll.jumpTo(end * part);
          await topFrames(tester, 2);
          expect(_floating, findsNothing, reason: 'scrolled ${end * part}');
        }
        if (stage == ActiveRideStage.waitingForRider) {
          await shoot(tester, 'open-sheet-end-${size.width.toInt()}-$text');
        }
        expect(_map.hitTestable(), findsNothing);

        // The row's own is always there to scroll to, and a finger gets it.
        await tester.ensureVisible(_row);
        await topFrames(tester, 2);
        expect(_row.hitTestable(), findsOneWidget);

        // Closed again: the map's is back.
        scroll.jumpTo(0);
        await tester.pump();
        sheetPanel(tester).controller!.close();
        await topFrames(tester, 12);
        expect(_map.hitTestable(), findsOneWidget);
        expect(_floating, findsNothing);
        await endTop(tester);
        FlutterError.onError = old;
      });

      testWidgets('${size.width.toInt()} wide, text $text, ${stage.name}: '
          'none floats at its open stop', (tester) async {
        final old = FlutterError.onError;
        FlutterError.onError = (details) {
          if (!details.exceptionAsString().contains('overflowed')) {
            old?.call(details);
          }
        };
        addTearDown(() => FlutterError.onError = old);
        await pumpSheet(
          tester,
          (_) => sheetRide(stage: stage, justAccepted: false),
          size: size,
          text: text,
          top: 20,
        );
        await openSheet(tester);
        expect(sheetAt(tester), greaterThan(.1));
        expect(_floating, findsNothing);
        // ignore: avoid_print
        print(
          'OPEN STOP ${size.width.toInt()}x${size.height.toInt()} text $text '
          '${stage.name}: the row\'s button ${_row.hitTestable().evaluate().isEmpty ? 'NOT ' : ''}in reach',
        );
        await endTop(tester);
        FlutterError.onError = old;
      });
    }
  }
}
