// Owner 2026-12-23 (decision 319, waybill-2.png): the waybill is a full
// white page under the ride's black part (and the grey space while it is
// open); outside a ride the whole page. The trip, the total the rider pays,
// the driver and the car. No fee, no earnings, no payment line.
// With TOP_SHOTS a folder gets the pictures.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_active_trip.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:movera/widgets/navigation_transition.dart';

import 'home_top_harness.dart';

const _id = '29da1159-defd-4371-be16-5b25fa97fb76';
const _from = 'Klockarvägen 37, 151 62 Södertälje, Sverige';
const _to = 'Centralvägen 4, 151 73 Södertälje, Sverige';

WaybillRecord _record({
  String? riderFare = '244,00 kr',
  String dropoff = _to,
  String tripId = _id,
  int seats = 4,
  String status = WaybillRecord.completed,
  bool cash = false,
}) => WaybillRecord(
  tripId: tripId,
  statusLabel: status,
  issuedAt: DateTime(2026, 12, 23, 22, 3, 36),
  fare: '199,00 kr',
  service: 'Movera',
  riderName: 'Sara',
  pickup: _from,
  dropoff: dropoff,
  source: WaybillRecord.moveraRadarSource,
  driverName: 'Adam Andersson',
  vehicle: 'Volvo V60',
  licensePlate: 'ABC 123',
  passengerCapacity: seats,
  paidByCash: cash,
  riderFare: riderFare,
  // All of it known, none of it on the page.
  driverBonus: '11,00 kr',
  pickupPay: '12,00 kr',
  waitingFee: '13,00 kr',
  commission: '14,00 kr',
  moveraKeepsNow: '15,00 kr',
  moveraCommission: '16,00 kr',
  cashRide: const Money(minorUnits: 1700, currency: 'SEK'),
  cashEarlierFee: const Money(minorUnits: 1800, currency: 'SEK'),
);

Finder _key(String key) => find.byKey(ValueKey<String>(key));
Finder _page([String id = _id]) => _key('waybill-$id');
final _grey = _key('ride-top-grey');
final _black = _key('ride-top-black');

String _fare(WidgetTester tester) =>
    tester.widget<Text>(_key('waybill-fare')).data!;

/// A page of the app that opens [record]'s waybill.
Future<void> _open(
  WidgetTester tester,
  WaybillRecord record, {
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'en',
}) async {
  await pumpTop(
    tester,
    size: size,
    top: size.height < 700 ? 20 : 62,
    text: text,
    language: language,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            key: const ValueKey('open'),
            onPressed: () => showMoveraWaybillSheet(context, record),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(_key('open'));
  await topFrames(tester, 5);
}

/// The waybill over a real ride.
Future<BuildContext> _ride(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'en',
  bool waiting = false,
  List<String> stops = const [],
  String? riderFare = '244,00 kr',
}) async {
  WaybillStore.reset();
  addTearDown(WaybillStore.reset);
  final (nav, _) = await pumpTop(
    tester,
    size: size,
    top: size.height < 700 ? 20 : 62,
    text: text,
    language: language,
    home: const Scaffold(body: Text('Home stand-in')),
  );
  nav.currentState!
      .push(
        ActiveRideTransition(
          AcceptRide(
            tripId: _id,
            riderName: 'Sara',
            fare: '199,00 kr',
            riderFare: riderFare,
            matchedVia: WaybillRecord.moveraRadarSource,
            initialStage: waiting
                ? ActiveRideStage.waitingForRider
                : ActiveRideStage.headingToPickup,
            initialWaitSeconds: waiting ? 134 : 0,
            activeRideRepository: MemoryActiveRideRepository(),
            pickupAddress: _from,
            dropoffAddress: _to,
            stopAddresses: stops,
            stopPositions: [
              for (final (i, _) in stops.indexed)
                LatLng(59.33, 18.06 + i / 100),
            ],
          ),
        ),
      )
      .ignore();
  await topFrames(tester, 12);
  final context = tester.element(find.byType(AcceptRide));
  showMoveraWaybillSheet(context, WaybillStore.current!).ignore();
  await topFrames(tester, 5);
  return context;
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (topShots.isEmpty) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(_key('shot'))
        .toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUp(() {
    debugDisableShadows = topShots.isEmpty;
    DriverOfferRules.current = const DriverOfferRules(autoOffline: false);
    ExclusiveAnswers.instance.reset();
  });
  tearDown(() => DriverOfferRules.current = const DriverOfferRules());

  testWidgets('the trip, the total fare, the driver; nothing else', (
    tester,
  ) async {
    await _open(tester, _record());
    for (final words in [
      'Waybill', 'Trip', 'Trip #', _id, 'Time', '23 Dec 2026, 22:03:36', //
      'Passenger', 'Sara', 'Via', 'Movera Radar', 'From', _from, 'To', _to,
      'Fare', '244,00 kr', 'Driver', 'Name', 'Adam Andersson',
      'License plate', 'ABC 123', 'Passenger capacity', '4',
    ]) {
      expect(
        find.descendant(of: _page(), matching: find.text(words)),
        findsOneWidget,
        reason: words,
      );
    }
    // 23 texts, and not one more: no fee, earnings, bonus or payment.
    expect(
      find.descendant(of: _page(), matching: find.byType(Text)),
      findsNWidgets(23),
    );
    for (var kr = 11; kr <= 18; kr++) {
      expect(find.textContaining('$kr,00 kr'), findsNothing);
    }
    expect(find.textContaining('199,00'), findsNothing);
    await tester.tap(_key('waybill-close'));
    await topFrames(tester, 5);
    expect(_page(), findsNothing);
    await endTop(tester);
    debugDisableShadows = true;
  });

  for (final cash in [true, false]) {
    testWidgets('no payment line, cash $cash', (tester) async {
      await _open(tester, _record(cash: cash));
      for (final words in [
        tr.payment, tr.cash, tr.inApp, tr.yourEarnings, tr.riderPays, //
        tr.waybillMoveraCommission,
      ]) {
        expect(find.text(words), findsNothing, reason: words);
      }
      await endTop(tester);
      debugDisableShadows = true;
    });
  }

  testWidgets('no known fare or seats: a dash, never the earnings', (
    tester,
  ) async {
    await _open(tester, _record(riderFare: null, seats: 0));
    expect(_fare(tester), '—');
    expect(find.text('—'), findsNWidgets(2));
    expect(find.textContaining('199,00'), findsNothing);
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('the next trip says so', (tester) async {
    await _open(tester, _record(status: WaybillRecord.nextTripSecured));
    expect(find.text('Next trip waybill'), findsOneWidget);
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('every stop in order, long texts: it wraps and scrolls', (
    tester,
  ) async {
    final stops = [
      for (var i = 1; i <= 4; i++)
        'A very long street name number $i, entrance B, 151 7$i Södertälje',
    ];
    for (final (size, text) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 2.0),
      (const Size(430, 932), 2.0),
    ]) {
      for (final language in ['en', 'sv', 'fr']) {
        await _open(
          tester,
          _record(
            tripId: '$_id-$_id-withoutanybreakinthelastpartofthisnumber',
            dropoff: [...stops, _to].join(' → '),
          ),
          size: size,
          text: text,
          language: language,
        );
        expect(tester.takeException(), isNull);
        var above = 0.0;
        for (final address in [_from, ...stops, _to]) {
          final y = tester.getTopLeft(find.text(address)).dy;
          expect(y, greaterThan(above));
          above = y;
        }
        for (var i = 1; i <= 4; i++) {
          expect(find.text(tr.stopNumber(i)), findsOneWidget);
        }
        final seats = find.text('4');
        await tester.ensureVisible(seats);
        await tester.pump();
        expect(seats.hitTestable(), findsOneWidget);
        // The cross stays in reach.
        expect(_key('waybill-close').hitTestable(), findsOneWidget);
        await endTop(tester);
      }
    }
    debugDisableShadows = true;
  });

  // Owner 24 Dec, 01:34: no black strip on any screen.
  testWidgets('outside a ride: the whole page, white up to the edge', (
    tester,
  ) async {
    await _open(tester, _record());
    expect(tester.getRect(_page()), const Rect.fromLTWH(0, 0, 402, 874));
    // Its words stay under the time and the battery.
    final title = tester.getTopLeft(find.text('Waybill')).dy;
    expect(title, greaterThanOrEqualTo(62));
    expect(title, lessThan(100));
    expect(statusIcons(), Brightness.dark);
    expect(_black, findsNothing);
    final handle = tester.ensureSemantics();
    await tester.pump();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
    await _shot(tester, 'waybill-402-en-outside');
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('over Home\'s map: white up to the edge, dark status icons', (
    tester,
  ) async {
    await pumpTop(tester);
    final home = tester.element(find.byKey(const ValueKey('painted-map')));
    showMoveraWaybillSheet(home, _record()).ignore();
    await topFrames(tester, 5);
    expect(tester.getRect(_page()), const Rect.fromLTWH(0, 0, 402, 874));
    expect(tester.getTopLeft(find.text('Waybill')).dy, greaterThan(62));
    expect(statusIcons(), Brightness.dark);
    await _shot(tester, 'waybill-402-en-home');
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('on a ride: right under the black part, down to the end', (
    tester,
  ) async {
    await _ride(tester);
    await topFrames(tester, 40); // no message any more
    final black = tester.getBottomLeft(_black).dy;
    expect(black, 62 + RideTop.blackHeight);
    if (_grey.evaluate().isEmpty) {
      expect(tester.getTopLeft(_page()).dy, black);
    }
    expect(tester.getBottomRight(_page()), const Offset(402, 874));
    expect(_fare(tester), '244,00 kr');
    expect(find.textContaining('199,00').hitTestable(), findsNothing);
    // The ride's own top is still the one on the screen.
    await tester.tap(_key('waybill-close'));
    await topFrames(tester, 5);
    expect(find.byType(AcceptRide), findsOneWidget);
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('on a ride with the grey space: under it, and it follows', (
    tester,
  ) async {
    await _ride(tester, waiting: true);
    var seen = 0;
    for (var i = 0; i < 60; i++) {
      final end = _grey.evaluate().isEmpty
          ? tester.getBottomLeft(_black).dy
          : tester
                .getBottomLeft(
                  find
                      .ancestor(of: _grey, matching: find.byType(ClipRect))
                      .first,
                )
                .dy;
      await tester.pump(); // the page follows in the next frame
      final top = tester.getTopLeft(_page()).dy;
      expect(top, moreOrLessEquals(end, epsilon: .5));
      if (top >= 62 + RideTop.blackHeight + RideTop.greyHeight) seen++;
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(seen, greaterThan(5));
    await endTop(tester);
    debugDisableShadows = true;
  });

  testWidgets('on a ride with stops: each one, and no fare = a dash', (
    tester,
  ) async {
    await _ride(tester, stops: ['Nygatan 12', 'Storgatan 5'], riderFare: null);
    // The ride's sheet behind names the stops too.
    for (final words in ['Stop 1', 'Stop 2', 'Nygatan 12']) {
      expect(
        find.descendant(of: _page(), matching: find.text(words)),
        findsOneWidget,
      );
    }
    expect(_fare(tester), '—');
    await endTop(tester);
    debugDisableShadows = true;
  });

  group('the fare is what the rider pays', () {
    const fare = Money(minorUnits: 24400, currency: 'SEK');
    RideOffer offer({Money? bonus}) => RideOffer(
      id: 'o1',
      category: 'Movera',
      fare: fare,
      driverBonus: bonus,
      driverEarnings: const Money(minorUnits: 19900, currency: 'SEK'),
      rating: '',
      pickupMinutes: 1,
      pickupKm: 1,
      tripMinutes: 1,
      tripKm: 1,
      pickup: _from,
      dropoff: _to,
      pickupPosition: const GeoPoint(59.33, 18.06),
      dropoffPosition: const GeoPoint(59.35, 18.07),
      isNearby: true,
      followsDestination: false,
    );

    test('an offer: Movera\'s bonus for the driver is not in it', () {
      expect(offer().riderFareLabel, '244,00 kr');
      expect(
        offer(
          bonus: const Money(minorUnits: 4000, currency: 'SEK'),
        ).riderFareLabel,
        '204,00 kr',
      );
    });

    test('no commission: the fare is shown although it equals the earnings, '
        'on an offer and on a booked ride whose trip started', () {
      const hundred = Money(minorUnits: 10000, currency: 'SEK');
      const from = GeoPoint(59.33, 18.06);
      const to = GeoPoint(59.35, 18.07);
      final offer = RideOffer(
        id: 'o1',
        category: 'Movera',
        fare: hundred,
        driverEarnings: hundred,
        rating: '',
        pickupMinutes: 1,
        pickupKm: 1,
        tripMinutes: 1,
        tripKm: 1,
        pickup: 'A',
        dropoff: 'B',
        pickupPosition: from,
        dropoffPosition: to,
        isNearby: true,
        followsDestination: false,
      );
      expect(offer.riderFareLabel, '100,00 kr');
      const row = ReservationRequestPreview(
        category: 'Movera',
        fare: '100,00 kr',
        earnings: '100,00 kr',
        currency: 'SEK',
        pickupLabel: '07:40',
        pickupAddress: 'A',
        dropoffAddress: 'B',
        pickupTime: '07:40',
        pickupDay: 'Today',
        tripMinutes: 18,
        tripKm: 8,
        pickup: from,
        dropoff: to,
      );
      final started = LiveActiveTrip.snapshotOf({
        'tripId': 't1',
        'status': 'accepted',
        'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'A'},
        'dropoff': {'lat': 59.35, 'lng': 18.07, 'address': 'B'},
        'fare': hundred.toJson(),
        'driverTotal': hundred.toJson(),
      })!;
      expect(
        RideOffer.reservation(row, started: started).riderFareLabel,
        '100,00 kr',
      );
    });

    test('a booked ride of the server holds the earnings: none, until its '
        'trip says the fare', () {
      // As ServerReservation.toPreview fills it.
      const row = ReservationRequestPreview(
        category: 'Movera',
        fare: '199,00 kr',
        earnings: '199,00 kr',
        currency: 'SEK',
        pickupLabel: '07:40',
        pickupAddress: 'A',
        dropoffAddress: 'B',
        pickupTime: '07:40',
        pickupDay: 'Today',
        tripMinutes: 18,
        tripKm: 8,
        pickup: GeoPoint(59.33, 18.06),
        dropoff: GeoPoint(59.35, 18.07),
      );
      expect(RideOffer.reservation(row).riderFareLabel, isNull);
      final started = LiveActiveTrip.snapshotOf({
        'tripId': 't1',
        'status': 'accepted',
        'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'A'},
        'dropoff': {'lat': 59.35, 'lng': 18.07, 'address': 'B'},
        'fare': fare.toJson(),
        'driverTotal': const Money(minorUnits: 19900, currency: 'SEK').toJson(),
      })!;
      expect(
        RideOffer.reservation(row, started: started).riderFareLabel,
        '244,00 kr',
      );
    });
  });

  if (topShots.isNotEmpty) {
    for (final (size, text) in [
      (const Size(402, 874), 1.0),
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 2.0),
      (const Size(390, 844), 1.0),
      (const Size(430, 932), 1.0),
    ]) {
      for (final language in ['en', 'sv', 'fr']) {
        for (final waiting in [false, true]) {
          testWidgets('picture $size $text $language $waiting', (tester) async {
            await _ride(
              tester,
              size: size,
              text: text,
              language: language,
              waiting: waiting,
              stops: waiting ? const ['Nygatan 12, 151 72 Södertälje'] : [],
            );
            await _shot(
              tester,
              'waybill-${size.width.toInt()}-$language-${text.toInt()}x-'
              '${waiting ? 'grey-stop' : 'ride'}',
            );
            await endTop(tester);
            debugDisableShadows = true;
          });
        }
      }
    }
  }
}
