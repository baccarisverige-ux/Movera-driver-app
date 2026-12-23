// Job 23: the driver app opened an incoming call for any call_ringing,
// however old (a first open or a reconnect replays the trip, old rings
// included). As the rider app (api_ride_realtime.dart _staleRing): a ring
// older than the longest ring the contract allows (ringSeconds <= 120),
// measured on the server clock (serverTime - occurredAt), does not open.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/server_clock.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_trip_calls.dart';

import 'in_app_call_test.dart' show FakeEngine;

void main() {
  late LiveTripCalls calls;
  late ApiDriverRealtime realtime;
  // Job 38: the phone's own clock when a message arrives.
  var phoneNow = DateTime.utc(2026, 12, 22, 23);

  setUp(() {
    final client = MockClient((_) async => http.Response(jsonEncode({}), 200));
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore(),
    );
    calls = LiveTripCalls(api: api, engine: FakeEngine.new);
    realtime = ApiDriverRealtime(
      client: MockClient((_) async => http.Response('', 503)),
      apiBase: Uri.parse('https://api.test.movera.se'),
      accessToken: () async => 't',
      calls: calls,
      reconnectDelay: (_) => const Duration(hours: 1),
      now: () => phoneNow,
    );
    realtime.subscribe('trip-1').listen((_) {});
  });
  tearDown(() {
    realtime.dispose();
    ServerClock.reset();
  });

  Map<String, dynamic> ring(int seq, String occurred, String? server) => {
    'eventId': 'e$seq',
    'tripId': 'trip-1',
    'sequence': seq,
    'version': 1,
    'kind': 'call_ringing',
    'occurredAt': occurred,
    if (server != null) 'serverTime': server,
    'call': {
      'callId': 'call-$seq',
      'tripId': 'trip-1',
      'from': 'rider',
      'to': 'driver',
    },
  };

  test('a fresh ring opens the incoming call', () {
    realtime.ingest(ring(1, '2026-12-22T20:00:00Z', '2026-12-22T20:00:05Z'));
    expect(calls.incoming.value?.callId, 'call-1');
  });

  test('a ring older than 120 s (server clock) does not open', () {
    realtime.ingest(ring(1, '2026-12-22T20:00:00Z', '2026-12-22T20:02:01Z'));
    expect(calls.incoming.value, isNull);
  });

  test('at exactly 120 s it still opens (the longest ring allowed)', () {
    realtime.ingest(ring(1, '2026-12-22T20:00:00Z', '2026-12-22T20:02:00Z'));
    expect(calls.incoming.value?.callId, 'call-1');
  });

  // Job 38 (L-RING-NO-SERVERTIME): with no server time a ring was never too
  // old and opened after hours. Then the phone's own arrival time counts.
  test('job 38: no server time, a ring from hours ago does not open', () {
    phoneNow = DateTime.utc(2026, 12, 22, 23);
    // The server's clock is known (a Date header came): it agrees.
    ServerClock.observeDateHeader(
      'Tue, 22 Dec 2026 23:00:00 GMT',
      receivedAt: phoneNow,
    );
    realtime.ingest(ring(1, '2026-12-22T20:00:00Z', null));
    expect(calls.incoming.value, isNull);
  });

  test('job 38: no server time, a fresh ring still opens', () {
    phoneNow = DateTime.utc(2026, 12, 22, 20, 0, 30);
    realtime.ingest(ring(1, '2026-12-22T20:00:00Z', null));
    expect(calls.incoming.value?.callId, 'call-1');
  });

  // L-RING-CLOCK-AHEAD: before any answer told the server's time, a phone
  // clock far ahead makes a fresh ring look hours old. A doubtful ring rings.
  test('no server time and no server clock yet: the ring rings', () {
    ServerClock.reset();
    phoneNow = DateTime.utc(2026, 12, 22, 23); // 3 h ahead of the server
    realtime.ingest(ring(1, '2026-12-22T20:00:00Z', null));
    expect(calls.incoming.value?.callId, 'call-1');
  });
}
