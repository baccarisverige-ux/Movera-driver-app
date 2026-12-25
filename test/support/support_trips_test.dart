// SC-5 and the owner's Support 2026-12-25: the trips to choose from come
// from the server (GET /driver/trips, as Ride history), so an old ride can
// be chosen on a new phone; what the phone keeps only helps offline. The
// server's from / to are about when a trip was MADE; the list is about when
// it ended.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/street_without_number.dart';
import 'package:movera/core/history/short_trip_id.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/support/support_trips.dart';
import 'package:movera/presentation/driver/support/trip_picker_page.dart';

import 'trip_picker_fixtures.dart';

/// movera-server's `driverTrips`: newest made first, from / to on createdAt.
class _Server {
  final trips = <({String id, DateTime made, DateTime ended})>[];
  final asked = <Uri>[];
  bool down = false;
  Completer<void>? hold;

  void trip(String id, DateTime made, DateTime ended) =>
      trips.add((id: id, made: made, ended: ended));

  LiveTripHistory get history => LiveTripHistory(
    api: ApiClient(
      client: MockClient((request) async {
        asked.add(request.url);
        await hold?.future;
        if (down) {
          return http.Response(
            jsonEncode({'code': 'unavailable', 'message': 'x'}),
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        final q = request.url.queryParameters;
        final from = DateTime.tryParse(q['from'] ?? '');
        final to = DateTime.tryParse(q['to'] ?? '');
        final limit = int.parse(q['limit']!);
        final skip = int.tryParse(q['cursor'] ?? '') ?? 0;
        final all = [
          for (final t in trips)
            if ((from == null || !t.made.isBefore(from)) &&
                (to == null || t.made.isBefore(to)))
              t,
        ]..sort((a, b) => b.made.compareTo(a.made));
        final page = all.skip(skip).take(limit).toList();
        return http.Response(
          jsonEncode({
            'items': [
              for (final t in page)
                {
                  'tripId': t.id,
                  'status': 'completed',
                  'endedAt': t.ended.toUtc().toIso8601String(),
                  'pickup': {'address': 'Klockarvägen'},
                  'dropoff': {'address': 'Centralvägen'},
                  'earned': {'amountMinor': 19900, 'currency': 'SEK'},
                  'categoryId': 'movera',
                },
            ],
            'nextCursor': all.length > skip + limit ? '${skip + limit}' : null,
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

void main() {
  late _Server server;
  setUp(() => server = _Server());

  SupportTrips trips({List<TripHistoryRecord> phone = const []}) =>
      SupportTrips(phone: () async => phone, server: server.history);

  group('which trips', () {
    final phone = [pickerTrip('phone', DateTime(2026, 12, 20), 'Storgatan 5')];

    test('the server alone when it answers: a trip given to another driver '
        'is not in the list', () async {
      server.trip('a', DateTime(2026, 12, 24), DateTime(2026, 12, 24));
      final it = trips(phone: phone);
      expect((await it.newest()).map((t) => t.tripId), ['a']);
      expect(it.failed, isFalse);
    });

    test('offline: the phone, and it is said; nothing at all is never a '
        'fault', () async {
      server.down = true;
      final it = trips(phone: phone);
      expect((await it.newest()).map((t) => t.tripId), ['phone']);
      expect(it.failed, isTrue);
      final none = SupportTrips(
        phone: () async => throw StateError('x'),
        server: server.history,
      );
      expect(await none.newest(), isEmpty);
    });

    test('a server that never answers does not hold him back', () async {
      server.hold = Completer<void>();
      final it = SupportTrips(
        phone: () async => phone,
        server: server.history,
        wait: const Duration(milliseconds: 20),
      );
      expect((await it.newest()).single.tripId, 'phone');
      server.hold!.complete();
    });
  });

  group('chosen days', () {
    test(
      'a ride booked days before is found on the day it was driven',
      () async {
        server
          ..trip('booked', DateTime(2026, 12, 10, 9), DateTime(2026, 12, 16, 8))
          ..trip(
            'night',
            DateTime(2026, 12, 15, 23, 50),
            DateTime(2026, 12, 16, 0, 20),
          )
          ..trip('later', DateTime(2026, 12, 18), DateTime(2026, 12, 18, 1));
        final day = DateTime(2026, 12, 16);
        final found = await trips().on(day, day);
        final shown = tripsOnDays(found, (from: day, to: day), now: pickerNow);
        expect(shown.map((t) => t.tripId), ['booked', 'night']);
      },
    );

    test('a busy month: every page is read, the same days only once', () async {
      for (var i = 0; i < 120; i++) {
        final at = DateTime(2026, 12, 1).add(Duration(hours: i * 4));
        server.trip('t$i', at, at.add(const Duration(minutes: 20)));
      }
      final it = trips();
      final from = DateTime(2026, 12, 1), to = DateTime(2026, 12, 20);
      expect(await it.on(from, to), hasLength(120));
      expect(server.asked, hasLength(3));
      await it.on(from, to);
      expect(server.asked, hasLength(3));
    });
  });

  group('the page', () {
    Future<List<TripPick?>> open(
      WidgetTester tester, {
      List<TripHistoryRecord> phone = const [],
    }) async {
      final picked = <TripPick?>[];
      await tester.binding.setSurfaceSize(const Size(393, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async => picked.add(
                await Navigator.of(c).push<TripPick>(
                  MaterialPageRoute(
                    builder: (_) => TripPickerPage(
                      clock: () => pickerNow,
                      load: () async => phone,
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

    Finder key(String name) => find.byKey(ValueKey(name));

    testWidgets('a new phone: the server ride is there and can be chosen', (
      tester,
    ) async {
      server.trip('MV-1', DateTime(2026, 12, 23), DateTime(2026, 12, 23, 8));
      final picked = await open(tester);
      await tester.tap(key('trip-picker-choose-MV-1'));
      await tester.pumpAndSettle();
      expect(picked.single?.trip?.tripId, 'MV-1');
    });

    testWidgets('an older day than the newest 50: the calendar counts it and '
        'the list shows it', (tester) async {
      for (var i = 0; i < 60; i++) {
        final at = DateTime(2026, 12, 24, 20).subtract(Duration(hours: i));
        server.trip('new$i', at, at);
      }
      server.trip('old', DateTime(2026, 12, 2, 9), DateTime(2026, 12, 3, 9));
      await open(tester);
      await tester.tap(key('trip-picker-pick-date'));
      await tester.pumpAndSettle();
      await tester.tap(key('trip-picker-day-2026-12-03'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr.tripPickerShow(1)));
      await tester.pumpAndSettle();
      expect(key('trip-picker-row-old'), findsOneWidget);
      expect(key('trip-picker-row-new0'), findsNothing);
      await tester.tap(key('trip-picker-clear-date'));
      await tester.pumpAndSettle();
      expect(key('trip-picker-row-new0'), findsOneWidget);
    });

    testWidgets('offline: the phone trips with the line and Try again', (
      tester,
    ) async {
      server
        ..down = true
        ..trip('MV-1', DateTime(2026, 12, 23), DateTime(2026, 12, 23, 8));
      await open(
        tester,
        phone: [
          pickerTrip('own', DateTime(2026, 12, 22), 'Storgatan 5, Salem'),
        ],
      );
      expect(find.text(tr.couldNotLoadRideHistory), findsOneWidget);
      expect(key('trip-picker-row-own'), findsOneWidget);
      expect(find.text('Storgatan, Salem'), findsOneWidget);
      server.down = false;
      await tester.tap(key('trip-picker-try-again'));
      await tester.pumpAndSettle();
      expect(find.text(tr.couldNotLoadRideHistory), findsNothing);
      expect(key('trip-picker-row-MV-1'), findsOneWidget);
    });

    testWidgets('no rides, or none that can be read: he is not stopped', (
      tester,
    ) async {
      expect(await open(tester), [(trip: null)]);
      server.down = true;
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(TripPickerPage), findsNothing);
    });
  });

  test('a place of the phone: as the server masks it', () {
    for (final (full, masked) in [
      ('Storgatan 12, 151 72 Södertälje, Sverige', 'Storgatan, Södertälje'),
      ('Storgatan 12B lgh 1101, 15172 Södertälje', 'Storgatan, Södertälje'),
      ('Avenue du 8 Mai 1945, Paris, France', 'Avenue du 8 Mai 1945, Paris'),
      ('E4, Salem', 'E4, Salem'),
      ('12 bis Rue de la Paix, 75002 Paris', 'Rue de la Paix, Paris'),
      ('Storgatan, Södertälje', 'Storgatan, Södertälje'),
      ('Arlanda, Terminal 5', 'Arlanda, Terminal'),
      ('', ''),
    ]) {
      expect(streetWithoutNumber(full), masked, reason: full);
    }
  });

  test('the trip number, short', () {
    expect(shortTripId('trp_01JFX2257077000'), '…257077000');
    expect(shortTripId('MV-48213'), 'MV-48213');
  });
}
