import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/push/push_platform.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/open_trip_screens.dart';
import 'package:movera/presentation/common/chat/chat.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';

import '../s6/s6_harness.dart';

/// A new chat message while the app was away (push kind `trip_message`,
/// link `movera-driver://trips/{tripId}`, which an older app opens as the
/// ride): the tap opened the ride, and nothing there showed the message.
/// It opens the ride's chat.
void main() {
  tearDown(OpenTripScreens.reset);

  Future<Harness> ride(WidgetTester tester) async {
    final h = Harness(tester);
    for (final s in const ['accepted', 'driver_to_pickup']) {
      h.server.change(s, send: false);
    }
    await h.rides.save(savedTrip(ActiveRideStage.headingToPickup));
    return h;
  }

  testWidgets('the ride is open: its chat opens, once', (tester) async {
    final h = await ride(tester);
    await h.openHome();
    await h.frames(const Duration(seconds: 2));
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(openTripPush(tripId, chat: true), isTrue);
    await h.frames(const Duration(seconds: 3));
    expect(find.byType(Chat), findsOneWidget);

    // A second notice, tapped while the chat is open.
    expect(openTripPush(tripId, chat: true), isTrue);
    await h.frames(const Duration(seconds: 3));
    expect(find.byType(Chat, skipOffstage: false), findsOneWidget);
    await h.leave();
  });

  testWidgets('a menu page covers the ride: it closes, the chat opens', (
    tester,
  ) async {
    final h = await ride(tester);
    await h.openHome();
    await h.frames(const Duration(seconds: 2));
    unawaited(
      Navigator.of(tester.element(find.byType(AcceptRide))).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('menu page')),
        ),
      ),
    );
    await h.frames(const Duration(seconds: 1));
    expect(find.text('menu page'), findsOneWidget);
    openTripPush(tripId, chat: true);
    await h.frames(const Duration(seconds: 3));
    expect(find.text('menu page'), findsNothing);
    expect(find.byType(Chat), findsOneWidget);
    await h.leave();
  });

  testWidgets('the tap started the app: the chat opens when Home has brought '
      'the ride back', (tester) async {
    final h = await ride(tester);
    // main.dart hands the tap over before the ride's screen is up.
    expect(openTripPush(tripId, activeTripId: tripId, chat: true), isTrue);
    await h.openHome();
    await h.frames(const Duration(seconds: 4));
    expect(find.byType(Chat), findsOneWidget);
    // Back leads to the ride, and the chat does not open again.
    Navigator.of(tester.element(find.byType(Chat))).pop();
    await h.frames(const Duration(seconds: 2));
    expect(find.byType(Chat), findsNothing);
    expect(find.byType(AcceptRide), findsOneWidget);
    await h.leave();
  });

  testWidgets('another ride\'s message, or a push that is no message: no '
      'chat', (tester) async {
    final h = await ride(tester);
    await h.openHome();
    await h.frames(const Duration(seconds: 2));
    expect(
      openTripPush('trp_other', activeTripId: tripId, chat: true),
      isFalse,
    );
    expect(openTripPush(tripId), isTrue);
    await h.frames(const Duration(seconds: 2));
    expect(find.byType(Chat), findsNothing);
    await h.leave();
  });

  test('only a new message gets the chat link', () {
    PushOpen tap(String? link, Object? kind) => PushOpen(
      notificationId: 'n1',
      deepLink: PushOpen.linkOf(link, kind: kind),
    );
    const trip = 'movera-driver://trips/t%201';
    expect(tap(trip, 'trip_message').chatTripId, 't 1');
    expect(tap(trip, 'trip_message').routeChangeTripId, isNull);
    for (final kind in const ['route_change', 'ride_check', null]) {
      expect(tap(trip, kind).chatTripId, isNull);
      expect(tap(trip, kind).routeChangeTripId, 't 1');
    }
    expect(tap(null, 'trip_message').chatTripId, isNull);
    expect(
      tap('movera-driver://trips/t1/call', 'trip_message').callTripId,
      't1',
    );
  });

  testWidgets('it comes while the app is in front: no sound of its own', (
    tester,
  ) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in const [
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    ForegroundNotices.instance.received({'kind': 'trip_message'});
    await tester.pump(const Duration(seconds: 1));
    expect(calls, isEmpty);
  });
}
