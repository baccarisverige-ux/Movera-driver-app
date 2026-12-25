// "Share my location" switched off is said to the server until it answers,
// also when the first call fails.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/driver_location_share.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<bool> said;
  late DriverLocationShare share;
  String? trip;

  /// What the server answers the next call: a status, or no network.
  int? status;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    said = [];
    status = 200;
    trip = 't1';
  });

  Future<void> start(WidgetTester t) async {
    share = DriverLocationShare(
      api: ApiClient(
        client: MockClient((request) async {
          said.add((jsonDecode(request.body) as Map)['sharing'] as bool);
          final now = status;
          if (now == null) throw http.ClientException('no route');
          return http.Response(
            jsonEncode(
              now == 200
                  ? {'sharing': said.last, 'sendEverySeconds': 8}
                  : {'code': 'x', 'message': 'x'},
            ),
            now,
            headers: {'content-type': 'application/json'},
          );
        }),
        baseUri: Uri.parse('https://api.example.test'),
        tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
      ),
      trip: (over) => over.contains(trip) ? null : trip,
      point: () => (point: const GeoPoint(59.33, 18.06), accuracyM: null),
    )..sync();
    addTearDown(share.dispose);
    await t.pump();
    await t.pump();
    expect(said, [true]);
    said.clear();
  }

  for (final failure in [null, 503]) {
    testWidgets('${failure ?? 'no network'}, then an answer: off is said '
        'again, and only until then', (t) async {
      await start(t);
      status = failure;
      share.set(false);
      await t.pump();
      await t.pump();
      expect(said, [false], reason: 'not again at once');
      status = 200;
      await t.pump(const Duration(seconds: 61));
      await t.pump();
      expect(said, [false, false]);
      await t.pump(const Duration(minutes: 5));
      expect(said, [false, false], reason: 'the server knows');
      expect(share.on, isFalse);
    });
  }

  testWidgets('no network for long: slower and slower, then said once', (
    t,
  ) async {
    await start(t);
    status = null;
    share.set(false);
    for (var i = 0; i < 300; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(said.length, inInclusiveRange(5, 9));
    expect(said, everyElement(isFalse));
    said.clear();
    status = 200;
    for (var i = 0; i < 300; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(said, [false]);
  });

  testWidgets('on again before the server heard it: his place goes out, off '
      'is not said', (t) async {
    await start(t);
    status = null;
    share.set(false);
    await t.pump();
    await t.pump();
    said.clear();
    status = 200;
    share.set(true);
    await t.pump();
    await t.pump(const Duration(seconds: 30));
    expect(said, isNotEmpty);
    expect(said, everyElement(isTrue));
    share.reset();
  });

  testWidgets('the ride is over meanwhile: nothing more is said', (t) async {
    await start(t);
    status = null;
    share.set(false);
    await t.pump();
    await t.pump();
    said.clear();
    status = 200;
    trip = null;
    await t.pump(const Duration(minutes: 5));
    expect(said, isEmpty);
  });

  testWidgets('signed out: the last driver\'s rides are not kept again', (
    t,
  ) async {
    await start(t);
    share.set(false);
    await t.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(DriverLocationShare.offKey), ['t1']);
    await prefs.remove(DriverLocationShare.offKey);
    share.reset();
    trip = 't2';
    share.sync();
    await t.pump();
    await t.pump();
    share.set(false);
    await t.pump();
    expect(prefs.getStringList(DriverLocationShare.offKey), ['t2']);
  });
}
