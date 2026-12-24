// SC-5 (owner 24 Dec 12:38): the support trip picker reads the driver's
// rides from the SERVER (GET /driver/trips, as Ride history does), so an
// old ride is pickable on a new phone. If the list does not load: a line
// that says so with Try again, never an empty page. Real server answers.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';

final _now = DateTime(2026, 12, 24, 12);

class _Server {
  bool down = false;
  int reads = 0;

  LiveTripHistory get history => LiveTripHistory(
    api: ApiClient(
      client: MockClient((request) async {
        reads++;
        if (down) {
          return http.Response(
            jsonEncode({'code': 'unavailable', 'message': 'x'}),
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'items': [
              {
                'tripId': 'MV-40001',
                'status': 'completed',
                'endedAt': '2026-12-23T08:34:00',
                'pickup': {'address': 'Klockarvägen'},
                'dropoff': {'address': 'Centralvägen'},
                'earned': {'amountMinor': 19900, 'currency': 'SEK'},
                'categoryId': 'movera',
              },
            ],
            'nextCursor': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
}

Future<List<TripHistoryRecord?>> _open(
  WidgetTester tester,
  _Server server,
) async {
  final picked = <TripHistoryRecord?>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => picked.add(
            await Navigator.of(c).push<TripHistoryRecord>(
              MaterialPageRoute(
                builder: (_) => TripPickerPage(
                  clock: () => _now,
                  // A new phone: nothing kept here.
                  load: () async => const <TripHistoryRecord>[],
                  server: server.history,
                ),
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return picked;
}

void main() {
  testWidgets('a new phone: the server ride is there and can be chosen', (
    tester,
  ) async {
    final server = _Server();
    final picked = await _open(tester, server);
    expect(server.reads, greaterThan(0));
    final row = find.byKey(const ValueKey('trip-picker-choose-MV-40001'));
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(picked.single?.tripId, 'MV-40001');
  });

  testWidgets('the list does not load: it says so, with Try again', (
    tester,
  ) async {
    final server = _Server()..down = true;
    await _open(tester, server);
    expect(find.text(tr.couldNotLoadRideHistory), findsOneWidget);
    final again = find.byKey(const ValueKey('trip-picker-try-again'));
    expect(again, findsOneWidget);
    server.down = false;
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(find.text(tr.couldNotLoadRideHistory), findsNothing);
    expect(
      find.byKey(const ValueKey('trip-picker-choose-MV-40001')),
      findsOneWidget,
    );
  });

  testWidgets('no rides at all: a line, not an empty page', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(
        home: TripPickerPage(
          clock: () => _now,
          load: () async => const <TripHistoryRecord>[],
          server: null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(server.reads, 0);
    expect(find.text(tr.noCompletedRidesInThisPeriod), findsOneWidget);
  });
}
