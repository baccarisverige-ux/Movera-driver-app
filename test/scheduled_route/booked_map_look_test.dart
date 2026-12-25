// The big map of a booked ride in the approved new look (owner 2026-12-25,
// Rules plan/pictures/driver-old-look/pair-11-booked-route-map.png): a
// straight sheet under the map, the trip sheet's pins; the same words.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/home/components/reservation_route_map.dart';
import 'package:movera/widgets/booked_route_marks.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/route_mark_pins.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show topFrames, endTop;

const _pickup = 'Odenplan 45, entrance B, Stockholm';
const _drop = 'Sergels torg 1, Stockholm';

ReservationRequestPreview _ride({int stops = 1}) => ReservationRequestPreview(
  id: 'r1',
  pickupAddress: _pickup,
  dropoffAddress: _drop,
  pickup: const GeoPoint(59.3429, 18.0498),
  dropoff: const GeoPoint(59.3326, 18.0649),
  pickupTime: '07:40',
  tripMinutes: 19,
  tripKm: 9.4,
  category: 'Comfort',
  fare: '126 kr',
  pickupLabel: 'Pickup today',
  pickupDay: 'Today',
  stops: [
    for (var i = 0; i < stops; i++)
      ReservationStop(
        point: GeoPoint(59.338 - i * .001, 18.058),
        address: 'Sveavägen ${20 + i}, Stockholm',
      ),
  ],
);

final _sheet = byKey('reservation-route-details');

Future<void> _open(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  String language = 'en',
  double text = 1,
  int stops = 1,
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
  final ride = _ride(stops: stops);
  unawaited(
    Navigator.of(tester.element(byKey('ride-sheet-head'))).push<void>(
      MaterialPageRoute(
        builder: (_) => ReservationRouteMapPage(
          request: ride,
          route: Future.value(reservationWaypoints(ride)),
        ),
      ),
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
    await _open(tester);
    await shoot(tester, 'map/402-en');
    final sheet = tester.getRect(_sheet);
    expect((sheet.left, sheet.right, sheet.bottom), (0, 402, 874));
    expect(sheet.top, closeTo(532, 25));
    final box = tester.widget<Material>(_sheet);
    expect(box.borderRadius ?? BorderRadius.zero, BorderRadius.zero);

    // The map ends where the straight sheet begins.
    expect(
      tester.getRect(find.byType(CustomGoogleMap).last).bottom,
      closeTo(sheet.top, .5),
    );

    final title = tester.getRect(find.text('19 min · 9.4 km'));
    final day = tester.getRect(find.textContaining('· Comfort'));
    expect(title.center.dx, closeTo(201, 1));
    expect(day.top, greaterThan(title.bottom - 1));

    final rows = [
      for (final text in ['Pickup', _pickup, 'Stop 1', 'Drop-off', _drop])
        tester.getRect(find.descendant(of: _sheet, matching: find.text(text))),
    ];
    for (var i = 1; i < rows.length; i++) {
      expect(rows[i].top, greaterThan(rows[i - 1].bottom - 1));
      expect(rows[i].left, closeTo(rows.first.left, .5));
    }
    expect(find.text('07:40'), findsOneWidget);
    // Today's words stay: the arrival time too.
    expect(find.text('07:59'), findsOneWidget);

    final back = tester.getRect(byKey('reservation-map-close'));
    expect(back.width, greaterThanOrEqualTo(48));
    await tester.tap(byKey('reservation-map-close'));
    await topFrames(tester, 14);
    expect(_sheet, findsNothing);
    await _end(tester);
  });

  testWidgets('the marks on the map are pins, the tip on the place; a stop '
      'is a ring', (tester) async {
    await tester.runAsync(() async {
      for (final kind in RouteMarkKind.values) {
        await BookedMapPins.marker(kind);
      }
    });
    await _open(tester);
    final marks = {
      for (final m
          in tester
              .widget<CustomGoogleMap>(find.byType(CustomGoogleMap).last)
              .markers!)
        m.markerId.value: m,
    };
    expect(marks.keys, {
      'reservation-pickup',
      'reservation-stop-0',
      'reservation-dropoff',
    });
    expect(marks['reservation-pickup']!.anchor.dy, greaterThan(.9));
    expect(marks['reservation-dropoff']!.anchor.dy, greaterThan(.9));
    expect(marks['reservation-stop-0']!.anchor, const Offset(.5, .5));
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
      testWidgets('five stops: all can be read $at', (tester) async {
        await _open(
          tester,
          size: size,
          text: text,
          language: language,
          stops: 5,
        );
        await shoot(tester, 'map/long-$at');
        final sheet = tester.getRect(_sheet);
        expect(sheet.bottom, size.height);
        expect(sheet.top, greaterThanOrEqualTo(size.height * .45 - 1));
        final last = find.descendant(of: _sheet, matching: find.text(_drop));
        await tester.ensureVisible(last);
        await tester.pump();
        await shoot(tester, 'map/long-$at-end');
        expect(last.hitTestable(), findsOneWidget);
        await _end(tester);
      });
    }
  }
}
