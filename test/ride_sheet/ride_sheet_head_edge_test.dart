// Owner 2026-12-24: the content of the pulled sheet slides under its head
// (a line and a soft shadow, only while something is under it), and the grey
// space of the black top never shows two texts at once.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';

import '../widget/home_top_harness.dart' show endTop;
import 'ride_sheet_harness.dart';

const _wait = ActiveRideStage.waitingForRider;
const _drive = ActiveRideStage.onTrip;

/// The lightness (0 to 255) of the 12 points under the head, from its edge
/// down, in the middle of the screen: there the white card goes by.
Future<List<int>> _underHead(WidgetTester tester) async {
  final edge = tester.getRect(find.byType(SingleChildScrollView).last).top;
  final x = tester.getCenter(byKey('active-ride-panel')).dx;
  return (await tester.runAsync(() async {
    final shot = tester.renderObject<RenderRepaintBoundary>(byKey('shot'));
    final image = await shot.toImage();
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final width = image.width;
    image.dispose();
    return [
      for (var y = edge.ceil(); y < edge.ceil() + 12; y++)
        data.getUint8((y * width + x.round()) * 4),
    ];
  }))!;
}

ScrollController _scroll(WidgetTester tester) => tester
    .widget<SingleChildScrollView>(find.byType(SingleChildScrollView).last)
    .controller!;

/// Scrolls until the white card's lower round edge is [out] under the head.
Future<void> _cardUnderHead(WidgetTester tester, double out) async {
  final scroll = _scroll(tester);
  final edge = tester.getRect(find.byType(SingleChildScrollView).last).top;
  final card = tester.getRect(byKey('ride-white-card'));
  final to = card.bottom - edge - out;
  expect(scroll.position.maxScrollExtent, greaterThan(0));
  scroll.jumpTo(to.clamp(0, scroll.position.maxScrollExtent));
  await tester.pump();
}

void main() {
  final stages = <String, AcceptRide Function()>{
    'to the pickup': () => sheetRide(cash: true, justAccepted: false),
    'waiting': () =>
        sheetRide(stage: _wait, cash: true, rating: 4.9, bookedTime: '07:40'),
    'on trip, more stops': () => sheetRide(stage: _drive, stops: 2),
    'waiting at a stop': () =>
        sheetRide(stage: _drive, stops: 1, stopWait: true),
  };
  for (final MapEntry(key: stage, value: ride) in stages.entries) {
    for (final (size, text) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 2.0),
      (const Size(402, 700), 2.0),
    ]) {
      testWidgets('$stage, ${size.width.toInt()} wide, text $text: the content '
          'slides under the head', (tester) async {
        debugDisableShadows = false;
        await pumpSheet(
          tester,
          (_) => ride(),
          size: size,
          top: 20,
          bottom: 0,
          text: text,
          language: 'fr',
        );
        await pullSheet(tester);
        final name = '${stage.replaceAll(' ', '-')}-${size.width.toInt()}-$text'
            .replaceAll(',', '');
        await shoot(tester, 'edge/$name-1-top');
        // At its top nothing is under the head: no line, no shadow.
        final top = await _underHead(tester);
        expect(top, everyElement(greaterThan(0xEC)));

        await _cardUnderHead(tester, 6);
        await shoot(tester, 'edge/$name-2-scrolled');
        final under = await _underHead(tester);
        // The first points are clearly darker than the head and the card.
        expect(under.first, lessThan(225), reason: '$under');
        expect(under[2], lessThan(246), reason: '$under');
        expect(under.first, lessThan(under[3]), reason: '$under');

        _scroll(tester).jumpTo(0);
        await tester.pump();
        expect(await _underHead(tester), top);
        expect(tester.takeException(), isNull);
        await endTop(tester);
        debugDisableShadows = true;
      });
    }
  }

  testWidgets('waiting: the clock and who is coming are never both readable', (
    tester,
  ) async {
    await pumpSheet(tester, (_) => sheetRide(stage: _wait), language: 'fr');
    double shown(Element message) {
      var opacity = 1.0;
      message.visitAncestorElements((parent) {
        final widget = parent.widget;
        if (widget is FadeTransition) opacity *= widget.opacity.value;
        if (widget is Opacity) opacity *= widget.opacity;
        return widget.key != const ValueKey<String>('ride-top-grey');
      });
      return opacity;
    }

    final seen = <String>{};
    var picture = false;
    for (var i = 0; i < 1500; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      final all = find
          .byWidgetPredicate(
            (w) => switch (w.key) {
              ValueKey<String>(:final value) => value.startsWith(
                'ride-top-message-',
              ),
              _ => false,
            },
          )
          .evaluate();
      final readable = [
        for (final e in all)
          if (shown(e) > .01) (e.widget.key! as ValueKey<String>).value,
      ];
      seen.addAll(readable);
      if (all.length > 1 && !picture) {
        await tester.pump(const Duration(milliseconds: 60));
        await shoot(tester, 'edge/two-texts');
        picture = true;
      }
      expect(readable.length, lessThan(2), reason: '$i: $readable');
    }
    // Both had their turn.
    expect(seen.length, 2, reason: '$seen');
    await endTop(tester);
  });
}
