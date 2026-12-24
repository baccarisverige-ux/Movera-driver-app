import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/claim_lock.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/ride%20requests/radar_list_offer.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';

import 'design_pages_harness.dart';

// The Radar list in the new design (approved picture wlist12, 24 Dec):
// the white top with "Live", the number of offers and "2 new", then the
// offers edge to edge with the Match bar and a black line under each.

RideOffer _offer(
  String id, {
  required int fare,
  String category = 'Movera',
  String rating = '4.8',
  int minutes = 6,
  double km = 2.1,
  int tripMinutes = 11,
  double tripKm = 4.6,
  String payment = 'Card',
  bool way = false,
}) => RideOffer(
  id: id,
  category: category,
  fare: Money(minorUnits: fare, currency: 'SEK'),
  driverEarnings: Money(minorUnits: fare, currency: 'SEK'),
  rating: rating,
  pickupMinutes: minutes,
  pickupKm: km,
  tripMinutes: tripMinutes,
  tripKm: tripKm,
  pickup: 'Testgatan $minutes, Stockholm',
  dropoff: 'Slutgatan 1, Teststad',
  pickupPosition: const GeoPoint(59.3279, 18.0615),
  dropoffPosition: const GeoPoint(59.3326, 18.0649),
  isNearby: true,
  followsDestination: way,
  payment: payment,
);

final _four = [
  _offer('a', fare: 9420, minutes: 1, km: 1),
  _offer(
    'b',
    fare: 12851,
    category: 'Comfort',
    rating: '4.9',
    minutes: 4,
    km: 1.2,
    payment: 'Cash',
  ),
  _offer('c', fare: 21200, minutes: 9, km: 3.4, payment: 'Cash'),
  _offer('d', fare: 15000, minutes: 12, km: 5),
];

class _Dispatch implements DispatchRepository {
  _Dispatch(this.first);

  final List<RideOffer> first;
  final nearby = StreamController<List<RideOffer>>.broadcast();
  final withdrawals = StreamController<OfferWithdrawal>.broadcast();
  final asked = <String>[];
  final answers = <Completer<ClaimResult>>[];
  int refreshed = 0;

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) async* {
    yield first;
    yield* nearby.stream;
  }

  @override
  Stream<OfferWithdrawal> watchWithdrawals() => withdrawals.stream;

  @override
  Future<ClaimResult> claimOffer(String offerId) {
    asked.add(offerId);
    answers.add(Completer<ClaimResult>());
    return answers.last.future;
  }

  @override
  void refreshOffers() => refreshed++;

  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<GlobalKey> _show(
  WidgetTester t,
  _Dispatch dispatch, {
  void Function(bool)? onClose,
  bool destination = false,
}) async {
  await loadDesignFonts();
  await (FontLoader('Inter')..addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/inter/Inter-700.ttf').readAsBytesSync(),
          ),
        ),
      ))
      .load();
  final key = await pumpDesignPage(
    t,
    RideRequests(
      dispatchRepository: dispatch,
      onCloseRides: onClose ?? (_) {},
      destinationModeActive: destination,
      destinationAddress: destination ? 'Slutgatan 1, Teststad' : null,
      followsDestination: (offer) => offer.id == 'a',
    ),
  );
  await t.pump();
  return key;
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 4));
}

void main() {
  testWidgets('the list as in the approved picture', (t) async {
    final dispatch = _Dispatch(_four);
    final key = await _show(t, dispatch, destination: true);
    dispatch.nearby.add([
      ..._four,
      _offer('e', fare: 100),
      _offer('f', fare: 100),
    ]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('4 offers'), findsOneWidget);
    expect(find.text('2 new'), findsOneWidget);

    // Edge to edge, directly on each other, a line of 7/3 pt under each.
    final a = t.getRect(_key('radar-offer-card-a'));
    final b = t.getRect(_key('radar-offer-card-b'));
    expect((a.left, a.right), (0, 393));
    expect(b.top, a.bottom);
    final bar = t.getRect(_key('radar-match-a'));
    expect((bar.left, bar.right), (0, 393));
    expect(bar.height, closeTo(176 / 3, .5));
    expect(a.bottom - bar.bottom, closeTo(7 / 3, .01));
    expect(a.height, closeTo(752 / 3, 2.5));
    // Nothing that is not there today.
    expect(find.textContaining(' of 4'), findsNothing);
    await designShot(t, key, 'radar_list_way');
    await _end(t);
  });

  testWidgets('picture without a destination, and the top of the page', (
    t,
  ) async {
    final dispatch = _Dispatch(_four);
    final key = await _show(t, dispatch);
    dispatch.nearby.add([
      ..._four,
      _offer('e', fare: 100),
      _offer('f', fare: 100),
    ]);
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    // The list starts 474 px of 1206 down.
    expect(
      t.getRect(_key('radar-offer-card-a')).top,
      closeTo(474 / 3.069, 1.5),
    );
    await designShot(t, key, 'radar_list');
    await _end(t);
  });

  testWidgets('back, 2 new and × do what they did', (t) async {
    final dispatch = _Dispatch(_four);
    final closed = <bool>[];
    await _show(t, dispatch, onClose: closed.add);
    expect(_key('radar-refresh-new'), findsNothing);
    dispatch.nearby.add([..._four, _offer('e', fare: 100, km: .5)]);
    await t.pump();
    expect(_key('radar-offer-card-e'), findsNothing);
    await t.tap(_key('radar-refresh-new'));
    await t.pump();
    expect(dispatch.refreshed, 1);
    expect(_key('radar-offer-card-e'), findsOneWidget);
    expect(find.text('5 offers'), findsOneWidget);
    expect(_key('radar-refresh-new'), findsNothing);

    await t.tap(_key('radar-offer-dismiss-e'));
    await t.pump();
    expect(_key('radar-offer-card-e'), findsNothing);
    expect(find.text('4 offers'), findsOneWidget);

    await t.tap(find.byTooltip('Back'));
    expect(closed, [true]);
    await _end(t);
  });

  testWidgets('one Match at a time: two touched at once is one claim', (
    t,
  ) async {
    final dispatch = _Dispatch(_four);
    final key = await _show(t, dispatch);
    final first = await t.startGesture(t.getCenter(_key('radar-match-a')));
    final second = await t.startGesture(t.getCenter(_key('radar-match-b')));
    await first.up();
    await second.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    expect(dispatch.asked, ['a']);
    expect(find.text('Matching trip'), findsOneWidget);
    // The × of every offer takes no touch either.
    await t.tap(_key('radar-offer-dismiss-b'), warnIfMissed: false);
    await t.pump();
    expect(_key('radar-offer-card-b'), findsOneWidget);
    await designShot(t, key, 'radar_list_matching');

    // No answer from the server: today's own words, and all is free again.
    dispatch.answers.single.complete(const ClaimResult.networkError());
    await t.pump();
    expect(find.text('Could not match trip. Try again.'), findsOneWidget);
    expect(find.text('Not available'), findsNothing);
    await t.pump(const Duration(seconds: 3));
    await t.tap(_key('radar-match-b'));
    await t.pump();
    expect(dispatch.asked, ['a', 'b']);
    await _end(t);
  });

  testWidgets('a Match asked from Home locks the list too', (t) async {
    final dispatch = _Dispatch(_four);
    await _show(t, dispatch);
    ClaimLock.set(true);
    addTearDown(() => ClaimLock.set(false));
    await t.pump();
    await t.tap(_key('radar-match-a'));
    await t.pump();
    expect(dispatch.asked, isEmpty);
    ClaimLock.set(false);
    await t.pump();
    await t.tap(_key('radar-match-a'));
    await t.pump();
    expect(dispatch.asked, ['a']);
    await _end(t);
  });

  testWidgets('taken by another driver: it says so, then leaves and the next '
      'moves up', (t) async {
    final dispatch = _Dispatch(_four);
    final key = await _show(t, dispatch);
    dispatch.nearby.add(_four.sublist(1));
    await t.pump();
    final full = t.getRect(_key('radar-offer-card-a')).top;
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.text('3 offers'), findsOneWidget);
    final under = t.getRect(_key('radar-offer-card-b')).top;
    await designShot(t, key, 'radar_list_gone');
    await t.pump(const Duration(milliseconds: 300));
    expect(t.getRect(_key('radar-offer-card-b')).top, lessThan(under));
    await t.pump(const Duration(milliseconds: 600));
    expect(t.getRect(_key('radar-offer-card-b')).top, closeTo(full, .5));
    await t.pump(const Duration(milliseconds: 800));
    expect(_key('radar-offer-card-a'), findsNothing);
    await _end(t);
  });

  testWidgets('reduced motion: nothing slides', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final dispatch = _Dispatch(_four);
    await _show(t, dispatch);
    dispatch.nearby.add(_four.sublist(1));
    await t.pump();
    // One of no height counts as off the screen.
    final leaving = find.byType(RadarListLeaving, skipOffstage: false).first;
    final height = t.getSize(leaving).height;
    final seen = <double>{};
    for (var i = 0; i < 25; i++) {
      seen.add(t.getSize(leaving).height);
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(seen, {height, 0.0});
    await _end(t);
  });

  testWidgets('no trips near: the same words on the grey page', (t) async {
    final key = await _show(t, _Dispatch(const []));
    expect(find.text('0 offers'), findsOneWidget);
    expect(_key('radar-refresh-new'), findsNothing);
    await designShot(t, key, 'radar_list_empty');
    await _end(t);
  });

  testWidgets('every touch area is 44 pt or more', (t) async {
    final dispatch = _Dispatch(_four);
    await _show(t, dispatch);
    dispatch.nearby.add([..._four, _offer('e', fare: 100)]);
    await t.pump();
    for (final key in [
      'radar-refresh-new',
      'radar-offer-dismiss-a',
      'radar-match-a',
    ]) {
      final size = t.getSize(_key(key));
      expect(size.height, greaterThanOrEqualTo(44), reason: key);
      expect(size.width, greaterThanOrEqualTo(44), reason: key);
    }
    await _end(t);
  });
}
