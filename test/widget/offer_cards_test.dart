import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/exclusive_reasons.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/widgets/radar_offer_card.dart';

RadarOfferView _offer({String payment = 'Card', int bags = 0}) =>
    RadarOfferView(
      id: 'o1',
      category: 'Comfort',
      payment: payment,
      rating: '4.96',
      fare: '104,80 kr',
      driverEarnings: '78,60 kr',
      pickupMinutes: 3,
      pickupKm: 0.9,
      tripMinutes: 14,
      tripKm: 7.6,
      pickup: 'Kungsgatan 42, Stockholm',
      dropoff: 'Hornstull, Stockholm',
      bags: bags,
    );

Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  double width = 375,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 812));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: card,
          ),
        ),
      ),
    ),
  );
}

ExclusiveRequestSheet _exclusive({
  RadarOfferView? offer,
  bool reservation = false,
  String? reservationTime,
  int secondsLeft = 12,
}) => ExclusiveRequestSheet(
  offer: offer ?? _offer(),
  reservation: reservation,
  reservationTime: reservationTime,
  clock: OfferClock.still(secondsLeft),
);

const _cashKey = ValueKey<String>('exclusive-offer-cash-o1');
const _reservationKey = ValueKey<String>('exclusive-offer-reservation-o1');

void main() {
  group('Radar offer card: payment only when it is cash (R2)', () {
    testWidgets('cash shows "Cash" on its own line, as today only for cash', (
      tester,
    ) async {
      await _pump(
        tester,
        RadarOfferCard(
          offer: _offer(payment: 'Cash'),
          onMatch: () {},
        ),
      );

      final cash = find.byKey(const ValueKey<String>('radar-offer-cash-o1'));
      expect(cash, findsOneWidget);
      expect(
        find.descendant(of: cash, matching: find.text('Cash')),
        findsOneWidget,
      );
      // No grey caps any more.
      expect(find.text('CASH'), findsNothing);

      final category = tester.getRect(
        find.byKey(const ValueKey<String>('radar-offer-category-o1')),
      );
      final badge = tester.getRect(cash);
      expect(badge.top, greaterThan(category.bottom));
      expect(tester.takeException(), isNull);
    });

    for (final payment in ['Card', 'Apple Pay', 'Wallet', 'Swish']) {
      testWidgets('$payment shows no payment at all', (tester) async {
        await _pump(
          tester,
          RadarOfferCard(
            offer: _offer(payment: payment),
            onMatch: () {},
          ),
        );

        expect(
          find.byKey(const ValueKey<String>('radar-offer-cash-o1')),
          findsNothing,
        );
        expect(find.text('Cash'), findsNothing);
        expect(find.text(payment), findsNothing);
        expect(find.text(payment.toUpperCase()), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('cash and bags fit on a narrow phone in the Live list', (
      tester,
    ) async {
      await _pump(
        tester,
        RadarOfferCard(
          offer: _offer(payment: 'Cash', bags: 2),
          onMatch: () {},
          onDismiss: () {},
        ),
        width: 320,
      );
      expect(
        find.byKey(const ValueKey<String>('radar-offer-cash-o1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('radar-offer-bags-o1')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    test('only "cash" counts as cash', () {
      expect(RadarOfferView.isCash('Cash'), isTrue);
      expect(RadarOfferView.isCash(' cash '), isTrue);
      for (final payment in ['Card', 'Apple Pay', 'Wallet', 'Swish', '']) {
        expect(RadarOfferView.isCash(payment), isFalse, reason: payment);
      }
    });
  });

  group('Exclusive offer sheet (owner 24 Dec)', () {
    testWidgets('category, fare, stops with their values, label, timer', (
      tester,
    ) async {
      await _pump(tester, _exclusive());

      expect(find.text('Comfort'), findsOneWidget);
      expect(find.byKey(_reservationKey), findsNothing);
      expect(find.byKey(_cashKey), findsNothing);
      expect(find.textContaining('Reservation'), findsNothing);
      // Only one waits: no "1 of 1".
      expect(
        find.byKey(const ValueKey<String>('exclusive-count')),
        findsNothing,
      );

      // The big price: the driver's share of the 104,80 kr fare (owner decision
      // 2026-10-26), never the fare.
      expect(find.text('78,60 kr', findRichText: true), findsOneWidget);
      expect(find.text('104,80 kr', findRichText: true), findsNothing);

      // Pickup and drop-off, each with its minutes and km.
      Finder value(String row) =>
          find.byKey(ValueKey<String>('exclusive-$row-trailing'));
      expect(find.text('Kungsgatan 42'), findsOneWidget);
      expect(find.text('Hornstull'), findsOneWidget);
      expect(tester.widget<Text>(value('pickup')).data, '3 min · 900 m');
      expect(tester.widget<Text>(value('dropoff')).data, '14 min · 7.6 km');
      // A screen reader hears admin's whole words, as before the new look.
      expect(
        tester.widget<Text>(value('pickup')).semanticsLabel,
        '3 min · 900 m away',
      );
      expect(
        tester.widget<Text>(value('dropoff')).semanticsLabel,
        '14 min trip · 7.6 km',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('exclusive-pickup-place')),
            )
            .style!
            .fontWeight,
        FontWeight.w600,
      );

      // The label, the ring with the seconds and one Accept; no picture.
      expect(find.text('Exclusive for you'), findsOneWidget);
      expect(find.text('12 s'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('exclusive-timer-ring')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('reservation-picture')),
        findsNothing,
      );
      expect(find.text('Accept'), findsOneWidget);
      expect(
        tester
            .widget<ColoredBox>(
              find.byKey(const ValueKey<String>('offer-action-bar')),
            )
            .color,
        const Color(0xFF0099FF),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the timer says the seconds it is given, never below 0', (
      tester,
    ) async {
      await _pump(tester, _exclusive(secondsLeft: 3));
      expect(find.text('3 s'), findsOneWidget);
      expect(OfferClock.still(-1).label, '0 s');
    });

    testWidgets('reservation: "Booked ride · 07:40" badge (owner 2026-11-03)', (
      tester,
    ) async {
      await _pump(
        tester,
        _exclusive(reservation: true, reservationTime: '07:40'),
      );
      expect(find.byKey(_reservationKey), findsOneWidget);
      expect(find.text('Booked ride · 07:40'), findsOneWidget);
      expect(find.byKey(_cashKey), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cash: the green icon with Cash', (tester) async {
      await _pump(tester, _exclusive(offer: _offer(payment: 'Cash', bags: 2)));
      expect(
        find.descendant(of: find.byKey(_cashKey), matching: find.text('Cash')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('everything at once still fits a narrow phone', (tester) async {
      await _pump(
        tester,
        _exclusive(
          offer: _offer(payment: 'Cash', bags: 3),
          reservation: true,
          reservationTime: '07:40',
        ),
        width: 320,
      );
      expect(find.byKey(_reservationKey), findsOneWidget);
      expect(find.byKey(_cashKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Round 3: fare boost (Q13) and one reason source', () {
    RadarOfferView boosted() => const RadarOfferView(
      id: 'o1',
      category: 'Premium',
      payment: 'Card',
      rating: '4.97',
      fare: '249,25 kr',
      driverEarnings: '186,94 kr',
      pickupMinutes: 6,
      pickupKm: 2.4,
      tripMinutes: 21,
      tripKm: 12,
      pickup: 'Högsätravägen, Lidingö',
      dropoff: 'Central Station, Stockholm',
      fareBoost: '+40 kr',
    );

    testWidgets('the Radar card shows the boost and only the new fare', (
      tester,
    ) async {
      await _pump(tester, RadarOfferCard(offer: boosted(), onMatch: () {}));
      final badge = find.byKey(const ValueKey<String>('radar-offer-boost-o1'));
      expect(badge, findsOneWidget);
      expect(
        find.descendant(of: badge, matching: find.text('+40 kr')),
        findsOneWidget,
      );
      // The driver's share of the new 249,25 kr fare.
      expect(find.text('186,94 kr', findRichText: true), findsOneWidget);
      expect(find.text('249,25 kr', findRichText: true), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Exclusive sheet shows it too, at 320 wide', (
      tester,
    ) async {
      await _pump(
        tester,
        _exclusive(
          offer: boosted(),
          reservation: true,
          reservationTime: '08:05',
        ),
        width: 320,
      );
      expect(
        find.byKey(const ValueKey<String>('exclusive-offer-boost-o1')),
        findsOneWidget,
      );
      expect(find.text('+40 kr'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no boost, no badge', (tester) async {
      await _pump(tester, RadarOfferCard(offer: _offer(), onMatch: () {}));
      expect(find.textContaining('+'), findsNothing);
    });

    test('the reasons keep one source', () {
      expect(
        ExclusiveReasons.defaultFor(reservation: false),
        'Only for you · nearby',
      );
      expect(ExclusiveReasons.defaultFor(reservation: true), 'Pickup soon');
    });
  });

  group('Island says Exclusive (E3/E4)', () {
    test('info blue with a bolt instead of the "i"', () {
      for (final (notice, title) in [
        (HomeIslandNotices.exclusiveRide, 'Exclusive ride'),
        (HomeIslandNotices.exclusiveReservation, 'Exclusive reservation'),
      ]) {
        expect(notice.title, title);
        expect(notice.tone, IslandTone.info);
        expect(notice.icon, Icons.bolt_rounded);
      }
      // Other messages keep their tone's icon.
      expect(HomeIslandNotices.newReservation.icon, isNull);
    });
  });
}
