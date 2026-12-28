import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/driver_location_share.dart';
import 'package:movera/core/live/live_location_share.dart';
import 'package:movera/presentation/driver/accept%20ride/driver_live_location_card.dart';
import 'package:movera/widgets/movera_page_controls.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contract v0.18.144 (`contract.json#liveLocation`, owner 2026-11-20): the
/// rider's live dot on the driver's map and the driver's own switch.
void main() {
  const pickup = GeoPoint(59.3300, 18.0600);
  ApiClient api(Future<http.Response> Function(http.Request) handler) =>
      ApiClient(
        client: MockClient(handler),
        baseUri: Uri.parse('https://api.example.test'),
        tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
      );
  http.Response ok() => http.Response(
    jsonEncode({'sharing': false, 'sendEverySeconds': 8}),
    200,
    headers: {'content-type': 'application/json'},
  );
  http.Response off() => http.Response(
    jsonEncode({
      'code': 'conflict',
      'message': 'off',
      'reason': 'live_location_off',
    }),
    409,
    headers: {'content-type': 'application/json'},
  );

  final made = <DriverLocationShare>[];
  DriverLocationShare share(ApiClient client, {GeoPoint? at = pickup}) {
    final it = DriverLocationShare(
      api: client,
      trip: (over) => over.contains('t1') ? null : 't1',
      point: () => at == null ? null : (point: at, accuracyM: null),
    );
    made.add(it..sync());
    return it;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    for (final it in made) {
      it.dispose();
    }
    made.clear();
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    for (final it in made) {
      it.dispose();
    }
    made.clear();
    LiveLocationHub.clear();
  });

  test(
    'a rider frame sets the dot; sharing false clears it; a trip event is not a frame',
    () {
      final at = DateTime.utc(2026, 11, 20, 10);
      expect(
        LiveLocationHub.offer({
          'tripId': 't1',
          'side': 'rider',
          'sharing': true,
          'lat': 59.3301,
          'lng': 18.0601,
          'at': at.toIso8601String(),
        }, now: at),
        isTrue,
      );
      expect(LiveLocationHub.freshFor('t1', now: at)?.point.latitude, 59.3301);
      expect(
        LiveLocationHub.freshFor(
          't1',
          now: at.add(const Duration(seconds: 30)),
        ),
        isNull,
        reason: 'older than 3 x 8 s',
      );
      expect(LiveLocationHub.freshFor('t2', now: at), isNull);
      expect(
        LiveLocationHub.offer({
          'tripId': 't1',
          'side': 'rider',
          'sharing': false,
          'at': at.toIso8601String(),
        }),
        isTrue,
      );
      expect(LiveLocationHub.riderDot.value, isNull);
      expect(
        LiveLocationHub.offer({
          'eventId': 'e',
          'sequence': 3,
          'tripId': 't1',
          'kind': 'location',
        }),
        isFalse,
      );
    },
  );

  test('sender: PUT with the point; 409 live_location_off stops it', () async {
    final bodies = <Object?>[];
    var refuse = false;
    final client = api((request) async {
      expect(request.url.path, '/api/v1/trips/t1/live-location');
      bodies.add(jsonDecode(request.body));
      return refuse ? off() : ok();
    });
    final it = share(client);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bodies.single, {
      'sharing': true,
      'lat': pickup.latitude,
      'lng': pickup.longitude,
    });
    refuse = true;
    it
      ..set(false)
      ..set(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(it.allowed, isFalse);
    final sent = bodies.length;
    it.sync();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bodies, hasLength(sent), reason: 'the zone is off: nothing more');
  });

  testWidgets('zone off: the card stays hidden after one probe', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverLiveLocationCard(
            share: share(
              api((_) async {
                calls++;
                return off();
              }),
            ),
            tripId: 't1',
            riderName: 'Sara Berg',
            pickup: pickup,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(
      find.byKey(const ValueKey<String>('driver-share-location-switch')),
      findsNothing,
    );
    await close(tester);
  });

  testWidgets('a 503 probe does not hide the card: it asks again in 30 s', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverLiveLocationCard(
            share: share(
              api((_) async {
                calls++;
                return calls == 1
                    ? http.Response(
                        '{"code":"unavailable","message":"busy"}',
                        503,
                        headers: {'content-type': 'application/json'},
                      )
                    : ok();
              }),
            ),
            tripId: 't1',
            riderName: 'Sara Berg',
            pickup: pickup,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final key = find.byKey(
      const ValueKey<String>('driver-share-location-switch'),
    );
    expect(key, findsNothing);
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(calls, 2);
    expect(key, findsOneWidget);
    await close(tester);
  });

  testWidgets(
    'zone on: the switch is ON by itself (owner 2026-12-24); a sharing rider shows "Sara is sharing … m from pickup"',
    (tester) async {
      final puts = <Object?>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DriverLiveLocationCard(
              share: share(
                api((request) async {
                  puts.add(jsonDecode(request.body));
                  return ok();
                }),
              ),
              tripId: 't1',
              riderName: 'Sara Berg',
              pickup: pickup,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      final key = find.byKey(
        const ValueKey<String>('driver-share-location-switch'),
      );
      expect(tester.widget<MoveraSwitch>(key).value, isTrue);
      expect(puts, [
        {'sharing': true, 'lat': pickup.latitude, 'lng': pickup.longitude},
      ], reason: 'the point itself, never an "off" first');
      expect(find.text('Sara sees you on the map.'), findsOneWidget);
      expect(
        find.text(
          'Your live location is sent only to your rider until pickup and is not saved.',
        ),
        findsOneWidget,
      );
      LiveLocationHub.offer({
        'tripId': 't1',
        'side': 'rider',
        'sharing': true,
        'lat': 59.33011,
        'lng': 18.0600,
        'at': DateTime.now().toIso8601String(),
      });
      await tester.pump();
      expect(
        find.textContaining('Sara is sharing their location ('),
        findsOneWidget,
      );
      expect(find.textContaining('m from pickup)'), findsOneWidget);
      await close(tester);
      expect(
        LiveLocationHub.riderDot.value,
        isNull,
        reason: 'the screen closed: the point is forgotten',
      );
    },
  );

  test('position: only a real fix at most 30 s old; none = nothing', () {
    final now = DateTime.utc(2026, 11, 20, 10);
    expect(freshDriverPoint(null, now: now), isNull);
    expect(
      freshDriverPoint({
        'lat': 59.3,
        'lng': 18.0,
        'measuredAt': now
            .subtract(const Duration(seconds: 45))
            .toIso8601String(),
      }, now: now),
      isNull,
    );
    expect(
      freshDriverPoint({
        'lat': 59.3,
        'lng': 18.0,
        'measuredAt': now
            .subtract(const Duration(seconds: 5))
            .toIso8601String(),
      }, now: now)?.latitude,
      59.3,
    );
  });

  test('sender with no fix sends no place: it asks the zone once', () async {
    final puts = <Object?>[];
    final it = share(
      api((r) async {
        puts.add(jsonDecode(r.body));
        return ok();
      }),
      at: null,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    it.sync();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(puts, [
      {'sharing': false},
    ]);
  });

  testWidgets('app paused: sharing goes on (owner 2026-12-24)', (tester) async {
    final puts = <Object?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverLiveLocationCard(
            share: share(
              api((r) async {
                puts.add(jsonDecode(r.body));
                return ok();
              }),
            ),
            tripId: 't1',
            riderName: 'Sara',
            pickup: pickup,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final key = find.byKey(
      const ValueKey<String>('driver-share-location-switch'),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 9));
    await tester.pump();
    expect(puts, hasLength(2));
    expect(puts.every((p) => (p! as Map)['sharing'] == true), isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.widget<MoveraSwitch>(key).value, isTrue);
    await close(tester);
  });
}
