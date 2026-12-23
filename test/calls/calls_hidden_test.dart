// L-CALLS-HIDDEN (contract v0.18.252 TripProjection.callsOn): when the
// trip's zone has calls switched off (callsOn false), the driver app hides
// the call button on the trip panel and at the top of the chat. Absent (an
// older server): the button stays, as before.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/presentation/common/chat/components/appbar.dart';

LiveTripCommands _trips() => LiveTripCommands(
  api: ApiClient(
    client: MockClient((_) async => http.Response('{}', 500)),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  ),
);

Map<String, dynamic> _trip(int version, {bool? callsOn}) => {
  'tripId': 't1',
  'version': version,
  'status': 'driver_to_pickup',
  'callsOn': ?callsOn,
};

void main() {
  group('the trip says whether calls are on', () {
    test('callsOn false: calls are off', () {
      final trips = _trips()..observe(_trip(1, callsOn: false));
      expect(trips.callsOff('t1'), isTrue);
    });

    test('callsOn true, or absent (older server): calls stay on', () {
      expect(
        (_trips()..observe(_trip(1, callsOn: true))).callsOff('t1'),
        false,
      );
      expect((_trips()..observe(_trip(1))).callsOff('t1'), false);
      expect(_trips().callsOff('unknown'), false);
    });

    test('the zone switches calls on again: the newer trip says so', () {
      final trips = _trips()
        ..observe(_trip(1, callsOn: false))
        ..observe(_trip(2, callsOn: true));
      expect(trips.callsOff('t1'), isFalse);
    });
  });

  group('chat top', () {
    Future<void> pump(WidgetTester tester, {required bool showCall}) =>
        tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              home: Scaffold(
                appBar: PreferredSize(
                  preferredSize: const Size.fromHeight(56),
                  child: ChatAppBar(
                    riderDisplayName: 'Anna',
                    tripId: 't1',
                    showCall: showCall,
                    onCall: () {},
                  ),
                ),
              ),
            ),
          ),
        );

    testWidgets('calls off: no call button', (tester) async {
      await pump(tester, showCall: false);
      expect(find.byTooltip(tr.callRider), findsNothing);
    });

    testWidgets('calls on: the call button is there', (tester) async {
      await pump(tester, showCall: true);
      expect(find.byTooltip(tr.callRider), findsOneWidget);
    });
  });

  test('the chat and the trip panel ask the trip before showing a call', () {
    final chat = File(
      'lib/presentation/common/chat/chat.dart',
    ).readAsStringSync();
    expect(chat, contains('showCall: !'));
    expect(chat, contains('callsOff('));
    final panel = File(
      'lib/presentation/driver/accept ride/accept_ride_panel.dart',
    ).readAsStringSync();
    final at = panel.indexOf("'active-ride-call-rider'");
    expect(panel.substring(at - 200, at), contains('if (!_callsOff)'));
  });
}
