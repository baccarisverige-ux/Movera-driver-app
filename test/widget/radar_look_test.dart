// The Radar trip on Home and the Radar list beside their approved pictures
// (owner 24 Dec): places, the Match animation, one Match at a time, small
// phones, large text and the three languages. With TOP_SHOTS a folder gets
// the pictures.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/radar_offer_deck.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/offer_sheet.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:movera/core/admin/driver_home_admin_content.dart';

import 'home_top_harness.dart';

RideOffer _offer(
  String id, {
  String category = 'Comfort',
  int fare = 17135,
  bool cash = true,
  bool way = false,
  String pickup = 'Storgatan 16, 111 20 Stockholm',
  String area = 'Solna',
  double lat = 59.3335,
}) => RideOffer(
  id: id,
  category: category,
  fare: Money(minorUnits: fare, currency: 'SEK'),
  rating: '4.9',
  driverEarnings: Money(minorUnits: fare * 3 ~/ 4, currency: 'SEK'),
  payment: cash ? 'Cash' : 'Card',
  pickupMinutes: 4,
  pickupKm: 1.2,
  tripMinutes: 16,
  tripKm: 7.8,
  pickup: pickup,
  dropoff: 'Parkvägen 3, 169 70 $area',
  pickupPosition: GeoPoint(lat, 18.0610),
  dropoffPosition: const GeoPoint(59.3428, 18.0475),
  isNearby: true,
  followsDestination: way,
);

final _all = [
  _offer('a'),
  _offer(
    'b',
    category: 'Movera',
    fare: 12560,
    cash: false,
    way: true,
    pickup: 'Hamngatan 72, Stockholm',
    area: 'Liljeholmen',
    lat: 59.3300,
  ),
  _offer('c', category: 'Comfort', fare: 28333, area: 'Bromma', lat: 59.33),
];

class _Dispatch implements DispatchRepository {
  _Dispatch(this.now);

  List<RideOffer> now;
  final updates = StreamController<List<RideOffer>>.broadcast();
  final claims = <String, Completer<ClaimResult>>{};

  void publish(List<RideOffer> offers) => updates.add(now = offers);

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) async* {
    yield now;
    yield* updates.stream;
  }

  @override
  Future<ClaimResult> claimOffer(String id) =>
      (claims[id] = Completer<ClaimResult>()).future;
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;
  @override
  Stream<OfferWithdrawal> watchWithdrawals() => const Stream.empty();
  @override
  Stream<List<RideOffer>> watchNextTripOffers() => const Stream.empty();
  @override
  Stream<ReservationRequestPreview> watchAssignments() => const Stream.empty();
  @override
  void refreshOffers() {}
  @override
  void releaseReservation(String reservationId) {}
}

Finder _key(String key) => find.byKey(ValueKey<String>(key));

VoidCallback? _tapOf(WidgetTester tester, String key) =>
    tester.widget<GestureDetector>(_key(key)).onTap;

Color _barOf(WidgetTester tester, String id) => tester
    .widget<ColoredBox>(
      find.descendant(
        of: _key('radar-match-$id'),
        matching: _key('offer-action-bar'),
      ),
    )
    .color;

Finder _on(String id, String text) =>
    find.descendant(of: _key('radar-match-$id'), matching: find.text(text));

Future<void> _shot(WidgetTester tester, String name) async {
  if (topShots.isEmpty) return;
  final shot = tester.renderObject<RenderRepaintBoundary>(_key('shot'));
  await tester.runAsync(() async {
    final image = await shot.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<_Dispatch> _home(WidgetTester tester, {bool still = false}) async {
  final dispatch = _Dispatch(_all);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await pumpTop(
    tester,
    bottom: 34,
    home: DriverHome(dispatchRepository: dispatch),
  );
  await tester.tap(_key('trip-radar-touch-target'));
  for (var i = 0; i < 300 && _key('radar-home-deck').evaluate().isEmpty; i++) {
    await topFrames(tester, 1);
  }
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await topFrames(tester, 12);
  // They come one after the other; the demo gives the third away 4 s later.
  for (
    var i = 0;
    i < 150 && _key('radar-offer-card-c').evaluate().isEmpty;
    i++
  ) {
    await topFrames(tester, 1);
  }
  await topFrames(tester, 5);
  return dispatch;
}

Future<_Dispatch> _list(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'en',
  ValueChanged<bool>? onClose,
}) async {
  final dispatch = _Dispatch(_all);
  await pumpTop(
    tester,
    size: size,
    top: size.width > 400 ? 62 : 20,
    bottom: size.width > 400 ? 34 : 0,
    text: text,
    language: language,
    settle: 8,
    home: RideRequests(
      dispatchRepository: dispatch,
      onCloseRides: onClose ?? (_) {},
    ),
  );
  return dispatch;
}

/// The phone's Reduce motion. Flutter then runs a usual animation at 5 % of
/// its time, so what must be read or waited for has to keep its own.
void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  // The approved picture has 3 cards: admin's Radar cards over the map
  // (Dispatch › Modes, `offers.radarApp.popup`) are 2 by default.
  setUp(
    () => DriverOfferRules.current = const DriverOfferRules(
      radarApp: RadarAppLimits(popup: 3),
    ),
  );
  tearDown(() => DriverOfferRules.current = const DriverOfferRules());

  void at(String what, double drawn, double value) =>
      expect(value, closeTo(drawn / 3, 1.5), reason: what);

  testWidgets('Radar trip on Home: places as in the approved picture', (
    tester,
  ) async {
    await _home(tester);
    await _shot(tester, 'radar-home');
    final sheet = tester.getRect(_key('radar-offer-card-a'));
    expect(sheet.left, 0);
    expect(sheet.width, 402);
    expect(sheet.bottom, 874);
    at('sheet', 1778, sheet.top);
    at('Match', 2358, tester.getRect(_key('radar-match-a')).top);
    final second = tester.getRect(_key('radar-offer-card-b'));
    final third = tester.getRect(_key('radar-offer-card-c'));
    expect(sheet.top - second.top, closeTo(12, 1));
    expect(sheet.top - third.top, closeTo(24, 1));
    expect(second.left, closeTo(14, 1));
    expect(third.left, closeTo(27, 1));
    // Away while trips show, as in the picture.
    for (final key in [
      'driver-location-zoom',
      'home-safety-button',
      'radar-route-a',
    ]) {
      expect(_key(key), findsNothing, reason: key);
    }
    expect(_key('trip-radar-touch-target').hitTestable(), findsNothing);
    expect(find.text('3 offers · radar'), findsOneWidget);
    await endTop(tester);
  });

  testWidgets('the front trip draws its own route, and the next one its own', (
    tester,
  ) async {
    await _home(tester);
    LatLng? pickup() {
      final map = tester.widget<CustomGoogleMap>(find.byType(CustomGoogleMap));
      return map.markers
          ?.where((m) => m.markerId.value == 'radar_pickup')
          .firstOrNull
          ?.position;
    }

    Future<void> settled() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await topFrames(tester, 3);
      }
    }

    await settled();
    expect(pickup()?.latitude, 59.3335);
    await tester.drag(_key('radar-offer-card-a'), const Offset(-260, 0));
    await topFrames(tester, 8);
    await settled();
    expect(pickup()?.latitude, 59.3300);
    await endTop(tester);
  });

  for (final still in [false, true]) {
    testWidgets('no touch counts in the first 0.4 s after the sheet is up'
        '${still ? ', reduced motion' : ''}', (tester) async {
      if (still) _reduceMotion(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: RadarDeckRise(
            child: RadarOfferCard(
              offer: const RadarOfferView(
                id: 'x',
                category: 'Comfort',
                payment: 'Card',
                rating: '4.9',
                fare: '1,00 kr',
                pickupMinutes: 1,
                pickupKm: 1,
                tripMinutes: 1,
                tripKm: 1,
                pickup: 'A, B',
                dropoff: 'C, D',
              ),
              onMatch: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 750));
      expect(_key('radar-match-x').hitTestable(), findsNothing);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump();
      expect(_key('radar-match-x').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('Match on Home: a turning circle, one claim, then the ride', (
    tester,
  ) async {
    final dispatch = await _home(tester);
    await tester.tap(_key('radar-match-a'));
    await tester.pump();
    await topFrames(tester, 4);
    await _shot(tester, 'radar-home-asking');
    expect(_key('offer-bar-turning'), findsOneWidget);
    expect(dispatch.claims.keys, ['a']);
    // Locked: no second Match, no x, no swipe to another trip's Match.
    expect(_tapOf(tester, 'radar-match-a'), isNull);
    expect(_tapOf(tester, 'radar-match-b'), isNull);
    expect(_barOf(tester, 'b'), OfferLook.waits);
    for (final x in tester.widgetList<GestureDetector>(
      _key('radar-offer-close'),
    )) {
      expect(x.onTap, isNull);
    }
    expect(_key('radar-offer-card-a').hitTestable(), findsNothing);
    dispatch.claims['a']!.complete(ClaimResult.success(_all.first));
    await topFrames(tester, 15);
    expect(find.byType(AcceptRide), findsOneWidget);
    await endTop(tester);
  });

  testWidgets('a lost Match on Home says so in grey, then the trip leaves', (
    tester,
  ) async {
    final dispatch = await _home(tester);
    await tester.tap(_key('radar-match-a'));
    await tester.pump();
    dispatch.claims['a']!.complete(const ClaimResult.alreadyClaimed());
    await topFrames(tester, 6);
    await _shot(tester, 'radar-home-gone');
    expect(_on('a', 'Not available'), findsOneWidget);
    expect(_barOf(tester, 'a'), OfferLook.gone);
    await topFrames(tester, 35);
    expect(_key('radar-offer-card-a'), findsNothing);
    expect(_key('radar-offer-card-b'), findsOneWidget);
    await endTop(tester);
  });

  testWidgets('the Radar list: places as in the approved picture', (
    tester,
  ) async {
    await _list(tester);
    await _shot(tester, 'list');
    final first = tester.getRect(_key('radar-offer-card-a'));
    final second = tester.getRect(_key('radar-offer-card-b'));
    at('first', 474, first.top);
    at('height', 752, first.height);
    expect(first.left, 0);
    expect(first.width, 402);
    // Directly on each other.
    expect(second.top, closeTo(first.bottom, .1));
    at('Match', 474 + 576, tester.getRect(_key('radar-match-a')).top);
    at('Match', 169, tester.getRect(_key('radar-match-a')).height);
    expect(find.text('3 offers'), findsOneWidget);
    // Still: only the front trip on Home breathes.
    final before = _barOf(tester, 'a');
    await tester.pump(const Duration(milliseconds: 300));
    expect(_barOf(tester, 'a'), before);
    await endTop(tester);
  });

  testWidgets('two trips touched at once: one claim, the rest waits', (
    tester,
  ) async {
    final dispatch = await _list(tester);
    final one = await tester.startGesture(
      tester.getCenter(_key('radar-match-a')),
    );
    final two = await tester.startGesture(
      tester.getCenter(_key('radar-match-b')),
      pointer: 9,
    );
    await one.up();
    await two.up();
    await topFrames(tester, 5);
    await _shot(tester, 'list-asking');
    expect(dispatch.claims, hasLength(1));
    expect(_key('offer-bar-turning'), findsOneWidget);
    final asked = dispatch.claims.keys.single;
    final other = asked == 'a' ? 'b' : 'a';
    expect(_barOf(tester, other), OfferLook.waits);
    for (final id in ['a', 'b']) {
      expect(_tapOf(tester, 'radar-match-$id'), isNull);
      expect(_tapOf(tester, 'radar-offer-dismiss-$id'), isNull);
    }
    // No answer from the server: today's words, never "Not available".
    dispatch.claims[asked]!.complete(const ClaimResult.networkError());
    await topFrames(tester, 5);
    expect(find.text('Not available'), findsNothing);
    await topFrames(tester, 40);
    await endTop(tester);
  });

  testWidgets('won in the list: green with "Matched", then the ride', (
    tester,
  ) async {
    final dispatch = await _list(tester);
    await tester.tap(_key('radar-match-a'));
    await tester.pump(const Duration(milliseconds: 100));
    dispatch.claims['a']!.complete(ClaimResult.success(_all.first));
    await topFrames(tester, 1);
    await tester.pump(const Duration(milliseconds: 380));
    await _shot(tester, 'list-won');
    expect(_on('a', 'Matched'), findsOneWidget);
    expect(_barOf(tester, 'a'), OfferLook.won);
    await topFrames(tester, 10);
    expect(find.byType(AcceptRide), findsOneWidget);
    await endTop(tester);
  });

  testWidgets('taken by someone else in the list: grey, then the next moves '
      'up', (tester) async {
    final dispatch = await _list(tester);
    final place = tester.getRect(_key('radar-offer-card-a')).top;
    dispatch.publish(_all.sublist(1));
    await topFrames(tester, 6);
    await _shot(tester, 'list-gone');
    expect(_on('a', 'Not available'), findsOneWidget);
    expect(_barOf(tester, 'a'), OfferLook.gone);
    expect(_tapOf(tester, 'radar-match-a'), isNull);
    // The others can still be matched.
    expect(_tapOf(tester, 'radar-match-b'), isNotNull);
    await topFrames(tester, 25);
    expect(_key('radar-offer-card-a'), findsNothing);
    expect(tester.getRect(_key('radar-offer-card-b')).top, closeTo(place, .1));
    await endTop(tester);
  });

  testWidgets('reduced motion: words for the circle, nothing slides', (
    tester,
  ) async {
    final dispatch = await _home(tester, still: true);
    final bar = _barOf(tester, 'a');
    await tester.pump(const Duration(milliseconds: 300));
    expect(_barOf(tester, 'a'), bar);
    await tester.tap(_key('radar-match-a'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_key('offer-bar-turning'), findsNothing);
    expect(_on('a', tr.offerMatching), findsOneWidget);
    dispatch.claims['a']!.complete(const ClaimResult.unavailable());
    await topFrames(tester, 40);
    await endTop(tester);
  });

  testWidgets('reduced motion: "Not available" in the list can be read, then '
      'the trip is gone without sliding', (tester) async {
    _reduceMotion(tester);
    final dispatch = await _list(tester);
    final height = tester.getSize(_key('radar-offer-card-a')).height;
    dispatch.publish(_all.sublist(1));
    // Until 1.8 s: whole and in its place.
    for (var i = 0; i < 18; i++) {
      await topFrames(tester, 1);
      expect(
        _on('a', 'Not available').hitTestable(),
        findsOneWidget,
        reason: 'after ${i + 1} x 0.1 s',
      );
      expect(
        tester.getRect(_key('radar-offer-card-b')).top -
            tester.getRect(_key('radar-offer-card-a')).top,
        closeTo(height, .1),
      );
    }
    await topFrames(tester, 15);
    expect(_key('radar-offer-card-a'), findsNothing);
    await endTop(tester);
  });

  testWidgets('reduced motion: "Not available" on Home can be read', (
    tester,
  ) async {
    final dispatch = await _home(tester, still: true);
    await tester.tap(_key('radar-match-a'));
    await tester.pump();
    dispatch.claims['a']!.complete(const ClaimResult.alreadyClaimed());
    await topFrames(tester, 12);
    expect(_on('a', 'Not available'), findsOneWidget);
    await topFrames(tester, 30);
    expect(_key('radar-offer-card-a'), findsNothing);
    await endTop(tester);
  });

  for (final language in ['en', 'fr', 'sv']) {
    for (final size in const [Size(320, 568), Size(402, 874)]) {
      for (final text in [1.0, 2.0]) {
        final name = '$language ${size.width.toInt()} at $text';
        testWidgets('the list, $name', (tester) async {
          final semantics = tester.ensureSemantics();
          final dispatch = await _list(
            tester,
            size: size,
            text: text,
            language: language,
          );
          dispatch.publish([..._all, _offer('d', lat: 59.331)]);
          await topFrames(tester, 5);
          await _shot(
            tester,
            'list-$language-${size.width.toInt()}-${text.toInt()}',
          );
          expect(tester.takeException(), isNull);
          for (final part in ['pickup', 'dropoff']) {
            expect(
              tester
                  .renderObject<RenderParagraph>(
                    find.descendant(
                      of: _key('radar-offer-$part-a-trailing'),
                      matching: find.byType(RichText),
                    ),
                  )
                  .didExceedMaxLines,
              isFalse,
              reason: part,
            );
          }
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          semantics.dispose();
          await endTop(tester);
        });
      }
    }
  }
}
