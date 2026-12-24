// The owner's approved Collect cash page (24 December 2026, wcash1.png), on
// the real ride page: its places against the picture (402 x 874), and every
// state with its own buttons. `RIDE_SHOTS` writes the pictures.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show endTop, topFrames;

Money _kr(int minor) => Money(minorUnits: minor, currency: 'SEK');

typedef _Open = Future<bool> Function(BuildContext);

const _amount = '244,00 kr';
Future<bool> _plain(BuildContext c) =>
    showCashCollectSheet(c, fare: _amount, cash: _amount, riderName: 'Anna');

final Map<String, _Open> _states = {
  'normal': _plain,
  'rider-ended': (c) => showCashCollectSheet(
    c,
    fare: _amount,
    cash: _amount,
    riderName: 'Anna',
    riderEnded: true,
  ),
  'driver-ended-early': (c) => showCashCollectSheet(
    c,
    fare: _amount,
    cash: _amount,
    riderName: 'Anna',
    driverEnded: true,
    earlyEndNote: tr.g8PricedForDriven,
  ),
  'paid-by-card': (c) => showCashCollectSheet(
    c,
    fare: _amount,
    cash: _amount,
    riderName: 'Anna',
    paidByCard: true,
  ),
  'price-recalculated': (c) => showCashCollectSheet(
    c,
    fare: _amount,
    cash: _amount,
    riderName: 'Anna',
    recalculated: true,
    earlyEndNote: '${tr.arrivedFarWarning('25,6 km')}\n${tr.g8PricedForDriven}',
  ),
  'offline': (c) => showCashCollectSheet(
    c,
    fare: _amount,
    cash: _amount,
    riderName: 'Anna',
    offline: true,
  ),
  'movera-credit': (c) => showCashCollectSheet(
    c,
    fare: '224,00 kr',
    cash: _amount,
    riderName: 'Anna',
    moveraCredit: _kr(3600),
    fullFare: _kr(28000),
    tripId: 't1',
  ),
  'taximeter': (c) => showCashCollectSheet(
    c,
    fare: '224,00 kr',
    cash: _amount,
    riderName: 'Anna',
    moveraCredit: _kr(3600),
    fullFare: _kr(28000),
    taximeter: TaximeterSplit(
      fixedPrice: _kr(28000),
      collectFromRider: _kr(24400),
      moveraPart: _kr(3600),
      isFinal: true,
    ),
    tripId: 't1',
  ),
};

Future<bool?> Function() _show(WidgetTester t, _Open open) {
  bool? answer;
  unawaited(open(t.element(find.byType(AcceptRide))).then((v) => answer = v));
  return () async => answer;
}

Future<void> _ride(
  WidgetTester t, {
  Size size = const Size(402, 874),
  double text = 1,
  String language = 'en',
}) async {
  await pumpSheet(
    t,
    (_) => sheetRide(stage: ActiveRideStage.onTrip, justAccepted: false),
    size: size,
    top: size.height < 700 ? 20 : 59,
    bottom: size.height < 700 ? 0 : 34,
    text: text,
    language: language,
  );
  await topFrames(t, 5);
}

void main() {
  testWidgets('the places and colours of the approved picture', (t) async {
    await _ride(t);
    _show(t, _plain);
    await topFrames(t, 12);
    Rect at(String key) => t.getRect(byKey(key));
    void near(String what, double now, double drawn) =>
        expect(now, closeTo(drawn, 2), reason: what);

    near('top of the sheet', at('cash-collect-sheet').top, 455);
    expect(at('cash-collect-sheet').width, 402);
    expect(at('cash-collect-title').center.dx, closeTo(201, 1));
    final card = at('cash-collect-case');
    near('card, left', card.left, 20);
    near('card, right', card.right, 382);
    near('card, top', card.top, 581);
    near('card, bottom', card.bottom, 703);
    final icon = at('cash-collect-icon');
    near('icon, left', icon.left, 38);
    expect(icon.size, const Size(70, 70));
    near('amount, left', at('cash-collect-amount').left, 126);
    expect(at('cash-collect-subtitle').center.dx, closeTo(201, 1));
    final notYet = at('cash-not-yet'), finish = at('cash-complete-ride');
    near('Not yet, left', notYet.left, 16);
    near('Not yet, right', notYet.right, 135);
    near('Finish ride, left', finish.left, 147);
    near('Finish ride, right', finish.right, 386);
    for (final button in [notYet, finish]) {
      near('buttons, top', button.top, 782);
      expect(button.height, 50);
    }
    Color? fill(String key) => t
        .widget<FilledButton>(
          find.descendant(of: byKey(key), matching: find.byType(FilledButton)),
        )
        .style!
        .backgroundColor!
        .resolve({});
    expect(fill('cash-not-yet'), const Color(0xFFEFF0F5));
    expect(fill('cash-complete-ride'), const Color(0xFF058CFF));
    expect(find.text('Collect in cash'), findsOneWidget);
    await endTop(t);
  });

  for (final MapEntry(key: name, value: open) in _states.entries) {
    testWidgets('$name: whole, and its buttons answer', (t) async {
      if (rideShots.isNotEmpty) debugDisableShadows = false;
      await _ride(t);
      final answer = _show(t, open);
      await topFrames(t, 12);
      await shoot(t, name);
      debugDisableShadows = true;
      expect(t.takeException(), isNull);
      final ended = name.contains('ended');
      expect(byKey('cash-not-yet'), ended ? findsNothing : findsOneWidget);
      final finish = t.getRect(byKey('cash-complete-ride').hitTestable());
      expect(finish.right, 386);
      expect(finish.left, ended ? 16 : closeTo(147, 2));
      expect(
        find.descendant(
          of: byKey('cash-complete-ride'),
          matching: find.text(ended ? 'Continue' : 'Finish ride'),
        ),
        findsOneWidget,
      );
      final card = byKey('cash-collect-case');
      expect(card, name == 'paid-by-card' ? findsNothing : findsOneWidget);
      if (name != 'paid-by-card') {
        // The amount is in sight without scrolling.
        final view = t.getRect(byKey('cash-collect-scroll'));
        expect(t.getRect(card).bottom, lessThanOrEqualTo(view.bottom + .5));
        expect(t.getRect(card).top, greaterThanOrEqualTo(view.top));
      }
      if (!ended) {
        await t.tap(byKey('cash-not-yet'));
        await topFrames(t, 8);
        expect(await answer(), isFalse);
      } else {
        await t.tap(byKey('cash-complete-ride'));
        await topFrames(t, 8);
        expect(await answer(), isTrue);
      }
      await endTop(t);
    });
  }

  for (final (size, text, language) in const [
    (Size(320, 568), 1.0, 'fr'),
    (Size(320, 568), 2.0, 'sv'),
    (Size(320, 568), 3.12, 'fr'),
    (Size(402, 874), 2.0, 'en'),
    (Size(402, 874), 3.12, 'sv'),
  ]) {
    final name = 'text-$text-${size.width.toInt()}-$language';
    testWidgets('$name: the amount and both buttons in sight', (t) async {
      if (rideShots.isNotEmpty) debugDisableShadows = false;
      await _ride(t, size: size, text: text, language: language);
      while (t.takeException() != null) {}
      _show(t, _plain);
      await topFrames(t, 12);
      await shoot(t, name);
      debugDisableShadows = true;
      expect(t.takeException(), isNull);
      final view = t.getRect(byKey('cash-collect-scroll'));
      final card = t.getRect(byKey('cash-collect-case'));
      expect(card.top, greaterThanOrEqualTo(view.top));
      expect(card.bottom, lessThanOrEqualTo(view.bottom + .5));
      expect(byKey('cash-not-yet').hitTestable(), findsOneWidget);
      expect(byKey('cash-complete-ride').hitTestable(), findsOneWidget);
      await endTop(t);
    });
  }
}
