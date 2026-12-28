// Owner 2026-12-25 (picture of build 99): the call page showed no name. Each
// way in shows the rider's first name; a guest ride the account holder's, the
// one the call reaches (contract guestBooking.driver), as the chat's header.
// A name that is not known is left out, never made up.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/common/chat/call_screen.dart';
import 'package:movera/presentation/common/chat/chat.dart';
import 'package:movera/presentation/common/chat/trip_call.dart';

import '../ride_sheet/ride_sheet_harness.dart';
import '../widget/home_top_harness.dart' show endTop, pumpTop, topFrames;

Map<String, dynamic> _trip({Object? rider, String? guest, int version = 3}) => {
  'tripId': 't1',
  'version': version,
  'status': 'arrived',
  if (rider != null) 'rider': rider,
  if (guest != null) 'guestName': guest,
};

Finder _onCall(String text) =>
    find.descendant(of: find.byType(TripCallScreen), matching: find.text(text));

/// Every text of the call page.
List<String> _words(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(TripCallScreen),
      matching: find.byType(Text),
    ),
  ))
    if (text.data case final data?) data,
];

void main() {
  // No microphone here: a call the driver starts ends as "Call failed".
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('FlutterWebRTC.Method'),
          (_) async => throw PlatformException(code: 'none'),
        ),
  );

  /// The app as main.dart sets it up, on some page of it.
  Future<RideServer> app(WidgetTester tester) async {
    final server = RideServer();
    addTearDown(server.close);
    late BuildContext page;
    await pumpTop(
      tester,
      home: Builder(
        builder: (context) {
          page = context;
          return const Scaffold(body: SizedBox.expand());
        },
      ),
    );
    server.services.calls.onIncoming = (session) =>
        openIncomingCall(page, session);
    return server;
  }

  void ring(RideServer server) =>
      server.services.calls.receive('t1', 'call_ringing', {
        'callId': 'cll_1',
        'tripId': 't1',
        'from': 'rider',
        'to': 'driver',
        'state': 'ringing',
      });

  Future<void> close(WidgetTester tester, RideServer server) async {
    server.services.calls.current?.receive('call_ended', {
      'callId': 'cll_1',
      'reason': 'hangup',
    });
    await tester.pump(const Duration(seconds: 3));
    await server.close();
    await endTop(tester);
  }

  testWidgets('the rider calls: their name', (tester) async {
    final server = await app(tester);
    server.services.trips.observe(_trip(rider: {'firstName': 'Anna'}));
    ring(server);
    await topFrames(tester, 3);
    expect(_onCall('Anna'), findsOneWidget);
    await close(tester, server);
  });

  testWidgets('opened by a push: the ring comes just before the trip', (
    tester,
  ) async {
    final server = await app(tester);
    ring(server);
    server.services.trips.observe(_trip(rider: {'firstName': 'Anna'}));
    await topFrames(tester, 3);
    expect(_onCall('Anna'), findsOneWidget);
    await close(tester, server);
  });

  testWidgets('a guest ride: the account holder, who calls', (tester) async {
    final server = await app(tester);
    server.services.trips.observe(
      _trip(rider: {'firstName': 'Anna'}, guest: 'Bosse'),
    );
    ring(server);
    await topFrames(tester, 3);
    expect(_onCall('Anna'), findsOneWidget);
    expect(_onCall('Bosse'), findsNothing);
    await close(tester, server);
  });

  testWidgets('the trip does not say it, the waybill of the ride does', (
    tester,
  ) async {
    final server = await app(tester);
    addTearDown(WaybillStore.reset);
    WaybillStore.current = WaybillRecord(
      tripId: 't1',
      statusLabel: 'In progress',
      issuedAt: DateTime(2026, 12, 25),
      fare: '180,00 kr',
      service: 'Comfort',
      riderName: 'Anna',
      pickup: 'A',
      dropoff: 'B',
      source: 'Rider app',
      driverName: 'Sara',
      vehicle: 'Volvo',
      licensePlate: 'ABC 123',
      passengerCapacity: 4,
    );
    ring(server);
    await topFrames(tester, 3);
    expect(_onCall('Anna'), findsOneWidget);
    await close(tester, server);
  });

  testWidgets('not known: no name and no stand-in for one', (tester) async {
    final server = await app(tester);
    server.services.trips.observe(_trip(rider: {'firstName': ' '}));
    ring(server);
    await topFrames(tester, 3);
    expect(_words(tester), [
      tr.callIncomingFromRider,
      tr.callDecline,
      tr.callAnswer,
    ]);
    await close(tester, server);
  });

  for (final guest in [null, 'Bosse']) {
    testWidgets(
      'the driver calls from the ride page${guest == null ? '' : ', '
                'a guest ride'}',
      (tester) async {
        final server = RideServer();
        addTearDown(server.close);
        await pumpSheet(
          tester,
          (_) => sheetRide(
            stage: ActiveRideStage.waitingForRider,
            guest: guest,
            justAccepted: false,
            realtime: MemoryDriverRealtime(),
          ),
        );
        await openSheet(tester);
        await tester.tap(byKey('active-ride-call-rider'));
        await topFrames(tester, 6);
        expect(find.byType(TripCallScreen), findsOneWidget);
        expect(_onCall('Anna'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await server.close();
        await endTop(tester);
      },
    );
  }

  testWidgets('the driver calls from the chat', (tester) async {
    final server = RideServer();
    addTearDown(server.close);
    await pumpTop(
      tester,
      home: const Chat(riderDisplayName: 'Anna', tripId: 't1'),
    );
    await topFrames(tester, 3);
    await tester.tap(find.byTooltip(tr.callRider));
    await topFrames(tester, 6);
    expect(find.byType(TripCallScreen), findsOneWidget);
    expect(_onCall('Anna'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await server.close();
    await endTop(tester);
  });
}
