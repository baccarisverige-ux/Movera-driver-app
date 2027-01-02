import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/next_booked_ride_card.dart';

/// Lifecycle L12 (contract `lifecycle0_18_50.l12`): the server may take the
/// queued next trip back while the driver still drives the current one. The
/// trip is then not his any more (its read answers 404) and the Next-trip
/// card goes at its next read, as after a rider's cancel. A read that got no
/// real answer says nothing: the card stays.
///
/// Pictures: `--dart-define=CARD_SHOTS=<dir> --update-goldens`.
const _shots = String.fromEnvironment('CARD_SHOTS');

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() => throw StateError('no gps');

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

const _card = ValueKey('next-trip-card');

void main() {
  late LiveDriverServices live;
  // The server's answers from now on; each throws or answers.
  late http.Response Function() queuedRead;
  late http.Response Function() currentRead;
  late http.Response Function() activeRead;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  http.Response refused(int status, String code) => json(status, {
    'code': code,
    'message': 'No such trip.',
    'requestId': 'r1',
    'retryable': status >= 500,
  });
  Map<String, Object?> queued({String status = 'accepted', int version = 3}) =>
      {
        'tripId': 'queued-1',
        'status': status,
        'version': version,
        'kind': 'asap',
        if (status == 'accepted') 'nextAfterTripId': 'driving',
        'rider': {'firstName': 'Anna'},
        'pickup': {'address': 'Odenplan'},
      };
  const driving = {'tripId': 'driving', 'status': 'in_trip', 'version': 9};

  setUp(() {
    queuedRead = () => json(200, queued());
    currentRead = () => json(200, driving);
    activeRead = () => refused(404, 'not_found');
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/trips/queued-1') return queuedRead();
      if (path == '/api/v1/trips/driving') return currentRead();
      if (path == '/api/v1/driver/trips/active') return activeRead();
      if (path == '/api/v1/driver/reservations') {
        return json(200, {'open': <Object>[], 'accepted': <Object>[]});
      }
      return http.Response('', 503);
    });
    final origin = Uri.parse('https://api.test.movera.se');
    live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
    live.trips
      ..observe(Map.of(driving))
      ..observe(queued());
  });
  tearDown(() async {
    LiveDriverServices.instance = null;
    await live.dispose();
  });

  Future<void> shot(WidgetTester tester, String name) async {
    if (_shots.isEmpty) return;
    await expectLater(
      find.byKey(const ValueKey('shot')),
      matchesGoldenFile('$_shots/$name.png'),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// The card as the trip sheet shows it, then the minute's read.
  Future<void> cardThenRead(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 2, 320 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: RepaintBoundary(
          key: ValueKey('shot'),
          child: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: NextTripCard(currentTripId: 'driving'),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    expect(find.byKey(_card), findsOneWidget, reason: 'the queued trip shows');
  }

  Future<void> aMinuteLater(WidgetTester tester) async {
    await tester.pump(const Duration(minutes: 1));
    await settle(tester);
  }

  for (final (status, code) in [(404, 'not_found'), (403, 'forbidden')]) {
    testWidgets('the server took the queued trip back ($status): the card '
        'goes', (tester) async {
      await cardThenRead(tester);
      await shot(tester, '1-queued-$status');
      queuedRead = () => refused(status, code);
      await aMinuteLater(tester);
      await shot(tester, '2-taken-back-$status');
      expect(find.byKey(_card), findsNothing);
      expect(live.trips.queuedAfter('driving'), isNull);
      expect(live.trips.statusOf('driving'), 'in_trip');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the queued trip is searched for again: the card goes', (
    tester,
  ) async {
    await cardThenRead(tester);
    queuedRead = () => json(200, queued(status: 'searching', version: 4));
    await aMinuteLater(tester);
    expect(find.byKey(_card), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  final unanswered = <String, http.Response Function()>{
    'no network': () => throw http.ClientException('no network'),
    'the server failed (500)': () => refused(500, 'internal'),
    'the server is busy (503)': () => refused(503, 'unavailable'),
  };
  for (final MapEntry(key: name, value: answer) in unanswered.entries) {
    testWidgets('$name: the card stays, and goes on working', (tester) async {
      await cardThenRead(tester);
      queuedRead = answer;
      await aMinuteLater(tester);
      expect(find.byKey(_card), findsOneWidget);
      expect(live.trips.queuedAfter('driving')?['tripId'], 'queued-1');
      queuedRead = () => json(200, queued());
      await aMinuteLater(tester);
      expect(find.byKey(_card), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('the trip he drives is kept whatever its own read answers', () async {
    for (final status in [403, 404, 500]) {
      currentRead = () => refused(status, 'not_found');
      await live.trips.refresh('driving');
      expect(live.trips.statusOf('driving'), 'in_trip', reason: '$status');
    }
  });

  test(
    'after the card went, the end of the current trip opens nothing',
    () async {
      queuedRead = () => refused(404, 'not_found');
      await live.trips.refreshQueuedAfter('driving');
      expect(live.trips.queuedAfter('driving'), isNull);
      expect(await openNextTripAfter('driving'), isNull);
    },
  );
}
