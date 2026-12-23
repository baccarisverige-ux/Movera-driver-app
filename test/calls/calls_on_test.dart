// Row L-DRIVER-CALLS-ON (contract v0.18.252 inAppCalls.callsOn): with calls
// off in the trip's zone the ride has no call button, on the trip screen and
// at the top of the chat; the chat stays. Absent (an older server): as before.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/calls/trip_calls_on.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/presentation/common/chat/chat.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';

const _call = ValueKey<String>('active-ride-call-rider');

LiveTripCommands _trips() => LiveTripCommands(
  api: ApiClient(
    client: MockClient((_) async => http.Response('', 503)),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore(),
  ),
);

/// One server projection of the trip, as the stream, a read or the Accept's
/// answer brings it.
void _say(LiveTripCommands trips, String id, int version, [Object? callsOn]) =>
    trips.observe({
      'tripId': id,
      'status': 'driver_to_pickup',
      'version': version,
      'callsOn': ?callsOn,
    });

Future<void> _pump(WidgetTester t, Widget page) async {
  await t.binding.setSurfaceSize(const Size(375, 812));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(home: page),
    ),
  );
  await t.pump(const Duration(milliseconds: 160));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  });

  testWidgets('the trip screen: the call button follows the server\'s word; '
      'the chat button stays', (t) async {
    final trips = _trips();
    _say(trips, 'calls-1', 1);
    await _pump(t, const AcceptRide(riderName: 'Angelica', tripId: 'calls-1'));
    t
        .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
        .last
        .controller!
        .animatePanelToSnapPoint();
    await t.pump();
    await t.pump(const Duration(milliseconds: 520));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(_call), findsOneWidget, reason: 'an older server');
    final chat = find.byTooltip('Message rider');
    expect(chat, findsOneWidget);
    final right = t.getRect(chat);

    _say(trips, 'calls-1', 2, false);
    await t.pump();
    expect(find.byKey(_call), findsNothing);
    expect(chat, findsOneWidget);
    expect(t.getRect(chat), right);

    // A step's answer that says nothing of calls changes nothing.
    _say(trips, 'calls-1', 3);
    await t.pump();
    expect(find.byKey(_call), findsNothing);

    // The admin switches calls on again during the ride.
    _say(trips, 'calls-1', 4, true);
    await t.pump();
    expect(find.byKey(_call), findsOneWidget);
    t.takeException();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('the top of the chat: the same, for its own trip only', (
    t,
  ) async {
    final trips = _trips();
    _say(trips, 'calls-2', 1, false);
    _say(trips, 'calls-3', 1, 'no');
    for (final (trip, shown) in const [
      ('calls-2', false),
      ('calls-3', true),
      (null, true),
    ]) {
      await _pump(
        t,
        Chat(key: ValueKey(trip), riderDisplayName: 'Angelica', tripId: trip),
      );
      expect(
        find.byTooltip('Call rider'),
        shown ? findsOneWidget : findsNothing,
        reason: '$trip',
      );
      expect(find.text('Angelica'), findsWidgets);
    }
    t.takeException();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  // The supervisor 2026-12-23, seen in the rider app: through the app's own
  // ways in, not by hand.
  group('how the word comes in', () {
    late Object? callsOn;
    late List<StreamController<List<int>>> streams;
    late LiveTripCommands trips;
    late ApiDriverRealtime realtime;

    Map<String, Object?> trip(int version, {Object? on}) => {
      'tripId': 'calls-9',
      'status': 'driver_to_pickup',
      'version': version,
      'callsOn': ?on,
    };
    http.Response json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );

    setUp(() {
      TripCallsOn.reset();
      callsOn = null;
      streams = [];
      final client = MockClient.streaming((request, _) async {
        final path = request.url.path;
        if (path.endsWith('/events')) {
          final events = StreamController<List<int>>();
          streams.add(events);
          return http.StreamedResponse(events.stream, 200);
        }
        // A command's answer never says it (movera-server); a read does.
        final answer = path.endsWith('/arrive')
            ? json({...trip(9), 'status': 'arrived'})
            : json(trip(2, on: callsOn));
        return http.StreamedResponse(
          Stream.value(answer.bodyBytes),
          200,
          headers: answer.headers,
        );
      });
      final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
      trips = LiveTripCommands(
        api: ApiClient(
          client: client,
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: tokens,
        ),
      );
      realtime = ApiDriverRealtime(
        client: client,
        apiBase: Uri.parse('https://api.test.movera.se/api/v1'),
        accessToken: tokens.readAccess,
        trips: trips,
        reconnectDelay: (_) => const Duration(hours: 1),
      );
    });
    tearDown(() {
      realtime.dispose();
      TripCallsOn.reset();
    });

    Future<void> chat(WidgetTester t) =>
        _pump(t, const Chat(riderDisplayName: 'Angelica', tripId: 'calls-9'));
    final button = find.byTooltip('Call rider');
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> leave(WidgetTester t) async {
      t.takeException();
      await t.pumpWidget(const SizedBox());
      realtime.unsubscribe();
      await t.pump(const Duration(seconds: 1));
    }

    testWidgets('a live event in the middle of the ride: gone at once', (
      t,
    ) async {
      callsOn = true;
      await chat(t);
      realtime.subscribe('calls-9').listen((_) {});
      await settle(t);
      expect(button, findsOneWidget);
      streams.single.add(
        utf8.encode(
          'data: ${jsonEncode({'tripId': 'calls-9', 'sequence': 1, 'kind': 'trip_projection', 'version': 3, 'projection': trip(3, on: false)})}\n\n',
        ),
      );
      await settle(t);
      expect(button, findsNothing);
      await leave(t);
    });

    testWidgets('the first read after a restart: gone at once', (t) async {
      callsOn = false;
      await chat(t);
      expect(button, findsOneWidget);
      realtime.subscribe('calls-9').listen((_) {});
      await settle(t);
      expect(button, findsNothing);
      await leave(t);
    });

    testWidgets('a step\'s answer without it: no change; a trip read without '
        'it: on', (t) async {
      callsOn = false;
      await chat(t);
      await trips.refresh('calls-9');
      await settle(t);
      expect(button, findsNothing);
      expect((await trips.arrive('calls-9')).ok, isTrue);
      await settle(t);
      expect(button, findsNothing, reason: 'the answer of arrive');

      trips.forget('calls-9');
      callsOn = null;
      await trips.refresh('calls-9');
      await settle(t);
      expect(button, findsOneWidget, reason: 'an older server');
      await leave(t);
    });
  });
}
