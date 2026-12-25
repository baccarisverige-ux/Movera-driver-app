// The event sheet in the approved new look (owner 2026-12-25, Rules
// plan/pictures/driver-old-look/pair-10-event.png): straight top, dark map
// behind, one white card; the same words as before.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/events/driver_events.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/home/components/event_details_sheet.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show topFrames, endTop;

final _start = DateTime(2026, 11, 7, 18);

DriverEvent _event({
  String title = 'Concert at Friends Arena',
  String description = 'About 50 000 visitors; many leave at the same time.',
  String? pickup = 'Use the north gate, lane 3.',
}) => DriverEvent(
  eventId: 'e1',
  name: 'Friends Arena',
  location: const GeoPoint(59.3727, 18.0003),
  startsAt: _start,
  endsAt: _start.add(const Duration(hours: 4)),
  running: false,
  title: title,
  description: description,
  pickupNote: pickup,
);

final _sheet = byKey('event-details-e1');

Future<void> _open(
  WidgetTester tester,
  DriverEvent event, {
  Size size = const Size(402, 874),
  String language = 'en',
  double text = 1,
  int hour = 12,
}) async {
  debugDisableShadows = false;
  final small = size.width < 330;
  await pumpSheet(
    tester,
    (_) => sheetRide(stage: ActiveRideStage.onTrip),
    size: size,
    top: small ? 20 : 62,
    bottom: small ? 0 : 34,
    language: language,
    text: text,
  );
  unawaited(
    showEventDetails(
      tester.element(byKey('ride-sheet-head')),
      event,
      now: DateTime(2026, 11, 7, hour),
    ),
  );
  await topFrames(tester, 14);
  expect(_sheet, findsOneWidget);
}

Future<void> _end(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  debugDisableShadows = true;
  await endTop(tester);
}

void main() {
  testWidgets('as the approved picture', (tester) async {
    await _open(tester, _event());
    await shoot(tester, 'event/402-en');
    final sheet = tester.getRect(_sheet);
    expect((sheet.left, sheet.right, sheet.bottom), (0, 402, 874));
    expect(sheet.top, closeTo(481, 4));

    // The straight top.
    final box = tester.widget<Material>(_sheet);
    expect(box.borderRadius ?? BorderRadius.zero, BorderRadius.zero);
    expect(box.shape, isNull);

    // The dark map.
    final barriers = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier));
    expect(barriers.last.color, const Color(0xAD05080B));

    final tile = tester.getRect(byKey('event-details-icon'));
    expect(tile.size.width, closeTo(70, .5));
    expect(tile.left, closeTo(17.5, .5));
    final pill = tester.widget<Text>(find.text('Starts 18:00'));
    expect(pill.style!.color, const Color(0xFF0576DB));

    // One card: the time, the place, what happens, the pickup.
    final rows = [
      for (final text in [
        'Sat 7 Nov · 18:00–22:00',
        'Friends Arena',
        'About 50 000 visitors; many leave at the same time.',
        'Pickup',
        'Use the north gate, lane 3.',
      ])
        tester.getRect(find.text(text)),
    ];
    for (var i = 1; i < rows.length; i++) {
      expect(rows[i].top, greaterThan(rows[i - 1].bottom - 1));
      expect(rows[i].left, closeTo(rows.first.left, .5));
    }
    expect(byKey('event-details-close'), findsNothing);
    await _end(tester);
  });

  testWidgets('on now, no pickup, no description, the place is the title', (
    tester,
  ) async {
    await _open(
      tester,
      _event(title: 'Friends Arena', description: '', pickup: null),
      hour: 19,
    );
    await shoot(tester, 'event/402-en-running');
    expect(find.text('Happening now'), findsOneWidget);
    expect(find.text('Friends Arena'), findsOneWidget);
    expect(byKey('event-details-pickup'), findsNothing);
    await _end(tester);
  });

  testWidgets('a tap on the dark map or a pull closes it', (tester) async {
    await _open(tester, _event());
    await tester.tapAt(const Offset(200, 200));
    await topFrames(tester, 14);
    expect(_sheet, findsNothing);
    await _end(tester);

    await _open(tester, _event());
    await tester.fling(
      find.text('Concert at Friends Arena'),
      const Offset(0, 400),
      1500,
    );
    await topFrames(tester, 14);
    expect(_sheet, findsNothing);
    await _end(tester);
  });

  for (final (size, text) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(320, 568), 3.12),
    (Size(402, 874), 1.0),
    (Size(402, 874), 2.0),
  ]) {
    for (final language in ['en', 'sv', 'fr']) {
      final at = '${size.width.toInt()}-$text-$language';
      testWidgets('long texts: all can be read $at', (tester) async {
        await _open(
          tester,
          _event(
            title: 'Internationella hantverksmässan i Friends Arena, Solna',
            description:
                'About 50 000 visitors; many leave at the same time. ' * 6,
          ),
          size: size,
          text: text,
          language: language,
        );
        await shoot(tester, 'event/long-$at');
        final sheet = tester.getRect(_sheet);
        expect(sheet.bottom, size.height);
        expect(sheet.top, greaterThanOrEqualTo(size.height * .2 - 1));
        final last = find.text('Use the north gate, lane 3.');
        await tester.ensureVisible(last);
        await tester.pump();
        await shoot(tester, 'event/long-$at-end');
        expect(
          tester.getRect(last).bottom,
          lessThanOrEqualTo(size.height - (size.width < 330 ? 0 : 34)),
        );
        await _end(tester);
      });
    }
  }
}
