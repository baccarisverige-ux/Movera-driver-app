import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

// The Exclusive offer on Home (owner 24 Dec): a white sheet rises over the
// dock, the whole blue bar at its foot is Accept, a small ring empties
// beside the seconds, the × skips and the island, with a blue ring, says
// "Exclusive · Pickup 3 min".

class _Dispatch implements DispatchRepository {
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;

  @override
  Stream<OfferWithdrawal> watchWithdrawals() =>
      const Stream<OfferWithdrawal>.empty();

  final _nearby = StreamController<List<RideOffer>>.broadcast();
  List<RideOffer> offers = const [];

  void publish(List<RideOffer> next) {
    offers = List<RideOffer>.unmodifiable(next);
    _nearby.add(offers);
  }

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream<List<RideOffer>>.multi((sink) {
    final sub = _nearby.stream.listen(sink.addSync);
    sink.onCancel = sub.cancel;
    sink.addSync(offers);
  }, isBroadcast: true);

  @override
  Stream<List<RideOffer>> watchNextTripOffers() =>
      Stream.value(const <RideOffer>[]);

  @override
  void refreshOffers() {}

  @override
  void releaseReservation(String reservationId) {}

  @override
  Stream<ReservationRequestPreview> watchAssignments() =>
      const Stream<ReservationRequestPreview>.empty();

  @override
  Future<ClaimResult> claimOffer(String offerId) async =>
      const ClaimResult.unavailable();
}

const _card = ValueKey<String>('exclusive-offer-card-home-direct-close');
const _sheet = ValueKey<String>('home-exclusive-sheet');
const _hide = ValueKey<String>('direct-offer-dismiss');
final _accept = find.byKey(const ValueKey<String>('home-radar-exclusive'));

Future<void> _frames(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

Future<void> _pumpHome(WidgetTester tester, {bool reduceMotion = false}) async {
  final maps = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  await tester.binding.setSurfaceSize(const Size(375, 812));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    LayoutViewport(
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        useInheritedMediaQuery: true,
        builder: (_, __) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
          home: DriverHome(
            sessionController: DriverSessionController(),
            dispatchRepository: _Dispatch(),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  tester
      .widget<GestureDetector>(
        find.byKey(const ValueKey<String>('trip-radar-touch-target')),
      )
      .onTap!
      .call();
  await _frames(tester, const Duration(milliseconds: 1500));
}

/// Pumps single frames until the Exclusive sheet is on screen.
Future<void> _untilSheet(WidgetTester tester) async {
  for (var i = 0; i < 400 && find.byKey(_card).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(find.byKey(_card), findsOneWidget);
}

/// Until the sheet is up (its rise starts on the next frame).
Future<void> _untilUp(WidgetTester tester) async {
  await _untilSheet(tester);
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 450));
  // No touch counts in the first 0.4 s.
  await tester.pump(const Duration(milliseconds: 420));
}

/// How far down the sheet is: 0 up, 1 below the screen.
double _down(WidgetTester tester) => tester
    .widget<FractionalTranslation>(
      find
          .ancestor(
            of: find.byKey(_sheet),
            matching: find.byType(FractionalTranslation),
          )
          .first,
    )
    .translation
    .dy;

Color _barColour(WidgetTester tester) => tester
    .widget<ColoredBox>(find.byKey(const ValueKey<String>('offer-action-bar')))
    .color;

String _timer(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey<String>('exclusive-timer-text')))
    .data!;

int _seconds(WidgetTester tester) =>
    int.parse(RegExp(r'(\d+) s$').firstMatch(_timer(tester))!.group(1)!);

Future<void> _end(WidgetTester tester) async {
  tester.takeException();
  await tester.pumpWidget(const SizedBox());
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
  });

  // First: the pins are drawn in real time and cached per label.
  testWidgets('the route comes once the sheet is up: chips 3 min, 14 min', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _untilSheet(tester);
    Set<String> pins() => find.byType(CustomGoogleMap).evaluate().isEmpty
        ? const <String>{}
        : {
            for (final m
                in tester
                    .widget<CustomGoogleMap>(find.byType(CustomGoogleMap))
                    .markers!)
              if (m.markerId.value.startsWith('radar_')) m.markerId.value,
          };
    // Rising: no route yet.
    expect(pins(), isEmpty);
    for (var i = 0; i < 60 && !pins().contains('radar_dropoff'); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400));
    final map = tester.widget<CustomGoogleMap>(find.byType(CustomGoogleMap));
    String? chip(String id) =>
        map.markers!.firstWhere((m) => m.markerId.value == id).infoWindow.title;
    expect(chip('radar_pickup'), '3 min');
    expect(chip('radar_dropoff'), '14 min');
    await _end(tester);
  });

  testWidgets(
    'rises like the reservation sheet, full width, Accept at its foot',
    (tester) async {
      await _pumpHome(tester);
      await _untilSheet(tester);
      // Just arrived: still mostly below the screen.
      expect(_down(tester), greaterThan(0.3));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_down(tester), inExclusiveRange(0, 0.3));
      await tester.pump(const Duration(milliseconds: 250));
      expect(_down(tester), 0);

      // Edge to edge, about 40 % of the screen, down to its bottom.
      final rect = tester.getRect(find.byKey(_sheet));
      expect(rect.left, 0);
      expect(rect.right, 375);
      expect(rect.bottom, 812);
      // The whole bar at the foot is Accept, edge to edge.
      final bar = tester.getRect(_accept);
      expect(bar.left, 0);
      expect(bar.right, 375);
      expect(bar.bottom, 812);
      expect(bar.height, greaterThanOrEqualTo(72));
      expect(
        find.descendant(of: _accept, matching: find.text('Accept')),
        findsOneWidget,
      );
      // The × top right: 21 drawn, 48 to touch.
      expect(
        find.descendant(of: find.byKey(_sheet), matching: find.byKey(_hide)),
        findsOneWidget,
      );
      expect(tester.getSize(find.byKey(_hide)), const Size(48, 48));

      // The details: fare, and each stop with its minutes and distance.
      final fare = tester
          .widget<RichText>(
            find.descendant(
              of: find.byKey(const ValueKey<String>('exclusive-fare')),
              matching: find.byType(RichText),
            ),
          )
          .text
          .toPlainText();
      // 104,80 kr and its pickup pay: one total.
      expect(fare, matches(RegExp(r'^\d+,\d\d kr$')));
      String value(String row) => tester
          .widget<Text>(find.byKey(ValueKey<String>('exclusive-$row-trailing')))
          .data!;
      expect(value('pickup'), startsWith('3 min · '));
      expect(value('dropoff'), '14 min · 7.6 km');
      expect(find.text('Kungsgatan 42'), findsOneWidget);
      expect(find.text('Hornstull'), findsOneWidget);
      expect(find.text('Exclusive for you'), findsOneWidget);
      expect(_timer(tester), matches(RegExp(r'^\d+ s$')));
      await _end(tester);
    },
  );

  testWidgets('the timer counts the seconds down live', (tester) async {
    await _pumpHome(tester);
    await _untilUp(tester);
    final lifetime = DriverOfferRules.current.exclusiveAcceptTime;
    final first = _seconds(tester);
    expect(first, inInclusiveRange(lifetime.inSeconds - 1, lifetime.inSeconds));
    await _frames(tester, const Duration(seconds: 3));
    expect(_seconds(tester), first - 3);
    await _end(tester);
  });

  testWidgets('the blue ring empties over the lifetime of the offer', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _untilUp(tester);
    final lifetime = DriverOfferRules.current.exclusiveAcceptTime;
    double left() =>
        (tester
                    .widget<CustomPaint>(
                      find.byKey(
                        const ValueKey<String>('exclusive-timer-ring'),
                      ),
                    )
                    .painter!
                as OfferRingPainter)
            .timeLeft;
    expect(left(), greaterThan(0.9));
    await _frames(tester, lifetime ~/ 2 - const Duration(milliseconds: 886));
    expect(left(), closeTo(0.5, 0.06));
    await _end(tester);
  });

  testWidgets('Accept breathes to the light blue and back in 1.2 s', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _untilSheet(tester);
    final seen = <int>{};
    for (var i = 0; i < 25; i++) {
      seen.add(_barColour(tester).toARGB32());
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(seen.length, greaterThan(5));
    expect(seen, contains(0xFF0099FF));
    expect(seen, contains(0xFF55BCFF));
    await _end(tester);
  });

  testWidgets('no touch counts in the first 0.4 s, none elsewhere accepts', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _untilSheet(tester);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 450));
    // Up, just now: neither Accept nor the × answers.
    await tester.tapAt(tester.getCenter(_accept));
    await tester.tapAt(tester.getCenter(find.byKey(_hide)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AcceptRide), findsNothing);
    expect(_down(tester), 0);
    await tester.pump(const Duration(milliseconds: 150));
    // The details are no Accept.
    for (final key in const [
      'exclusive-fare',
      'exclusive-pickup',
      'exclusive-lead',
      'exclusive-timer',
    ]) {
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _frames(tester, const Duration(milliseconds: 600));
    expect(find.byType(AcceptRide), findsNothing);
    expect(find.byKey(_card), findsOneWidget);
    // The bar's lowest edge is Accept too.
    await tester.tapAt(const Offset(12, 808));
    await _frames(tester, const Duration(milliseconds: 800));
    expect(find.byType(AcceptRide), findsOneWidget);
    await _end(tester);
  });

  testWidgets('the round buttons go away with the offer and come back; '
      'Safety stays above the sheet', (tester) async {
    await _pumpHome(tester);
    final safety = find.byKey(const ValueKey<String>('home-safety-button'));
    final search = find.byKey(const ValueKey<String>('destination-mode-open'));
    expect(safety, findsOneWidget);
    expect(search, findsOneWidget);
    await _untilUp(tester);
    await _frames(tester, const Duration(milliseconds: 900));
    expect(search, findsNothing);
    expect(safety, findsOneWidget);
    expect(
      tester.getRect(safety).bottom,
      lessThanOrEqualTo(tester.getRect(find.byKey(_card)).top),
    );
    expect(safety.hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-island')), findsOneWidget);
    await tester.tap(find.byKey(_hide));
    await _frames(tester, const Duration(milliseconds: 1200));
    expect(safety, findsOneWidget);
    expect(search, findsOneWidget);
    await _end(tester);
  });

  testWidgets('the island says "Exclusive · Pickup 3 min"', (tester) async {
    await _pumpHome(tester);
    await _untilSheet(tester);
    final face = find.byKey(const ValueKey<String>('island-exclusive'));
    // Once "Exclusive ride" has passed.
    for (var i = 0; i < 80 && face.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final span = tester.widget<Text>(face).textSpan!;
    expect(span.toPlainText(), 'Exclusive · Pickup 3 min');
    final parts = (span as TextSpan).children!.cast<TextSpan>();
    expect(parts.first.style!.color, HomeIslandLook.ink);
    expect(parts.first.style!.fontWeight, FontWeight.w700);
    expect(parts.last.style!.color, HomeIslandLook.grey);
    expect(
      find.byKey(const ValueKey<String>('island-exclusive-icon')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<HomeTopSurface>(
            find.byKey(const ValueKey<String>('home-island')),
          )
          .ring,
      const Color(0xFF058CFF),
    );
    await _end(tester);
  });

  testWidgets('tapping the bar accepts the offer', (tester) async {
    await _pumpHome(tester);
    await _untilUp(tester);
    await tester.tap(_accept);
    await _frames(tester, const Duration(milliseconds: 800));
    final trip = tester.widget<AcceptRide>(find.byType(AcceptRide));
    expect(trip.matchedVia, 'Exclusive offer');
    expect(trip.riderName, 'Nils');
    await _end(tester);
  });

  testWidgets('the ×: the sheet waits for the route, then slides', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _untilUp(tester);
    await tester.tap(find.byKey(_hide));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 100));
    // The route fades first; the sheet stays put meanwhile.
    expect(_down(tester), 0);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_down(tester), inExclusiveRange(0, 1));
    await _frames(tester, const Duration(milliseconds: 600));
    // Home is normal again.
    expect(find.byKey(_card), findsNothing);
    expect(_accept, findsNothing);
    expect(find.byKey(const ValueKey<String>('radar-online')), findsOneWidget);
    expect(find.byType(AcceptRide), findsNothing);
    await _end(tester);
  });

  testWidgets('when the time runs out it leaves the same way', (tester) async {
    await _pumpHome(tester);
    await _untilSheet(tester);
    final lifetime = DriverOfferRules.current.exclusiveAcceptTime;
    await _frames(tester, lifetime + const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 150));
    // Leaving: still drawn, on its way down.
    expect(find.byKey(_card), findsOneWidget);
    expect(_down(tester), inExclusiveRange(0, 1));
    await _frames(tester, const Duration(milliseconds: 700));
    expect(find.byKey(_card), findsNothing);
    expect(_accept, findsNothing);
    await _end(tester);
  });

  testWidgets('reduced motion: the sheet is just there, and just goes', (
    tester,
  ) async {
    await _pumpHome(tester, reduceMotion: true);
    await _untilSheet(tester);
    await tester.pump();
    expect(_down(tester), 0);
    // Accept stands still.
    for (var i = 0; i < 6; i++) {
      expect(_barColour(tester), const Color(0xFF0099FF));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(_hide));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_card), findsNothing);
    await _end(tester);
  });
}
