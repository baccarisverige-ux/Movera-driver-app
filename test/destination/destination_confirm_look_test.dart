// "Destination: confirm" in the approved new look (owner 2026-12-25, Rules
// plan/pictures/driver-old-look/pair-1-destination-confirm.png): the same
// words and the same two answers as before.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_confirm.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show topFrames, endTop;

class _Road implements RouteRepository {
  const _Road();

  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async => RoadRoute(
    points: [origin, destination],
    distanceMeters: 38100,
    durationSeconds: 2040,
    instructions: const [],
  );
}

class _NoRoad implements RouteRepository {
  const _NoRoad();

  @override
  Future<RoadRoute> drivingRoute({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async => throw StateError('no route');
}

Future<List<DriverDestinationResult?>> _open(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  String language = 'sv',
  double text = 1,
  String place = 'Sergels torg 1',
  RouteRepository road = const _Road(),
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
  final answers = <DriverDestinationResult?>[];
  Navigator.of(tester.element(byKey('ride-sheet-head')))
      .push<DriverDestinationResult>(
        MaterialPageRoute(
          builder: (_) => DestinationConfirmScreen(
            origin: const LatLng(59.3293, 18.0686),
            destination: DriverDestinationResult(
              position: const LatLng(59.3326, 18.0649),
              address: '$place, 111 57 Stockholm, Sverige',
              name: place,
            ),
            routeRepository: road,
            now: () => DateTime(2026, 12, 25, 12, 31),
          ),
        ),
      )
      .then(answers.add);
  await topFrames(tester, 14);
  expect(find.byType(DestinationConfirmScreen), findsOneWidget);
  return answers;
}

Future<void> _end(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  debugDisableShadows = true;
  await endTop(tester);
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(byKey(key)).data!;

void main() {
  testWidgets('the top is straight (owner 2026-12-25)', (tester) async {
    await _open(tester);
    final sheet = tester.widget<Material>(byKey('destination-confirm-sheet'));
    expect(sheet.borderRadius ?? BorderRadius.zero, BorderRadius.zero);
    await _end(tester);
  });
  testWidgets('as the approved picture: words, places, colours', (
    tester,
  ) async {
    await _open(tester);
    await shoot(tester, 'confirm/402-sv');
    final sheet = tester.getRect(byKey('destination-confirm-sheet'));
    expect(sheet.left, 0);
    expect(sheet.right, 402);
    expect(sheet.bottom, 874);

    expect(_text(tester, 'destination-confirm-title'), 'Sergels torg 1');
    // Under the name: the way and the arrival, both in today's words.
    expect(
      _text(tester, 'destination-confirm-summary').replaceAll('\u00A0', ' '),
      '38,1 km · 34 min · Framme kl. 13:05',
    );
    expect(find.text('Snabbaste vägen till ditt mål'), findsOneWidget);
    expect(find.textContaining('Du får alla resor;'), findsOneWidget);

    // The X is in the head now, left; nothing floats over the map.
    final x = tester.getRect(byKey('destination-confirm-close'));
    expect(x.center.dx, closeTo(36.3, 1));
    expect(x.top, greaterThan(sheet.top));
    expect(x.height, greaterThanOrEqualTo(48));

    final button = tester.widget<FilledButton>(
      find.descendant(
        of: byKey('destination-confirm'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(
      button.style!.backgroundColor!.resolve(const {}),
      const Color(0xFF058CFF),
    );
    expect(find.text('Bekräfta målet'), findsOneWidget);
    expect(
      tester.getSize(byKey('destination-confirm')).width,
      greaterThan(380),
    );
    await _end(tester);
  });

  testWidgets('Confirm gives the destination with the road; the X nothing', (
    tester,
  ) async {
    final yes = await _open(tester);
    await tester.tap(byKey('destination-confirm'));
    await topFrames(tester, 12);
    expect(yes.single!.name, 'Sergels torg 1');
    expect(yes.single!.distanceMeters, 38100);
    expect(yes.single!.durationSeconds, 2040);
    await _end(tester);

    final no = await _open(tester);
    await tester.tap(byKey('destination-confirm-close'));
    await topFrames(tester, 12);
    expect(no, [null]);
    await _end(tester);
  });

  testWidgets('no road from the server: no time is guessed, the sheet keeps '
      'its height', (tester) async {
    await _open(tester);
    final height = tester.getSize(byKey('destination-confirm-sheet')).height;
    await _end(tester);
    await _open(tester, road: const _NoRoad());
    await shoot(tester, 'confirm/402-sv-no-road');
    expect(find.textContaining('Framme'), findsNothing);
    expect(find.textContaining('min'), findsNothing);
    expect(tester.getSize(byKey('destination-confirm-sheet')).height, height);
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
      testWidgets('a long name: everything in reach $at', (tester) async {
        await _open(
          tester,
          size: size,
          text: text,
          language: language,
          place: 'Stockholm Arlanda Airport Terminal 5',
        );
        await shoot(tester, 'confirm/long-$at');
        final sheet = tester.getRect(byKey('destination-confirm-sheet'));
        expect(sheet.top, greaterThanOrEqualTo(size.width < 330 ? 20 : 62));
        expect(sheet.bottom, size.height);
        for (final key in [
          'destination-confirm-close',
          'destination-confirm',
        ]) {
          expect(byKey(key).hitTestable(), findsOneWidget);
        }
        await tester.ensureVisible(byKey('destination-confirm-option'));
        await tester.pump();
        await shoot(tester, 'confirm/long-$at-end');
        await _end(tester);
      });
    }
  }
}
