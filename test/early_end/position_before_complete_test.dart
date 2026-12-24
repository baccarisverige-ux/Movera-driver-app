import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_trip_commands.dart';

/// L-EARLY-END-OLD-POSITION-REPAIR, driver part (ledger row 947; owner
/// decision 101): the server prices an early end from the driver's latest
/// position and counts one older than 120 s as none (then the booked fare
/// stands). The complete command carries no position (server CompleteBody),
/// so when the last position it sent is old (over 60 s), the app sends
/// a position read just now with the existing POST /driver/location BEFORE
/// it asks the final price
/// (GET /driver/trips/{id}/complete-preview, where the early end is
/// decided). Without a position read nothing more is sent, as before.
void main() {
  final origin = Uri.parse('https://api.test.movera.se');
  late List<http.Request> requests;
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  ApiClient api() => ApiClient(
    client: MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/driver/location')) {
        return json(200, {'accepted': 1});
      }
      return json(200, {
        'previewId': 'p1',
        'expiresAt': '2026-12-24T10:02:00Z',
        'fare': {'amountMinor': 10000, 'currency': 'SEK'},
        'cashDue': {'amountMinor': 10000, 'currency': 'SEK'},
        'endedEarly': false,
      });
    }),
    baseUri: origin,
    tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
  );
  const LiveFix now = {
    'lat': 59.3335,
    'lng': 18.0649,
    'accuracy': 5,
    'measuredAt': '2026-12-24T10:00:00Z',
  };
  // The last position the app sent, 10 minutes before the finish.
  const LiveFix old = {
    'lat': 59.3100,
    'lng': 18.0500,
    'accuracy': 5,
    'measuredAt': '2026-12-24T09:50:00Z',
  };
  DateTime clock() => DateTime.utc(2026, 12, 24, 10, 0, 5);
  setUp(() => requests = []);

  test(
    'a position read just now goes to the server before the price',
    () async {
      final commands = LiveTripCommands(
        api: api(),
        lastFix: () => old,
        freshFix: () async => now,
        now: clock,
      );
      await commands.previewComplete('t1');
      final paths = [for (final r in requests) '${r.method} ${r.url.path}'];
      expect(paths, [
        'POST /api/v1/driver/location',
        'GET /api/v1/driver/trips/t1/complete-preview',
      ]);
      final sent = jsonDecode(requests.first.body) as Map<String, dynamic>;
      expect(sent['fixes'], [now]);
    },
  );

  test('no position can be read: the price is asked as before', () async {
    final commands = LiveTripCommands(
      api: api(),
      lastFix: () => old,
      freshFix: () async => null,
      now: clock,
    );
    await commands.previewComplete('t1');
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['GET /api/v1/driver/trips/t1/complete-preview'],
    );
  });

  test('the position read hangs: the price is not held up for long', () async {
    final commands = LiveTripCommands(
      api: api(),
      lastFix: () => old,
      freshFix: () => Completer<LiveFix?>().future,
      now: clock,
    );
    await commands.previewComplete('t1').timeout(const Duration(seconds: 20));
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['GET /api/v1/driver/trips/t1/complete-preview'],
    );
  });

  test('a recent position was sent: the price is asked at once', () async {
    final commands = LiveTripCommands(
      api: api(),
      lastFix: () => now,
      freshFix: () async => throw StateError('no read wanted'),
      now: clock,
    );
    await commands.previewComplete('t1');
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['GET /api/v1/driver/trips/t1/complete-preview'],
    );
  });

  // "No position ever sent: read one too" (L, 06:26) waits for an answer:
  // it makes every finish without any GPS wait up to 5 s (REPORT-B 07:05).
  test('no position was ever sent: the price is asked at once', () async {
    final commands = LiveTripCommands(
      api: api(),
      freshFix: () async => throw StateError('no read wanted'),
      now: clock,
    );
    await commands.previewComplete('t1');
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['GET /api/v1/driver/trips/t1/complete-preview'],
    );
  });

  test('no position ever and none can be read: the price as before', () async {
    final commands = LiveTripCommands(
      api: api(),
      freshFix: () async => null,
      now: clock,
    );
    await commands.previewComplete('t1');
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['GET /api/v1/driver/trips/t1/complete-preview'],
    );
  });

  // L's NO (REPORT-L 06:26 UTC): a card ride asks no preview and goes
  // straight to complete, so the position must go out before complete too.
  const Map<String, dynamic> cardTrip = {
    'tripId': 't1',
    'version': 7,
    'status': 'in_progress',
    'paymentMethod': 'card',
  };

  test('a card ride with an old position: sent before complete', () async {
    final commands = LiveTripCommands(
      api: api(),
      lastFix: () => old,
      freshFix: () async => now,
      now: clock,
    )..observe(cardTrip);
    await commands.complete('t1');
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['POST /api/v1/driver/location', 'POST /api/v1/trips/t1/complete'],
    );
    expect((jsonDecode(requests.first.body) as Map<String, dynamic>)['fixes'], [
      now,
    ]);
  });

  test('a card ride, no position ever: complete as before', () async {
    final commands = LiveTripCommands(
      api: api(),
      freshFix: () async => throw StateError('no read wanted'),
      now: clock,
    )..observe(cardTrip);
    await commands.complete('t1');
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['POST /api/v1/trips/t1/complete'],
    );
  });

  test('a card ride with a recent position: complete at once', () async {
    final commands = LiveTripCommands(
      api: api(),
      lastFix: () => now,
      freshFix: () async => throw StateError('no read wanted'),
      now: clock,
    )..observe(cardTrip);
    await commands.complete('t1');
    expect(
      [for (final r in requests) '${r.method} ${r.url.path}'],
      ['POST /api/v1/trips/t1/complete'],
    );
  });

  test(
    'the preview of this finish sent it: complete reads no second one',
    () async {
      var reads = 0;
      final commands = LiveTripCommands(
        api: api(),
        lastFix: () => old,
        freshFix: () async {
          reads++;
          return now;
        },
        now: clock,
      )..observe({...cardTrip, 'paymentMethod': 'cash'});
      final preview = await commands.previewComplete('t1');
      await commands.complete('t1', preview: preview, cash: true);
      expect(reads, 1);
      expect(
        [for (final r in requests) '${r.method} ${r.url.path}'],
        [
          'POST /api/v1/driver/location',
          'GET /api/v1/driver/trips/t1/complete-preview',
          'POST /api/v1/trips/t1/complete',
        ],
      );
    },
  );
}
