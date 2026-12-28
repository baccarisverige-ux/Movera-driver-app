// "Rider changes the route" in the approved new look (owner 2026-12-25,
// Rules plan/pictures/driver-old-look/route-change-APPROVED.png): the same
// words, time limit and answers as before.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/presentation/driver/accept%20ride/route_change_sheet.dart';

import '../widget/home_top_harness.dart' show topFrames, endTop;
import 'ride_sheet_harness.dart';

Map<String, dynamic> _kr(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

Map<String, dynamic> _change({
  int? total = 20000,
  int? difference = 4800,
  int stops = 0,
  String address = 'Sergels torg 1',
}) {
  final now = DateTime.now().toUtc();
  return {
    'changeId': 'rc_1',
    'status': 'pending',
    'dropoff': {'lat': 59.3326, 'lng': 18.0649, 'address': address},
    'stops': [
      for (var i = 0; i < stops; i++)
        {'lat': 59.33, 'lng': 18.03, 'address': 'Storgatan ${12 + i}'},
    ],
    'askedAt': now.subtract(const Duration(seconds: 12)).toIso8601String(),
    'answerBy': now
        .add(const Duration(seconds: 30, milliseconds: 700))
        .toIso8601String(),
    'driverEarnings': ?(total == null ? null : _kr(total)),
    'driverTotal': ?(total == null ? null : _kr(total)),
    'earningsDifference': ?(difference == null ? null : _kr(difference)),
  };
}

Future<void> _ask(
  WidgetTester tester,
  Map<String, dynamic> change, {
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'sv',
  bool still = false,
  Future<void> Function(WidgetTester)? first,
}) async {
  useShadows();
  addTearDown(() => debugDisableShadows = true);
  final realtime = MemoryDriverRealtime();
  addTearDown(realtime.dispose);
  final small = size.width < 330;
  await pumpSheet(
    tester,
    (_) => sheetRide(stage: ActiveRideStage.onTrip, realtime: realtime),
    size: size,
    text: text,
    top: small ? 20 : 62,
    bottom: small ? 0 : 34,
    language: language,
    stillMotion: still,
  );
  await first?.call(tester);
  realtime.emit(
    tripId: 't1',
    kind: DriverRealtimeKind.tripProjection,
    status: TripStatus.inTrip,
    projection: {
      'tripId': 't1',
      'status': 'in_trip',
      'version': 2,
      'routeChange': change,
    },
  );
  await topFrames(tester, 12);
  expect(find.byType(RouteChangeSheet), findsOneWidget);
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(byKey(key)).data!;

Color _pill(WidgetTester tester) =>
    (tester.widget<Container>(byKey('route-change-difference-pill')).decoration!
            as BoxDecoration)
        .color!;

Color _face(WidgetTester tester, String key) => tester
    .widget<FilledButton>(
      find.descendant(of: byKey(key), matching: find.byType(FilledButton)),
    )
    .style!
    .backgroundColor!
    .resolve(const {})!;

void _end(WidgetTester tester) => debugDisableShadows = true;

void main() {
  testWidgets('the top is straight (owner 2026-12-25)', (tester) async {
    await _ask(tester, _change());
    final sheet = tester.widget<Material>(byKey('route-change-sheet'));
    expect(sheet.borderRadius ?? BorderRadius.zero, BorderRadius.zero);
    _end(tester);
  });

  tearDown(() => OnTripConfig.current = const OnTripConfig());

  testWidgets('as the approved picture: words, places, colours', (
    tester,
  ) async {
    await _ask(tester, _change());
    await shoot(tester, 'route/402-sv');

    final sheet = tester.getRect(byKey('route-change-sheet'));
    expect(sheet.left, 0);
    expect(sheet.width, 402);
    expect(sheet.bottom, 874, reason: 'down through the bottom edge');

    expect(_text(tester, 'route-change-title'), 'Resenären vill ändra resan');
    expect(find.text('Ny destination'), findsOneWidget);
    expect(_text(tester, 'route-change-dropoff'), 'Sergels torg 1');
    expect(find.text('Ny intjäning'), findsOneWidget);
    expect(_text(tester, 'route-change-earnings'), '200,00 kr');
    expect(_text(tester, 'route-change-difference'), '+48,00 kr');
    expect(_pill(tester), const Color(0xFFE4F6EB));
    expect(_text(tester, 'route-change-stops'), 'Stopp: 0 (högst 3)');
    expect(_text(tester, 'route-change-timer'), endsWith('s kvar att svara'));

    // Refuse grey and smaller, Accept blue; no X.
    expect(find.text('Neka'), findsOneWidget);
    expect(find.text('Godkänn'), findsOneWidget);
    expect(_face(tester, 'route-change-refuse'), const Color(0xFFEFF0F5));
    expect(_face(tester, 'route-change-accept'), const Color(0xFF058CFF));
    expect(
      tester.getSize(byKey('route-change-accept')).width,
      greaterThan(tester.getSize(byKey('route-change-refuse')).width * 1.7),
    );
    expect(
      find.descendant(
        of: find.byType(RouteChangeSheet),
        matching: find.byType(FilledButton),
      ),
      findsNWidgets(2),
    );
    expect(tester.takeException(), isNull);
    _end(tester);
    await endTop(tester);
  });

  testWidgets('over the opened ride sheet: whole, and it answers', (
    tester,
  ) async {
    await _ask(tester, _change(), first: openSheet);
    await shoot(tester, 'route/402-sv-over-open');
    expect(tester.getRect(byKey('route-change-sheet')).bottom, 874);
    expect(byKey('route-change-accept').hitTestable(), findsOneWidget);
    _end(tester);
    await endTop(tester);
  });

  testWidgets('a smaller sum: minus, not green', (tester) async {
    await _ask(tester, _change(total: 14400, difference: -800));
    await shoot(tester, 'route/402-sv-less');
    expect(_text(tester, 'route-change-difference'), '−8,00 kr');
    expect(_pill(tester), const Color(0xFFEFF0F5));
    _end(tester);
    await endTop(tester);
  });

  testWidgets('no sum from the server: no money; a sum alone: no "()"', (
    tester,
  ) async {
    await _ask(tester, _change(total: null));
    expect(byKey('route-change-earnings'), findsNothing);
    expect(byKey('route-change-difference'), findsNothing);
    _end(tester);
    await endTop(tester);
    await _ask(tester, _change(difference: null));
    expect(_text(tester, 'route-change-earnings'), '200,00 kr');
    expect(byKey('route-change-difference'), findsNothing);
    expect(find.textContaining('()'), findsNothing);
    _end(tester);
    await endTop(tester);
  });

  testWidgets('the blue bar shows the part of the time that is left', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 11, 2, 10, 0, 15);
    final answers = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RouteChangeSheet(
            change: TripRouteChange.tryParse({
              ..._change(),
              'askedAt': '2026-11-02T10:00:00Z',
              'answerBy': '2026-11-02T10:01:00Z',
            })!,
            maxStops: 3,
            now: () => now,
            onAnswer: (yes) async => answers.add(yes),
          ),
        ),
      ),
    );
    double part() =>
        tester.getSize(byKey('route-change-bar-left')).width /
        tester.getSize(byKey('route-change-bar')).width;
    expect(part(), closeTo(.75, .01));
    now = DateTime.utc(2026, 11, 2, 10, 0, 45);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(part(), closeTo(.25, .01));

    // The time is up: neither button answers, as before.
    now = DateTime.utc(2026, 11, 2, 10, 1, 1);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(part(), 0);
    for (final key in ['route-change-refuse', 'route-change-accept']) {
      await tester.tap(byKey(key), warnIfMissed: false);
    }
    expect(answers, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('pulling it down does nothing, as before', (tester) async {
    await _ask(tester, _change());
    await tester.drag(byKey('route-change-title'), const Offset(0, 300));
    await topFrames(tester, 12);
    expect(find.byType(RouteChangeSheet), findsOneWidget);
    expect(tester.getRect(byKey('route-change-sheet')).bottom, 874);
    _end(tester);
    await endTop(tester);
  });

  testWidgets('the driver may not refuse: Accept over the whole width', (
    tester,
  ) async {
    OnTripConfig.current = const OnTripConfig(driverCanRefuse: false);
    await _ask(tester, _change());
    await shoot(tester, 'route/402-sv-accept-only');
    expect(byKey('route-change-refuse'), findsNothing);
    expect(
      tester.getSize(byKey('route-change-accept')).width,
      greaterThan(370),
    );
    _end(tester);
    await endTop(tester);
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
      testWidgets('three stops, long address: both buttons in reach $at', (
        tester,
      ) async {
        await _ask(
          tester,
          _change(
            stops: 3,
            address: 'Drottningholmsvägen 212, 168 73 Bromma, Sverige',
          ),
          size: size,
          text: text,
          language: language,
          still: text == 2,
        );
        await shoot(tester, 'route/stops-$at');
        final sheet = tester.getRect(byKey('route-change-sheet'));
        final black = tester.getRect(byKey('ride-top-black'));
        expect(sheet.top, greaterThanOrEqualTo(black.bottom));
        expect(sheet.bottom, size.height);
        for (final key in ['route-change-refuse', 'route-change-accept']) {
          expect(byKey(key).hitTestable(), findsOneWidget);
          final box = tester.getRect(byKey(key));
          expect(box.height, greaterThanOrEqualTo(48));
          expect(box.bottom, lessThanOrEqualTo(size.height));
        }
        // Everything can be reached by scrolling.
        await tester.ensureVisible(byKey('route-change-timer'));
        await tester.pump();
        expect(byKey('route-change-timer').hitTestable(), findsOneWidget);
        await shoot(tester, 'route/stops-$at-end');
        expect(tester.takeException(), isNull);
        _end(tester);
        await endTop(tester);
      });
    }
  }
}
