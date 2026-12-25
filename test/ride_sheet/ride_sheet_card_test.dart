// Decision 319, A.7 to A.9: the rolling button, the radar and the message
// card, on the real ride screen.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/live/offline_after_trips.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_card.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/widgets/movera_page_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widget/home_top_harness.dart' show topFrames, endTop;
import 'ride_sheet_harness.dart';

const _drive = ActiveRideStage.onTrip;
const _wait = ActiveRideStage.waitingForRider;

Finder _in(String key, String text) =>
    find.descendant(of: byKey(key), matching: find.text(text));

double _beam(WidgetTester tester) {
  final m = tester.widget<Transform>(byKey('ride-radar-beam').first).transform;
  return m.entry(1, 0);
}

void main() {
  group('the rolling button', () {
    final roll = byKey('ride-roll-button');

    testWidgets('starts at cancel; each face opens its own', (tester) async {
      await pumpSheet(tester, (_) => sheetRide(justAccepted: false));
      await openSheet(tester);
      expect(_in('ride-roll-button', 'Cancel'), findsOneWidget);
      expect(_in('ride-roll-button', 'Menu'), findsNothing);
      await tester.tap(roll);
      await topFrames(tester, 6);
      expect(byKey('trip-cancellation-reasons-sheet'), findsOneWidget);
      await tester.tap(byKey('trip-cancel-keep'));
      await topFrames(tester, 6);

      await tester.drag(roll, const Offset(0, -45));
      await tester.pump(const Duration(milliseconds: 60));
      await shoot(tester, 'films/roll-1-half');
      await topFrames(tester, 5);
      expect(_in('ride-roll-button', 'Menu'), findsOneWidget);
      await shoot(tester, 'films/roll-2-menu');
      await tester.tap(roll);
      await topFrames(tester, 5);
      expect(find.byType(DriverSideMenu), findsOneWidget);
      await tester.tap(byKey('movera-page-close'));
      await topFrames(tester, 5);

      await tester.drag(roll, const Offset(0, -45));
      await topFrames(tester, 5);
      expect(_in('ride-roll-button', 'Destination'), findsOneWidget);
      await shoot(tester, 'films/roll-3-destination');
      await tester.tap(roll);
      await topFrames(tester, 8);
      expect(find.byType(DriverDestinationPicker), findsOneWidget);
      Navigator.of(tester.element(find.byType(DriverDestinationPicker))).pop();
      await topFrames(tester, 8);

      // On to cancel again, and back the other way.
      await tester.drag(roll, const Offset(0, -45));
      await topFrames(tester, 5);
      expect(_in('ride-roll-button', 'Cancel'), findsOneWidget);
      await tester.drag(roll, const Offset(0, 45));
      await topFrames(tester, 5);
      expect(_in('ride-roll-button', 'Destination'), findsOneWidget);

      // A new opening starts at cancel.
      sheetPanel(tester).controller!.close();
      await topFrames(tester, 8);
      await openSheet(tester);
      expect(_in('ride-roll-button', 'Cancel'), findsOneWidget);
      await endTop(tester);
    });

    testWidgets('with the rider in the car it is "End early"', (tester) async {
      await pumpSheet(tester, (_) => sheetRide(stage: _drive));
      await openSheet(tester);
      expect(_in('ride-roll-button', 'End early'), findsOneWidget);
      await tester.tap(roll);
      await topFrames(tester, 6);
      expect(find.text('Why are you ending the trip?'), findsOneWidget);
      await endTop(tester);
    });

    testWidgets('a screen reader gets the three as actions', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpSheet(tester, (_) => sheetRide(justAccepted: false));
      await openSheet(tester);
      final node = find.semantics.byLabel('Cancel').evaluate().single;
      final ids = node.getSemanticsData().customSemanticsActionIds!;
      expect(
        [for (final id in ids) CustomSemanticsAction.getAction(id)!.label],
        ['Cancel', 'Menu', 'Destination'],
      );
      tester.semantics.customAction(
        find.semantics.byLabel('Cancel'),
        const CustomSemanticsAction(label: 'Menu'),
      );
      await topFrames(tester, 5);
      expect(find.byType(DriverSideMenu), findsOneWidget);
      semantics.dispose();
      await endTop(tester);
    });
  });

  for (final (size, text) in const [
    (Size(402, 874), 1.0),
    (Size(320, 568), 2.0),
  ]) {
    testWidgets('"Share my location" is under the drawn rows until the rider '
        'is on board, ${size.width} wide, text $text', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final server = RideServer();
      server.services.reporter.start();
      server.services.trips.observe({
        'tripId': 't1',
        'version': 1,
        'status': 'driver_to_pickup',
      });
      await pumpSheet(
        tester,
        (_) => sheetRide(justAccepted: false, realtime: MemoryDriverRealtime()),
        size: size,
        text: text,
        top: 20,
      );
      await topFrames(tester, 5);
      await pullSheet(tester);
      final row = byKey('driver-share-location-switch');
      expect(
        tester.getTopLeft(row).dy,
        greaterThan(tester.getBottomLeft(byKey('current-waybill-shortcut')).dy),
      );
      bool on() => tester.widget<MoveraSwitch>(row).value;
      expect(on(), isTrue, reason: 'on by itself (owner 2026-12-24)');
      await tester.ensureVisible(row);
      await tester.pump();
      await shoot(tester, 'share-location-${size.width.toInt()}');
      await tester.tap(row);
      await topFrames(tester, 3);
      expect(on(), isFalse);
      await tester.tap(row);
      await topFrames(tester, 3);
      expect(on(), isTrue);
      expect(tester.takeException(), isNull);
      await endTop(tester);
      await server.close();
    });
  }

  group('the radar', () {
    testWidgets('on: it keeps turning; off: it stops, the message pushes the '
        'buttons away and they push it back', (tester) async {
      final felt = watchVibration(tester);
      final session = await pumpSheet(
        tester,
        (s) => sheetRide(stage: _drive, session: s),
      );
      await openSheet(tester);
      felt.clear();
      expect(byKey('ride-radar-dot-on'), findsOneWidget);
      final a = _beam(tester);
      await topFrames(tester, 3);
      expect(_beam(tester), isNot(closeTo(a, .001)));

      await tester.tap(byKey('ride-radar'));
      await tester.pump();
      expect(felt, ['lightImpact']);
      expect(byKey('ride-radar-dot-off'), findsOneWidget);
      expect(byKey('ride-radar-notice-off'), findsNothing);
      await topFrames(tester, 6);
      await tester.pump(const Duration(milliseconds: 150));
      // Half way: both are there, one after the other.
      final buttons = tester.getRect(find.byType(RideContactButtons));
      final notice = tester.getRect(byKey('ride-radar-notice-off'));
      expect(notice.left, closeTo(buttons.right, 1));
      expect(buttons.left, lessThan(16));
      await shoot(tester, 'films/radar-1-push');
      await topFrames(tester, 5);
      expect(find.byType(RideContactButtons), findsNothing);
      expect(find.text('Radar is off'), findsOneWidget);
      expect(find.text('No offers during this trip'), findsOneWidget);
      await shoot(tester, 'films/radar-2-off');
      final still = _beam(tester);
      await topFrames(tester, 3);
      expect(_beam(tester), closeTo(still, 1e-9));
      expect(session.availableAfterTrip, isFalse);
      await topFrames(tester, 30);
      expect(byKey('ride-radar-notice-off'), findsNothing);
      expect(byKey('ride-radar-dot-off'), findsOneWidget);
      await shoot(tester, 'films/radar-3-back');

      // On again, the same way.
      await tester.tap(byKey('ride-radar'));
      await topFrames(tester, 13);
      expect(find.text('Radar is on'), findsOneWidget);
      await shoot(tester, 'films/radar-4-on');
      expect(session.availableAfterTrip, isTrue);
      await topFrames(tester, 25);
      expect(byKey('ride-radar-dot-on'), findsOneWidget);
      expect(find.byType(RideContactButtons), findsOneWidget);
      await endTop(tester);
    });

    // Double check of build 101, no 2: with the sheet pulled up nothing
    // was left of the safety button for 2-3 s (10 s with a screen reader).
    for (final (size, text, pulled) in const [
      (Size(402, 874), 1.0, false),
      (Size(402, 874), 1.0, true),
      (Size(320, 568), 2.0, false),
      (Size(320, 568), 2.0, true),
    ]) {
      testWidgets('its message never takes the safety button away, '
          '${size.width.toInt()} wide, text $text, pulled $pulled', (
        tester,
      ) async {
        await pumpSheet(
          tester,
          (_) => sheetRide(stage: _drive),
          size: size,
          text: text,
          top: 20,
        );
        await openSheet(tester);
        if (pulled) await pullSheet(tester);
        Finder shield() => byKey('ride-sheet-safety').hitTestable();
        // A small phone with large text: he scrolls to it (owner
        // 2026-12-25: none floats over the open sheet).
        Future<void> scrollToIt() async {
          if (size.width > 320) return;
          await tester.ensureVisible(byKey('ride-sheet-safety').first);
          await tester.pump();
        }

        await scrollToIt();
        expect(shield(), findsOneWidget);
        if (byKey('ride-radar').hitTestable().evaluate().isEmpty) {
          await tester.ensureVisible(byKey('ride-radar'));
          await topFrames(tester, 2);
        }
        await tester.tap(byKey('ride-radar'));
        var seen = 0;
        for (var i = 0; i < 45; i++) {
          await topFrames(tester, 1);
          if (byKey('ride-radar-notice-off').evaluate().isNotEmpty) seen++;
          await scrollToIt();
          expect(shield(), findsAtLeastNWidgets(1), reason: 'frame $i');
        }
        expect(seen, greaterThan(10));
        expect(tester.takeException(), isNull);

        if (size.width <= 320) {
          await tester.ensureVisible(byKey('ride-radar').first);
          await topFrames(tester, 2);
        }
        await tester.tap(byKey('ride-radar'));
        await topFrames(tester, 13);
        await shoot(tester, 'radar-safety-${size.width.toInt()}');
        await scrollToIt();
        await tester.tap(shield().first);
        await topFrames(tester, 8);
        expect(find.byType(SafetyToolKits), findsOneWidget);
        await endTop(tester);
      });
    }

    testWidgets('Undo takes it back at once', (tester) async {
      final session = await pumpSheet(
        tester,
        (s) => sheetRide(stage: _drive, session: s),
      );
      await openSheet(tester);
      await tester.tap(byKey('ride-radar'));
      await topFrames(tester, 13);
      await tester.tap(byKey('ride-radar-undo'));
      await topFrames(tester, 8);
      expect(find.byType(RideContactButtons), findsOneWidget);
      expect(byKey('ride-radar-dot-on'), findsOneWidget);
      expect(session.availableAfterTrip, isTrue);
      await topFrames(tester, 40);
      expect(find.text('Radar is on'), findsNothing);
      await endTop(tester);
    });

    testWidgets('it is there on the way to the pickup, and off stays off when '
        'the trip starts', (tester) async {
      final session = await pumpSheet(
        tester,
        (s) => sheetRide(stage: _wait, session: s),
        offers: true,
      );
      await openSheet(tester);
      await tester.tap(byKey('ride-radar'));
      await topFrames(tester, 45);
      await holdFor(tester, byKey('active-ride-primary-action'));
      await topFrames(tester, 30);
      expect(byKey('active-ride-panel-onTrip'), findsOneWidget);
      // No offer comes.
      expect(byKey('on-trip-radar-match-next'), findsNothing);
      await openSheet(tester);
      expect(byKey('ride-radar-dot-off'), findsOneWidget);
      expect(session.availableAfterTrip, isFalse);
      session.endTrip();
      expect(session.status, DriverOnlineStatus.offline);
      await endTop(tester);
    });

    testWidgets('reduced motion: it does not turn', (tester) async {
      await pumpSheet(
        tester,
        (_) => sheetRide(stage: _drive),
        stillMotion: true,
      );
      await openSheet(tester);
      final a = _beam(tester);
      await topFrames(tester, 5);
      expect(_beam(tester), a);
      await endTop(tester);
    });
  });

  group('live', () {
    late RideServer server;
    tearDown(() => server.close());

    testWidgets('radar off reaches the server on the way to the pickup too: '
        'offline after the ride; Undo takes it back', (tester) async {
      server = RideServer();
      final session = await pumpSheet(
        tester,
        (s) => sheetRide(
          session: s,
          justAccepted: false,
          realtime: MemoryDriverRealtime(),
        ),
      );
      server.services.presence.attach(session);
      await openSheet(tester);
      await tester.tap(byKey('ride-radar'));
      await topFrames(tester, 13);
      expect(server.sentTo('/driver/next-trips'), [
        {'on': false},
      ]);
      expect(OfflineAfterTrips.pending.value, isTrue);
      expect(session.availableAfterTrip, isFalse);
      await tester.tap(byKey('ride-radar-undo'));
      await topFrames(tester, 8);
      expect(server.sentTo('/driver/next-trips').last, {'on': true});
      expect(OfflineAfterTrips.pending.value, isFalse);
      expect(session.availableAfterTrip, isTrue);

      // The server does not hear it: the button goes back.
      server.refuse = true;
      await tester.tap(byKey('ride-radar'));
      await topFrames(tester, 12);
      expect(byKey('ride-radar-dot-on'), findsOneWidget);
      expect(session.availableAfterTrip, isTrue);
      server.services.presence.detach();
      await tester.pump(const Duration(seconds: 6));
      await endTop(tester);
      await server.close();
    });

    testWidgets('the rider writes: the card pushes in, one touch answers, the '
        'cross brings the buttons back', (tester) async {
      server = RideServer();
      await pumpSheet(
        tester,
        (_) => sheetRide(
          stage: _wait,
          justAccepted: false,
          realtime: MemoryDriverRealtime(),
        ),
      );
      await topFrames(tester, 5);
      expect(sheetAt(tester), closeTo(0, .002));
      server.riderWrites("I'm coming now");
      await topFrames(tester, 16);
      expect(sheetAt(tester), greaterThan(.5));
      expect(find.text("I'm coming now"), findsOneWidget);
      expect(find.text('Anna · now'), findsOneWidget);
      expect(find.byType(RideContactButtons), findsNothing);
      await shoot(tester, 'films/message-2-received');
      // Call and safety stay.
      expect(byKey('active-ride-call-rider').hitTestable(), findsOneWidget);
      await tester.tap(byKey('ride-sheet-safety'));
      await topFrames(tester, 8);
      expect(find.byType(SafetyToolKits), findsOneWidget);
      Navigator.of(tester.element(find.byType(SafetyToolKits))).pop();
      await topFrames(tester, 8);

      await tester.tap(byKey('chat-quick-reply-ok_got_it'));
      await topFrames(tester, 10);
      expect(server.sentTo('/trips/t1/messages').single, {
        'text': 'OK, got it!',
        'quickReplyId': 'ok_got_it',
      });
      expect(find.text('Sent to Anna'), findsOneWidget);
      expect(byKey('chat-quick-reply-ok_got_it'), findsNothing);
      expect(byKey('ride-message-write'), findsOneWidget);
      await shoot(tester, 'films/message-3-sent');
      await tester.tap(byKey('ride-message-close'));
      await topFrames(tester, 8);
      expect(find.byType(RideContactButtons), findsOneWidget);
      await endTop(tester);
    });

    testWidgets('a reply that was not sent says so and stays', (tester) async {
      server = RideServer();
      await pumpSheet(
        tester,
        (_) => sheetRide(
          stage: _wait,
          justAccepted: false,
          realtime: MemoryDriverRealtime(),
        ),
      );
      await topFrames(tester, 5);
      server.riderWrites('Hello');
      await topFrames(tester, 16);
      server.refuse = true;
      await tester.tap(byKey('chat-quick-reply-ok_got_it'));
      await topFrames(tester, 20);
      expect(find.text('Sent to Anna'), findsNothing);
      expect(find.text('Hello'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await endTop(tester);
    });

    for (final here in [false, true]) {
      testWidgets('arrived at the pickup: suggestions, only the server\'s '
          '(${here ? 'with' : 'without'} "I\'m here")', (tester) async {
        server = RideServer(
          extraReply: here
              ? {'id': 'here_outside', 'en': "I'm here, outside"}
              : null,
        );
        final bus = MemoryDriverRealtime();
        await pumpSheet(
          tester,
          (_) => sheetRide(justAccepted: false, waited: 0, realtime: bus),
        );
        await topFrames(tester, 5);
        bus.emit(
          tripId: 't1',
          kind: DriverRealtimeKind.driverArrived,
          status: TripStatus.arrived,
        );
        await topFrames(tester, 16);
        expect(byKey('active-ride-panel-waitingForRider'), findsOneWidget);
        expect(sheetAt(tester), greaterThan(.5));
        expect(
          find.text(here ? 'Tell Anna you are here' : 'Write to Anna'),
          findsOneWidget,
        );
        expect(byKey('chat-quick-reply-where_are_you'), findsOneWidget);
        // What one says while driving makes no sense here.
        expect(byKey('chat-quick-reply-on_my_way'), findsNothing);
        expect(find.text("I'm here, outside"), findsNWidgets(here ? 1 : 0));
        await shoot(tester, 'films/message-1-suggestions-$here');
        await endTop(tester);
      });
    }
  });

  setUp(() => DriverAppTexts.language = 'en');
}
