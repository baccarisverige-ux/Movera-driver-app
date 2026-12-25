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

/// Double check of build 101, no 3 (2026-12-25): in a garage (no position
/// yet) the "Share my location" row and "Sara is sharing their location"
/// stayed away until the first good position.
void main() {
  const pickup = GeoPoint(59.33, 18.06);
  const row = ValueKey<String>('driver-share-location-switch');
  GeoPoint? place;
  late List<Object?> puts;
  late int status;
  DriverLocationShare? share;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    place = null;
    puts = [];
    status = 200;
  });
  tearDown(() {
    share?.dispose();
    LiveLocationHub.clear();
  });

  Future<void> open(WidgetTester tester) async {
    final it = share = DriverLocationShare(
      api: ApiClient(
        client: MockClient((request) async {
          puts.add(jsonDecode(request.body));
          return http.Response(
            jsonEncode(
              status == 200
                  ? {'sharing': false, 'sendEverySeconds': 8}
                  : {
                      'code': 'conflict',
                      'message': 'off',
                      'reason': 'live_location_off',
                    },
            ),
            status,
            headers: {'content-type': 'application/json'},
          );
        }),
        baseUri: Uri.parse('https://api.example.test'),
        tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
      ),
      trip: (over) => over.contains('t1') ? null : 't1',
      point: () => place == null ? null : (point: place!, accuracyM: null),
    )..sync();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverLiveLocationCard(
            share: it,
            tripId: 't1',
            riderName: 'Sara Berg',
            pickup: pickup,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    share!.dispose();
    share = null;
  }

  testWidgets('no position yet: the switch is there, on; the zone is asked '
      'once, without a position; the first position goes out at once', (
    tester,
  ) async {
    await open(tester);
    expect(find.byKey(row), findsOneWidget);
    expect(tester.widget<MoveraSwitch>(find.byKey(row)).value, isTrue);
    expect(puts, [
      {'sharing': false},
    ]);
    share!.sync();
    await tester.pump(const Duration(minutes: 2));
    expect(puts, hasLength(1), reason: 'asked once');
    place = pickup;
    share!.sync();
    await tester.pump();
    await tester.pump();
    expect(puts.last, {
      'sharing': true,
      'lat': pickup.latitude,
      'lng': pickup.longitude,
    });
    expect(tester.widget<MoveraSwitch>(find.byKey(row)).value, isTrue);
    await close(tester);
  });

  testWidgets('no position and the zone is off: hidden, asked once, nothing '
      'sent when the position comes', (tester) async {
    status = 409;
    await open(tester);
    expect(find.byKey(row), findsNothing);
    place = pickup;
    share!.sync();
    await tester.pump(const Duration(minutes: 1));
    expect(puts, hasLength(1));
    await close(tester);
  });

  testWidgets('the rider shares: the line is there before the zone answered', (
    tester,
  ) async {
    status = 503;
    await open(tester);
    LiveLocationHub.offer({
      'tripId': 't1',
      'side': 'rider',
      'sharing': true,
      'lat': 59.33011,
      'lng': 18.06,
      'at': DateTime.now().toIso8601String(),
    });
    await tester.pump();
    expect(find.byKey(row), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('rider-sharing-banner')),
      findsOneWidget,
    );
    await close(tester);
  });
}
