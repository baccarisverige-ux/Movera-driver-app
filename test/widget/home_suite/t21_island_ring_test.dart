import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';

import '_helpers.dart';

// T21 (owner 27 Dec 16:1x UTC): the blue island ring shows EVERY time an
// offer waits, Exclusive and Radar, ALSO while a message is on the island.
// Before: a passing message hid the Exclusive face and with it its ring
// (home_map_top_island.dart `message == null`), so the ring came and went.

Color? _ring(WidgetTester tester) => tester
    .widget<HomeTopSurface>(find.byKey(const ValueKey<String>('home-island')))
    .ring;

const _blue = HomeIslandShell.offerRing;

Future<void> _online(WidgetTester tester) async {
  await pumpHome(tester, const Size(375, 812));
  IslandMessages.reset();
  await tester.tap(find.text('Go'));
  await tester.pump(const Duration(milliseconds: 1550));
}

/// The sample Exclusive offer is up (it comes 2.3 s after going online).
Future<void> _exclusiveUp(WidgetTester tester) async {
  await _online(tester);
  await tester.pump(const Duration(milliseconds: 2300));
  expect(find.text('79,60 kr'), findsOneWidget);
}

/// The Exclusive offer ran out; the first Radar card is on the deck.
Future<void> _radarUp(WidgetTester tester) async {
  await _exclusiveUp(tester);
  await tester.pump(DriverOfferRules.current.exclusiveAcceptTime);
  await tester.pump(const Duration(milliseconds: 900));
  expect(
    find.byKey(const ValueKey<String>('radar-offer-card-nearby-1')),
    findsOneWidget,
  );
}

Future<void> _message(WidgetTester tester) async {
  IslandMessages.show(const IslandMessage(title: 'Radar online'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.text('Radar online'), findsOneWidget);
}

void main() {
  registerCommonSetUp();

  testWidgets('online, no offer: no ring', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _online(tester);
    expect(_ring(tester), isNull);
    expectNoException(tester);
  });

  testWidgets('an Exclusive offer waits: the ring', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _exclusiveUp(tester);
    expect(_ring(tester), _blue);
    expectNoException(tester);
  });

  testWidgets('an Exclusive offer waits AND a message is on the island: '
      'the ring stays', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _exclusiveUp(tester);
    await _message(tester);
    expect(_ring(tester), _blue);
    // For the whole time the message is up.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      expect(_ring(tester), _blue, reason: 'at ${(i + 1) * 200} ms');
    }
    expectNoException(tester);
  });

  testWidgets('a Radar offer waits AND a message is on the island: '
      'the ring stays', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _radarUp(tester);
    expect(_ring(tester), _blue);
    await _message(tester);
    expect(_ring(tester), _blue);
    expectNoException(tester);
  });

  testWidgets('a message alone (no offer): no ring', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _online(tester);
    await _message(tester);
    expect(_ring(tester), isNull);
    expectNoException(tester);
  });
}
