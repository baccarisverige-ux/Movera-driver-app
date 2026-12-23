// Row L-DRIVER-CALLS-ON (contract v0.18.252 inAppCalls.callsOn): with calls
// off in the trip's zone the ride has no call button, on the trip screen and
// at the top of the chat; the chat stays. Absent (an older server): as before.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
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
}
